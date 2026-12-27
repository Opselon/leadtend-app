import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/support/data/datasources/support_chat_remote_datasource.dart';
import 'package:leadtend_app/features/support/data/models/support_chat_models.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_chat_repository.dart';

final class SupportChatRepositoryImpl implements SupportChatRepository {
  const SupportChatRepositoryImpl(this._remote);
  final SupportChatRemoteDataSource _remote;

  List<SupportConversation> _conversations(Object? body) => [
    for (final row in SupportChatModels.rows(body))
      SupportChatModels.conversation(row),
  ];

  List<SupportChatMessage> _messages(Object? body) => [
    for (final row in SupportChatModels.rows(body))
      SupportChatModels.message(row),
  ];

  @override
  Future<Result<List<SupportConversation>>> myConversations() async {
    final result = await _remote.myConversations();
    return result.fold((body) => Ok(_conversations(body)), Err.new);
  }

  @override
  Future<Result<SupportConversation>> startConversation({
    required String subject,
    required String message,
  }) async {
    final result = await _remote.startConversation({
      'subject': subject.trim(),
      'message': message.trim(),
      'body': message.trim(),
    });
    return result.fold(
      (json) => Ok(SupportChatModels.conversation(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<SupportChatMessage>>> myMessages(
    String conversationId,
  ) async {
    final result = await _remote.myMessages(conversationId);
    return result.fold((body) => Ok(_messages(body)), Err.new);
  }

  @override
  Future<Result<SupportChatMessage>> sendMyMessage(
    String conversationId,
    String body,
  ) async {
    final result = await _remote.sendMyMessage(conversationId, {
      'body': body.trim(),
    });
    return result.fold((json) => Ok(SupportChatModels.message(json)), Err.new);
  }

  @override
  Future<Result<void>> closeMyConversation(String conversationId) =>
      _remote.closeMyConversation(conversationId);

  @override
  Future<Result<List<SupportConversation>>> staffConversations({
    String? status,
  }) async {
    final result = await _remote.staffConversations({
      if (status != null && status.isNotEmpty) 'status': status,
    });
    return result.fold((body) => Ok(_conversations(body)), Err.new);
  }

  @override
  Future<Result<List<SupportChatMessage>>> staffMessages(
    String conversationId,
  ) async {
    final result = await _remote.staffMessages(conversationId);
    return result.fold((body) => Ok(_messages(body)), Err.new);
  }

  @override
  Future<Result<SupportChatMessage>> sendStaffMessage(
    String conversationId,
    String body,
  ) async {
    final result = await _remote.sendStaffMessage(conversationId, {
      'body': body.trim(),
    });
    return result.fold((json) => Ok(SupportChatModels.message(json)), Err.new);
  }

  @override
  Future<Result<void>> setStaffStatus(String conversationId, String status) =>
      _remote.setStaffStatus(conversationId, {'status': status});
}
