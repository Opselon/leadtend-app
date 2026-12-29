import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/app_notification.dart';

/// The signed-in user's own notification inbox. The backend gates
/// every operation on authentication only (rbac_guard:
/// `Authenticated`) and scopes rows to the session user (handler
/// predicate + RLS), so there is no permission key to check and no
/// other user's inbox is ever reachable. Live-only: never cached.
abstract interface class NotificationsRepository {
  Future<Result<NotificationInbox>> inbox({
    bool unreadOnly = false,
    int limit = 30,
    int offset = 0,
  });

  /// Own unread count for the navigation badge.
  Future<Result<int>> unreadCount();

  /// Idempotent on the server; returns the updated row.
  Future<Result<AppNotification>> markRead(String id);

  /// Returns how many this call marked read.
  Future<Result<({int markedRead, int unreadTotal})>> markAllRead();
}
