import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';

/// Support-chat read providers. Failures surface as AsyncError; the
/// pages show an honest unavailable state (the chat backend may not
/// be deployed yet) instead of crashing. The thread page polls its
/// provider every 10s while visible — no fake typing/presence.

final myConversationsProvider =
    FutureProvider.autoDispose<List<SupportConversation>>((ref) async {
      final result = await ref
          .watch(supportChatRepositoryProvider)
          .myConversations();
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final myMessagesProvider = FutureProvider.autoDispose
    .family<List<SupportChatMessage>, String>((ref, conversationId) async {
      final result = await ref
          .watch(supportChatRepositoryProvider)
          .myMessages(conversationId);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final staffConversationsProvider = FutureProvider.autoDispose
    .family<List<SupportConversation>, String?>((ref, status) async {
      final result = await ref
          .watch(supportChatRepositoryProvider)
          .staffConversations(status: status);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final staffMessagesProvider = FutureProvider.autoDispose
    .family<List<SupportChatMessage>, String>((ref, conversationId) async {
      final result = await ref
          .watch(supportChatRepositoryProvider)
          .staffMessages(conversationId);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });
