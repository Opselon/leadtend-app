import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Own-inbox notification endpoints (backend ADR 0050). All four
/// responses are flat objects verified in the backend handlers —
/// no `data` envelope: list `{items,total,unread_total,limit,
/// offset}`, unread-count `{unread_total}`, mark-read returns the
/// notification row, read-all `{marked_read,unread_total}`.
final class NotificationsRemoteDataSource {
  const NotificationsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> inbox({
    required bool unreadOnly,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/notifications',
    query: {
      'limit': limit,
      'offset': offset,
      if (unreadOnly) 'unread_only': true,
    },
  );

  Future<Result<JsonMap>> unreadCount() =>
      _api.getMap('/api/v1/notifications/unread-count');

  Future<Result<JsonMap>> markRead(String id) =>
      _api.postMap('/api/v1/notifications/$id/read');

  Future<Result<JsonMap>> markAllRead() =>
      _api.postMap('/api/v1/notifications/read-all');
}
