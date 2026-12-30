import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class OrdersRemoteDataSource {
  const OrdersRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> list(int limit, int offset) =>
      _api.getMap('/api/v1/orders', query: {'limit': limit, 'offset': offset});

  Future<Result<JsonMap>> get(String id) => _api.getMap('/api/v1/orders/$id');

  Future<Result<JsonMap>> create(JsonMap body) =>
      _api.postMap('/api/v1/orders', body: body);

  // PATCH is a FULL replace (OrderInput): service/tier/addons/
  // customization are repriced server-side; omitted addons or
  // customization would be wiped, so callers must resend them.
  Future<Result<JsonMap>> update(String id, JsonMap body) =>
      _api.patchMap('/api/v1/orders/$id', body: body);

  Future<Result<JsonMap>> contract(String id) =>
      _api.getMap('/api/v1/orders/$id/contract');

  Future<Result<JsonMap>> acceptContract(String id, JsonMap body) =>
      _api.postMap('/api/v1/orders/$id/contract/accept', body: body);

  Future<Result<JsonMap>> checkout(String id) =>
      _api.postMap('/api/v1/orders/$id/checkout');

  Future<Result<JsonMap>> cancel(String id) =>
      _api.postMap('/api/v1/orders/$id/cancel');

  Future<Result<JsonMap>> requestRefund(String id, String reason) => _api
      .postMap('/api/v1/orders/$id/refund-request', body: {'reason': reason});

  Future<Result<JsonMap>> createInvoice(String id) =>
      _api.postMap('/api/v1/orders/$id/invoice');

  // Staff status transition (wave 52): orders.manage in both
  // rbac_guard.rs and the handler's require_permission. Body is
  // OrderStatusInput {status, note?}; the server enforces the
  // transition map and the paid gate (agreement + invoice).
  Future<Result<JsonMap>> setStatus(String id, JsonMap body) =>
      _api.postMap('/api/v1/orders/$id/status', body: body);
}
