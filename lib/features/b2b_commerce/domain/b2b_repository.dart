import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';

/// Port for customer B2B commerce data (backend ADR 0048,
/// migration 0066): supplier directory, relationships, RFQs,
/// quotations, contracts, purchase orders and the event log.
/// Presentation depends on this only; the data layer implements it.
/// Every record is participant-scoped server-side.
abstract interface class B2bRepository {
  Future<Result<JsonMap>> stats();
  Future<Result<JsonMap>> directory({String? q, String? category});
  Future<Result<JsonMap>> relationships({String? status});
  Future<Result<JsonMap>> rfqs({String? status, String? side});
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
