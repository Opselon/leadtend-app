import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';

/// Port for customer B2B commerce data (backend ADR 0048,
/// migration 0066): supplier directory, relationships, RFQs,
/// quotations, contracts, purchase orders and the event log.
/// Presentation depends on this only; the data layer implements it.
/// Every record is participant-scoped server-side.
///
/// Permission contract (backend rbac_guard + handlers): reads need
/// `customer.b2b.view`; every mutation needs
/// `customer.b2b.manage` and a write role on the acting business.
/// The backend stays the boundary; the UI only hides what the
/// session cannot use.
abstract interface class B2bRepository {
  Future<Result<JsonMap>> stats();
  Future<Result<JsonMap>> directory({String? q, String? category});

  /// One verified directory profile (`GET /b2b/directory/{id}`).
  Future<Result<JsonMap>> directoryEntry(String businessId);
  Future<Result<JsonMap>> relationships({String? status});

  /// Recompute one relationship's qualification from stored
  /// facts (`POST /b2b/relationships/{id}/qualify`, manage, no
  /// step-up). No request body; the server scores
  /// verified/profile/document/team/fulfilled-PO facts out of
  /// 100, persists the breakdown, promotes a prospect scoring
  /// 50+ to qualified, and returns the fresh relationship.
  Future<Result<JsonMap>> qualifyRelationship(String id);

  /// Create a buyer-private supplier relationship
  /// (`POST /b2b/relationships`, manage, no step-up).
  /// Body from [buildRelationshipPayload]; the server requires
  /// a write role on the buyer business and a verified
  /// supplier, and refuses duplicates verbatim.
  Future<Result<JsonMap>> createRelationship(JsonMap body);

  /// Set one relationship's lifecycle status
  /// (`POST /b2b/relationships/{id}/status`, manage, no
  /// step-up). Body from
  /// [buildRelationshipStatusPayload]; the server accepts any
  /// of the five statuses from any current status and records
  /// the transition in the B2B event log.
  Future<Result<JsonMap>> updateRelationshipStatus(String id, JsonMap body);

  /// Buyer-private notes on one relationship
  /// (`GET /b2b/relationships/{id}/notes`, view),
  /// newest first; [offset] pages over the server total.
  Future<Result<JsonMap>> relationshipNotes(String id, {int offset = 0});

  /// Add one buyer-private note
  /// (`POST /b2b/relationships/{id}/notes`, manage, no
  /// step-up). Body from [buildRelationshipNotePayload];
  /// notes are append-only — there is no edit/delete endpoint.
  Future<Result<JsonMap>> addRelationshipNote(String id, JsonMap body);
  Future<Result<JsonMap>> rfqs({String? status, String? side});

  /// Create an RFQ as buyer (`POST /b2b/rfqs`, manage). Body from
  /// [buildRfqPayload]; the server re-validates everything.
  Future<Result<JsonMap>> createRfq(JsonMap body);

  /// Fresh RFQ detail with line items (`GET /b2b/rfqs/{id}`).
  Future<Result<JsonMap>> rfq(String id);

  /// Invitations on one RFQ (`GET /b2b/rfqs/{id}/invites`); a
  /// supplier session only ever sees its own invitation.
  Future<Result<JsonMap>> rfqInvites(String id);

  /// Invite a verified supplier (`POST /b2b/rfqs/{id}/invites`,
  /// manage; RFQ must be draft or open).
  Future<Result<JsonMap>> inviteSupplier(String rfqId, JsonMap body);

  /// Submit (or draft) a quotation as an invited supplier
  /// (`POST /b2b/rfqs/{id}/quotations`, manage; RFQ must be open).
  Future<Result<JsonMap>> submitQuotation(String rfqId, JsonMap body);

