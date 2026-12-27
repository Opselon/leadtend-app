/// Online support chat: the customer's own conversations with the
/// LeadTend team, plus the staff inbox (permission-gated). Pure Dart.
/// No fake typing indicators, presence or auto-replies exist anywhere
/// in this feature — only real server messages.
library;

final class SupportConversation {
  const SupportConversation({
    required this.id,
    this.subject,
    this.status,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.lastMessagePreview,

    /// Staff inbox only: who the conversation belongs to, when the
    /// server provides it.
    this.customerName,
    this.customerEmail,
    this.createdAt,
  });
  final String id;
  final String? subject;
  final String? status;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final String? lastMessagePreview;
  final String? customerName;
  final String? customerEmail;
  final DateTime? createdAt;

  bool get isClosed =>
      status == 'closed' || status == 'resolved' || status == 'done';
}

final class SupportChatMessage {
  const SupportChatMessage({
    required this.id,
    required this.body,
    this.senderRole,
    this.createdAt,
    this.readAt,
  });
  final String id;
  final String body;

  /// `customer` | `staff` (server vocabulary); anything else is shown
  /// as the other side, never guessed into a name.
  final String? senderRole;
  final DateTime? createdAt;
  final DateTime? readAt;

  bool get fromCustomer => senderRole == 'customer';
  bool get fromStaff => senderRole == 'staff' || senderRole == 'agent';
}
