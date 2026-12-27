import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';

/// Defensive parsing for support-chat payloads: `{items:[...]}` or a
/// bare list; single objects bare or wrapped (`{conversation:{...}}`,
/// `{message:{...}}`). Missing fields stay null.
abstract final class SupportChatModels {
  static List<JsonMap> rows(Object? body) {
    if (body is List) return asJsonMapList(body);
    final map = asJsonMap(body);
    for (final key in const ['items', 'data', 'conversations', 'messages']) {
      final list = map.nestedList(key);
      if (list.isNotEmpty) return list;
    }
    return const [];
  }

  static JsonMap _unwrap(JsonMap json, List<String> keys) {
    for (final key in keys) {
      final nested = json.nested(key);
      if (nested.isNotEmpty) return nested;
    }
    return json;
  }

  static SupportConversation conversation(JsonMap json) {
    final row = _unwrap(json, const ['conversation']);
    final customer = row.nested('customer');
    return SupportConversation(
      id: row.str('id') ?? '',
      subject: row.str('subject'),
      status: row.str('status'),
      lastMessageAt: row.date('last_message_at'),
      unreadCount: row.integer('unread_count') ?? 0,
      lastMessagePreview: row.str('last_message_preview'),
      customerName:
          row.str('customer_name') ??
          customer.str('name') ??
          customer.str('display_name'),
      customerEmail: row.str('customer_email') ?? customer.str('email'),
      createdAt: row.date('created_at'),
    );
  }

  static SupportChatMessage message(JsonMap json) {
    final row = _unwrap(json, const ['message']);
    return SupportChatMessage(
      id: row.str('id') ?? '',
      body: row.str('body') ?? '',
      senderRole: row.str('sender_role') ?? row.str('sender'),
      createdAt: row.date('created_at'),
      readAt: row.date('read_at'),
    );
  }
}
