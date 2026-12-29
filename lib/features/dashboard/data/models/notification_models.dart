import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/app_notification.dart';

/// Parsers for the flat notification responses (no envelope).
abstract final class NotificationModels {
  static AppNotification notification(JsonMap json) => AppNotification(
    id: json.str('id') ?? '',
    kind: json.str('kind') ?? '',
    title: json.str('title') ?? '',
    body: json.str('body') ?? '',
    linkPath: json.str('link_path'),
    entityType: json.str('entity_type'),
    entityId: json.str('entity_id'),
    readAt: json.date('read_at'),
    createdAt: json.date('created_at'),
  );

  static NotificationInbox inbox(JsonMap json) => NotificationInbox(
    items: json.nestedList('items').map(notification).toList(growable: false),
    total: json.integer('total') ?? 0,
    unreadTotal: json.integer('unread_total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );
}
