import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';

abstract interface class OrdersRepository {
  /// Own orders; may be served stale from the per-account offline
  /// cache (labelled) when the network fails.
  Future<Result<Cached<Page<Order>>>> list({int limit = 100, int offset = 0});
  Future<Result<Order>> get(String id);
  Future<Result<Order>> create({
    required String serviceCode,
    required String tierKey,
    List<({String addonKey, int quantity, String? option})> addons,
    Map<String, Object?> customization,
    String? requirements,
    required bool submit,
  });

  /// `PATCH /api/v1/orders/{id}` (`orders.update`): full-replace
  /// edit of a draft/pending order. The current service, tier and
  /// selected add-ons of [order] are resent unchanged so nothing
  /// is wiped; the server reprices. [submit] submits a draft (or
  /// resubmits a pending order, regenerating the agreement
  /// snapshot) and is customer-only server-side.
  Future<Result<Order>> update(
    Order order, {
    required String? requirements,
    required Map<String, String> customization,
    required bool submit,
  });
  Future<Result<JsonMap>> contract(String id);
  Future<Result<Order>> acceptContract(
    String id, {
    required String contractHash,
    required bool acceptAgreement,
    required bool acceptPaymentRefund,
  });
  Future<Result<CheckoutInfo>> checkout(String id);
  Future<Result<Order>> cancel(String id);
  Future<Result<Order>> requestRefund(String id, String reason);
  Future<Result<JsonRecord>> createInvoice(String id);

  /// `POST /api/v1/orders/{id}/status` (`orders.manage`, staff):
  /// transition the order; [note] is stored as the refund
  /// decision note server-side when non-blank. The server
  /// enforces allowed transitions and answers verbatim.
  Future<Result<Order>> setStatus(String id, String status, {String? note});
}
