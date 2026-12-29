/// One in-app notification from the signed-in user's own inbox
/// (`GET /api/v1/notifications`, backend ADR 0050). Read state is
/// per-user; [readAt] is null while unread. Values are exactly as
/// the server reports them — nothing is derived or guessed.
final class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    this.body = '',
    this.linkPath,
    this.entityType,
    this.entityId,
    this.readAt,
    this.createdAt,
  });

  final String id;

  /// booking_requested / order_created / payment_succeeded /
  /// approval_decided / … (server-defined set).
  final String kind;
  final String title;
  final String body;

  /// Web destination path (e.g. `/app/bookings`), if any. The app
  /// maps only known paths to its own routes.
  final String? linkPath;
  final String? entityType;
  final String? entityId;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isUnread => readAt == null;

  AppNotification copyWith({DateTime? readAt}) => AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    linkPath: linkPath,
    entityType: entityType,
    entityId: entityId,
    readAt: readAt ?? this.readAt,
    createdAt: createdAt,
  );
}

/// One page of the inbox plus the server-reported totals.
final class NotificationInbox {
  const NotificationInbox({
    required this.items,
    required this.total,
    required this.unreadTotal,
    required this.limit,
    required this.offset,
  });

  final List<AppNotification> items;
  final int total;
  final int unreadTotal;
  final int limit;
  final int offset;

  bool get hasMore => offset + items.length < total;
}