  /// The caller's own businesses (`GET /customer/businesses`,
  /// already wired by the businesses surface) for buyer/supplier
  /// pickers. Only fetched when the session may trade.
  Future<Result<JsonMap>> ownBusinesses();
  Future<Result<JsonMap>> quotations({String? status, String? side});
  Future<Result<JsonMap>> contracts({String? status, String? side});
  Future<Result<JsonMap>> purchaseOrders({String? status, String? side});

  /// Create a purchase order as buyer
  /// (`POST /b2b/purchase-orders`, manage, no step-up). Body
  /// from [buildPurchaseOrderPayload]; the server requires a
  /// write role on the buyer, a verified supplier, and either
  /// an active contract (empty items copy the accepted
  /// proposal, contract currency wins) or a qualified/active
  /// relationship with priced items. Drafts stay buyer-private
  /// server-side; issued orders reach the supplier.
  Future<Result<JsonMap>> createPurchaseOrder(JsonMap body);
  Future<Result<JsonMap>> events();

  /// Lifecycle action on one document, e.g. `rfqs/{id}/open`,
  /// `quotations/{id}/accept`, `contracts/{id}/complete`,
  /// `purchase-orders/{id}/acknowledge`. The backend validates
  /// the transition and the caller's side; errors surface as-is.
  Future<Result<JsonMap>> action(String path);
}

List<JsonMap> b2bItemsOf(JsonMap body) => asJsonMapList(body['items']);

/// One RFQ/quotation line as entered in the UI. Quantity is in
/// whole/fractional units; the wire format is milli-units
/// (1000 = 1 unit), exactly as the backend stores it.
final class B2bLineDraft {
  const B2bLineDraft({
    required this.name,
    required this.quantity,
    this.unit,
    this.sku,
    this.specification,
    this.unitPriceMinor,
  });

  final String name;
  final double quantity;
  final String? unit;
  final String? sku;
  final String? specification;

  /// Quotations only; ignored (and omitted) on RFQ items.
  final int? unitPriceMinor;

  int get quantityMilli => (quantity * 1000).round();
}

