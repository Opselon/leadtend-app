import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/dashboard/data/datasources/notifications_remote_datasource.dart';
import 'package:leadtend_app/features/dashboard/data/models/notification_models.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/app_notification.dart';
import 'package:leadtend_app/features/dashboard/domain/repositories/notifications_repository.dart';

/// Live-only: the inbox is personal and is never cached offline.
final class NotificationsRepositoryImpl implements NotificationsRepository {
  const NotificationsRepositoryImpl(this._remote);
  final NotificationsRemoteDataSource _remote;

  @override
  Future<Result<NotificationInbox>> inbox({
    bool unreadOnly = false,
    int limit = 30,
    int offset = 0,
  }) async {
    final result = await _remote.inbox(
      unreadOnly: unreadOnly,
      limit: limit,
      offset: offset,
    );
    return result.fold((json) => Ok(NotificationModels.inbox(json)), Err.new);
  }

  @override
  Future<Result<int>> unreadCount() async {
    final result = await _remote.unreadCount();
    return result.fold(
      (json) => Ok(json.integer('unread_total') ?? 0),
      Err.new,
    );
  }

  @override
  Future<Result<AppNotification>> markRead(String id) async {
    final result = await _remote.markRead(id);
    return result.fold(
      (json) => Ok(NotificationModels.notification(json)),
      Err.new,
    );
  }

  @override
  Future<Result<({int markedRead, int unreadTotal})>> markAllRead() async {
    final result = await _remote.markAllRead();
    return result.fold(
      (json) => Ok((
        markedRead: json.integer('marked_read') ?? 0,
        unreadTotal: json.integer('unread_total') ?? 0,
      )),
      Err.new,
    );
  }
}
