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
  /// step-up, wave 80). No request body; the server scores
  /// verified/profile/document/team/fulfilled-PO facts out of
  /// 100, persists the breakdown, promotes a prospect scoring
  /// 50+ to qualified, and returns the fresh relationship.
  Future<Result<JsonMap>> qualifyRelationship(String id);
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