String? _clean(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// Validates lines against the backend `clean_items` rules and
/// returns an error message, or null when valid.
String? _validateLines(List<B2bLineDraft> items, {required bool priced}) {
  if (items.isEmpty) {
    return priced
        ? 'A quotation needs at least one priced line item.'
        : 'An RFQ needs at least one line item.';
  }
  if (items.length > 100) return 'At most 100 line items.';
  for (final item in items) {
    if (_clean(item.name) == null) return 'Every line item needs a name.';
    if (item.name.trim().length > 200) {
      return 'Line item names are at most 200 characters.';
    }
    if (item.quantityMilli < 1 || item.quantityMilli > 1000000000000) {
      return 'Quantities must be greater than zero.';
    }
    if (priced && (item.unitPriceMinor == null || item.unitPriceMinor! < 0)) {
      return 'Every quotation line needs a unit price of zero or more.';
    }
  }
  return null;
}

JsonMap _lineJson(B2bLineDraft item, {required bool priced}) => {
  'name': item.name.trim(),
  'quantity_milli': item.quantityMilli,
  'sku': ?_clean(item.sku),
  'unit': ?_clean(item.unit),
  'specification': ?_clean(item.specification),
  if (priced) 'unit_price_minor': item.unitPriceMinor,
};

/// Builds the exact `RfqInput` body for `POST /customer/b2b/rfqs`
/// (backend ADR 0048), or returns the validation error the server
/// would raise. Optional fields are omitted, never sent empty.
({JsonMap? body, String? error}) buildRfqPayload({
  required String? buyerBusinessId,
  required String title,
  String? description,
  String? category,
  String? currency,
  int? budgetMinor,
  String? deliveryCountry,
  String? deliveryCity,
  DateTime? deadline,
  required bool open,
  required List<String> supplierBusinessIds,
  required List<B2bLineDraft> items,
}) {
  if (_clean(buyerBusinessId) == null) {
    return (body: null, error: 'Choose the buying business first.');
  }
  if (_clean(title) == null) {
    return (body: null, error: 'A title is required.');
  }
  if (title.trim().length > 200) {
    return (body: null, error: 'Titles are at most 200 characters.');
  }
  final code = _clean(currency)?.toUpperCase();
  if (code != null && !RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
    return (body: null, error: 'Currency must be a 3-letter ISO code.');
  }
  if (budgetMinor != null && budgetMinor < 0) {
    return (body: null, error: 'Budget cannot be negative.');
  }
  if (supplierBusinessIds.length > 50) {
    return (body: null, error: 'At most 50 invited suppliers.');
  }
  if (open && supplierBusinessIds.isEmpty) {
    return (
      body: null,
      error: 'An open RFQ needs at least one invited supplier.',
    );
  }
  if (supplierBusinessIds.contains(buyerBusinessId)) {
    return (body: null, error: 'A buyer cannot invite its own business.');
  }
  final lineError = _validateLines(items, priced: false);
  if (lineError != null) return (body: null, error: lineError);
  return (
    body: {
      'buyer_business_id': buyerBusinessId,
      'title': title.trim(),
      'description': ?_clean(description),
      'category': ?_clean(category),
      'currency': ?code,
      'budget_minor': ?budgetMinor,
      'delivery_country': ?_clean(deliveryCountry),
      'delivery_city': ?_clean(deliveryCity),
      'deadline': ?deadline?.toUtc().toIso8601String(),
      'status': open ? 'open' : 'draft',
      'supplier_business_ids': supplierBusinessIds,
      'items': [for (final item in items) _lineJson(item, priced: false)],
    },
    error: null,
  );
}

/// Builds the exact `RfqInviteInput` body for
/// `POST /customer/b2b/rfqs/{id}/invites`.
({JsonMap? body, String? error}) buildRfqInvitePayload(String? supplierId) {
  if (_clean(supplierId) == null) {
    return (body: null, error: 'Choose a supplier to invite.');
  }
  return (body: {'supplier_business_id': supplierId}, error: null);
}

/// Builds the exact `QuotationInput` body for
/// `POST /customer/b2b/rfqs/{id}/quotations`, or returns the
/// validation error the server would raise.
({JsonMap? body, String? error}) buildQuotationPayload({
  required String? supplierBusinessId,
  required bool submitted,
  String? terms,
  int? leadTimeDays,
  DateTime? validUntil,
  required List<B2bLineDraft> items,
}) {
  if (_clean(supplierBusinessId) == null) {
    return (body: null, error: 'Choose the supplying business first.');
  }
  if (leadTimeDays != null && (leadTimeDays < 0 || leadTimeDays > 3650)) {
    return (body: null, error: 'Lead time must be 0 to 3650 days.');
  }
  final lineError = _validateLines(items, priced: true);
  if (lineError != null) return (body: null, error: lineError);
  return (
    body: {
      'supplier_business_id': supplierBusinessId,
      'status': submitted ? 'submitted' : 'draft',
      'terms': ?_clean(terms),
      'lead_time_days': ?leadTimeDays,
      'valid_until': ?validUntil?.toUtc().toIso8601String(),
      'items': [for (final item in items) _lineJson(item, priced: true)],
    },
    error: null,
  );
}

/// The five relationship lifecycle statuses the backend accepts
/// (`clean_enum` in create/status handlers). Any status
/// may follow any other; the server records each transition.
const relationshipStatuses = <String>[
  'prospect',
  'qualified',
  'active',
  'blocked',
  'archived',
];

/// Builds the exact `RelationshipInput` body for
/// `POST /customer/b2b/relationships` (deny_unknown_fields), or
/// returns the validation error the server would raise. The
/// optional status is omitted when null (server defaults to
/// prospect), never sent empty.
({JsonMap? body, String? error}) buildRelationshipPayload({
  required String? buyerBusinessId,
  required String? supplierBusinessId,
  String? status,
}) {
  if (_clean(buyerBusinessId) == null) {
    return (body: null, error: 'Choose the buying business first.');
  }
  if (_clean(supplierBusinessId) == null) {
    return (body: null, error: 'Choose a verified supplier first.');
  }
  if (buyerBusinessId == supplierBusinessId) {
    return (
      body: null,
      error: 'buyer and supplier must be different businesses',
    );
  }
  if (status != null && !relationshipStatuses.contains(status)) {
    return (body: null, error: 'Unknown relationship status.');
  }
  return (
    body: {
      'buyer_business_id': buyerBusinessId,
      'supplier_business_id': supplierBusinessId,
      'status': ?status,
    },
    error: null,
  );
}

/// Builds the exact `RelationshipStatusInput` body for
/// `POST /customer/b2b/relationships/{id}/status`.
({JsonMap? body, String? error}) buildRelationshipStatusPayload(
  String? status,
) {
  if (status == null || !relationshipStatuses.contains(status)) {
    return (body: null, error: 'Choose a relationship status.');
  }
  return (body: {'status': status}, error: null);
}

/// Builds the exact `NoteInput` body for
/// `POST /customer/b2b/relationships/{id}/notes`: required,
/// trimmed, at most 4000 characters (backend `clean_text`).
({JsonMap? body, String? error}) buildRelationshipNotePayload(String? text) {
  final cleaned = _clean(text);
  if (cleaned == null) return (body: null, error: 'body is required');
  if (cleaned.length > 4000) {
    return (body: null, error: 'Notes are at most 4000 characters.');
  }
  return (body: {'body': cleaned}, error: null);
}

/// Builds the exact `PurchaseOrderInput` body for
/// `POST /customer/b2b/purchase-orders` (backend ADR 0048,
/// deny_unknown_fields), or returns the validation error the
/// server would raise. Optional fields are omitted, never sent
/// empty. With [contractId] the items may be empty (the server
/// copies the accepted proposal) and the currency is omitted
/// (the contract currency wins server-side); without one,
/// priced items are required and the currency is validated.
({JsonMap? body, String? error}) buildPurchaseOrderPayload({
  required String? buyerBusinessId,
  required String? supplierBusinessId,
  String? contractId,
  String? reference,
  String? currency,
  DateTime? expectedDeliveryAt,
  required bool issued,
  required List<B2bLineDraft> items,
}) {
  if (_clean(buyerBusinessId) == null) {
    return (body: null, error: 'Choose the buying business first.');
  }
  if (_clean(supplierBusinessId) == null) {
    return (body: null, error: 'Choose the supplying business first.');
  }
  if (buyerBusinessId == supplierBusinessId) {
    return (
      body: null,
      error: 'buyer and supplier must be different businesses',
    );
  }
  final cleanedReference = _clean(reference);
  if (cleanedReference != null && cleanedReference.length > 80) {
    return (body: null, error: 'References are at most 80 characters.');
  }
  final code = _clean(currency)?.toUpperCase();
  if (contractId == null &&
      code != null &&
      !RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
    return (body: null, error: 'currency must be a 3-letter ISO 4217 code');
  }
  if (items.isNotEmpty || contractId == null) {
    final lineError = _validateLines(items, priced: true);
    if (lineError != null) {
      return (
        body: null,
        error: items.isEmpty
            ? 'a purchase order needs at least one priced line item'
            : lineError,
      );
    }
  }
  return (
    body: {
      'buyer_business_id': buyerBusinessId,
      'supplier_business_id': supplierBusinessId,
      'contract_id': ?_clean(contractId),
      'reference': ?cleanedReference,
      if (contractId == null) 'currency': ?code,
      'expected_delivery_at': ?expectedDeliveryAt?.toUtc().toIso8601String(),
      'status': issued ? 'issued' : 'draft',
      'items': [for (final item in items) _lineJson(item, priced: true)],
    },
    error: null,
  );
}
