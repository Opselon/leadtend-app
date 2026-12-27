import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';

/// Port for online support chat. Customer calls are scoped server-side
/// to the signed-in customer; staff calls require the
/// `support.chat.view/manage` permissions. Chat content is never
/// cached on device. Until the backend deploy, calls fail honestly
/// (404/403) and the UI shows an unavailable state.
abstract interface class SupportChatRepository {
  Future<Result<List<SupportConversation>>> myConversations();
  Future<Result<SupportConversation>> startConversation({
    required String subject,
    required String message,
  });
  Future<Result<List<SupportChatMessage>>> myMessages(String conversationId);
  Future<Result<SupportChatMessage>> sendMyMessage(
    String conversationId,
    String body,
  );
  Future<Result<void>> closeMyConversation(String conversationId);

  Future<Result<List<SupportConversation>>> staffConversations({
    String? status,
  });
  Future<Result<List<SupportChatMessage>>> staffMessages(String conversationId);
  Future<Result<SupportChatMessage>> sendStaffMessage(
    String conversationId,
    String body,
  );
  Future<Result<void>> setStaffStatus(String conversationId, String status);
}
