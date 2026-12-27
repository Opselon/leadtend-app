import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Support-chat endpoints. Customer routes are own-data only; staff
/// routes are permission-gated server-side. Nothing is cached.
final class SupportChatRemoteDataSource {
  const SupportChatRemoteDataSource(this._api);
  final ApiClient _api;

  static const _customer = '/api/v1/customer/support/conversations';
  static const _staff = '/api/v1/support/conversations';

  Future<Result<Object?>> myConversations() => _api.getRaw(_customer);
  Future<Result<JsonMap>> startConversation(JsonMap body) =>
      _api.postMap(_customer, body: body);
  Future<Result<Object?>> myMessages(String id) =>
      _api.getRaw('$_customer/$id/messages');
  Future<Result<JsonMap>> sendMyMessage(String id, JsonMap body) =>
      _api.postMap('$_customer/$id/messages', body: body);
  Future<Result<void>> closeMyConversation(String id) =>
      _api.postVoid('$_customer/$id/close');

  Future<Result<Object?>> staffConversations(Map<String, Object?> query) =>
      _api.getRaw(_staff, query: query);
  Future<Result<Object?>> staffMessages(String id) =>
      _api.getRaw('$_staff/$id/messages');
  Future<Result<JsonMap>> sendStaffMessage(String id, JsonMap body) =>
      _api.postMap('$_staff/$id/messages', body: body);
  Future<Result<void>> setStaffStatus(String id, JsonMap body) =>
      _api.postVoid('$_staff/$id/status', body: body);
}
