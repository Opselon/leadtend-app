import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';
import 'package:leadtend_app/features/support/presentation/controllers/support_chat_controller.dart';
import 'package:material_ui/material_ui.dart';

Failure _asFailure(Object error, String fallback) =>
    error is Failure ? error : UnknownFailure(fallback);

/// Honest degradation when the chat backend is not deployed yet.
class ChatUnavailable extends StatelessWidget {
  const ChatUnavailable({super.key, required this.failure, this.onRetry});
  final Failure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final notYet = failure is NotFoundFailure;
    final forbidden = failure is ForbiddenFailure;
    return EmptyState(
      icon: forbidden
          ? Icons.lock_outline
          : notYet
          ? Icons.hourglass_empty_outlined
          : Icons.cloud_off_outlined,
      title: forbidden
          ? 'No access to support chat'
          : notYet
          ? 'Support chat is not available yet'
          : 'Could not load support chat',
      message: forbidden
          ? 'Your account does not include support-chat access yet.'
          : notYet
          ? 'Online chat is rolling out on the LeadTend server. '
                'Until it is live, use the contact form and official '
                'channels on the Support page.'
          : failure.message,
      action: onRetry == null
          ? null
          : FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
      secondaryAction: FilledButton.tonalIcon(
        onPressed: () => context.go('/support'),
        icon: const Icon(Icons.support_agent_outlined),
        label: const Text('Other support channels'),
      ),
    );
  }
}

/// Customer conversation list (`/support/chat`).
class SupportChatListPage extends ConsumerWidget {
  const SupportChatListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(myConversationsProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newConversation(context, ref),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('New conversation'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(myConversationsProvider),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(
              child: PageHeader(
                title: 'Support chat',
                subtitle: 'Your conversations with the LeadTend team',
              ),
            ),
            conversations.when(
              loading: () => const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: SkeletonList(rows: 4, shrinkWrap: true),
                ),
              ),
              error: (error, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: ChatUnavailable(
                    failure: _asFailure(error, 'Could not load chat.'),
                    onRetry: () => ref.invalidate(myConversationsProvider),
                  ),
                ),
              ),
              data: (list) => _ConversationSliver(
                conversations: list,
                emptyTitle: 'No conversations yet',
                emptyMessage:
                    'Start a conversation and the LeadTend team will '
                    'reply here.',
                onTap: (c) =>
                    context.push('/support/chat/${c.id}', extra: c.subject),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _newConversation(BuildContext context, WidgetRef ref) async {
    final created = await showModalBottomSheet<SupportConversation>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const NewConversationForm(),
    );
    if (created == null || !context.mounted) return;
    ref.invalidate(myConversationsProvider);
    await context.push('/support/chat/${created.id}', extra: created.subject);
  }
}

/// Staff inbox (`/support/inbox`), permission-gated by the router
/// and re-checked here so the page never renders without the key.
class SupportInboxPage extends ConsumerStatefulWidget {
  const SupportInboxPage({super.key});

  @override
  ConsumerState<SupportInboxPage> createState() => _SupportInboxPageState();
}

class _SupportInboxPageState extends ConsumerState<SupportInboxPage> {
  String? _status;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.supportChatView)) {
      return const ChatUnavailable(
        failure: ForbiddenFailure('Missing support.chat.view permission.'),
      );
    }
    final conversations = ref.watch(staffConversationsProvider(_status));
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffConversationsProvider),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(
            child: PageHeader(
              title: 'Support inbox',
              subtitle: 'Customer conversations waiting for the team',
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: PageBody(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _status == null,
                      onSelected: (_) => setState(() => _status = null),
                    ),
                    for (final status in const [
                      'open',
                      'pending',
                      'resolved',
                      'closed',
                    ])
                      ChoiceChip(
                        label: Text(Fmt.humanize(status)),
                        selected: _status == status,
                        onSelected: (_) => setState(() => _status = status),
                      ),
                  ],
                ),
              ),
            ),
          ),
          conversations.when(
            loading: () => const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: SkeletonList(rows: 4, shrinkWrap: true),
              ),
            ),
            error: (error, _) => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: ChatUnavailable(
                  failure: _asFailure(error, 'Could not load inbox.'),
                  onRetry: () => ref.invalidate(staffConversationsProvider),
                ),
              ),
            ),
            data: (list) => _ConversationSliver(
              conversations: list,
              staff: true,
              emptyTitle: 'Inbox is empty',
              emptyMessage: 'No customer conversations match this filter.',
              onTap: (c) =>
                  context.push('/support/inbox/${c.id}', extra: c.subject),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationSliver extends StatelessWidget {
  const _ConversationSliver({
    required this.conversations,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.onTap,
    this.staff = false,
  });
  final List<SupportConversation> conversations;
  final String emptyTitle;
  final String emptyMessage;
  final ValueChanged<SupportConversation> onTap;
  final bool staff;

  @override
  Widget build(BuildContext context) {
    if (conversations.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
          child: EmptyState(
            icon: Icons.forum_outlined,
            title: emptyTitle,
            message: emptyMessage,
          ),
        ),
      );
    }
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(inset, 0, inset, 96),
      sliver: SliverList.separated(
        itemCount: conversations.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final conversation = conversations[i];
          final theme = Theme.of(context);
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onTap(conversation),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      child: Icon(
                        staff
                            ? Icons.person_outline
                            : Icons.support_agent_outlined,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            conversation.subject ?? 'Support conversation',
                            style: theme.textTheme.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (staff &&
                              (conversation.customerName != null ||
                                  conversation.customerEmail != null))
                            Text(
                              conversation.customerName ??
                                  conversation.customerEmail!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          if (conversation.lastMessagePreview != null)
                            Text(
                              conversation.lastMessagePreview!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          Text(
                            Fmt.dateTime(conversation.lastMessageAt),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (conversation.status != null)
                          StatusChip(status: conversation.status),
                        if (conversation.unreadCount > 0) ...[
                          const SizedBox(height: 8),
                          Badge(label: Text('${conversation.unreadCount}')),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// New conversation form (subject + first message).
class NewConversationForm extends ConsumerStatefulWidget {
  const NewConversationForm({super.key});

  @override
  ConsumerState<NewConversationForm> createState() =>
      _NewConversationFormState();
}

class _NewConversationFormState extends ConsumerState<NewConversationForm> {
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(supportChatRepositoryProvider)
        .startConversation(subject: _subject.text, message: _message.text);
    if (!mounted) return;
    result.fold(
      (conversation) => Navigator.of(context).pop(conversation),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(
              'New conversation',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _subject,
              decoration: const InputDecoration(
                labelText: 'Subject *',
                hintText: 'What do you need help with?',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Subject is required'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _message,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Message *',
                hintText: 'Describe your question or issue…',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Message is required'
                  : null,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(_saving ? 'Sending…' : 'Start conversation'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chat thread for customer (`staff: false`) and staff inbox.
/// Polls every 10s while the page is visible and the app is in the
/// foreground; pauses in the background. No fake typing/presence.
class SupportChatThreadPage extends ConsumerStatefulWidget {
  const SupportChatThreadPage({
    super.key,
    required this.conversationId,
    this.subject,
    this.staff = false,
  });
  final String conversationId;
  final String? subject;
  final bool staff;

  @override
  ConsumerState<SupportChatThreadPage> createState() =>
      _SupportChatThreadPageState();
}

class _SupportChatThreadPageState extends ConsumerState<SupportChatThreadPage>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _poll;
  bool _sending = false;
  int _lastCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _startPolling();
    } else {
      _poll?.cancel();
      _poll = null;
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) _refresh();
    });
  }

  void _refresh() {
    if (widget.staff) {
      ref.invalidate(staffMessagesProvider(widget.conversationId));
    } else {
      ref.invalidate(myMessagesProvider(widget.conversationId));
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    final repo = ref.read(supportChatRepositoryProvider);
    final result = widget.staff
        ? await repo.sendStaffMessage(widget.conversationId, body)
        : await repo.sendMyMessage(widget.conversationId, body);
    if (!mounted) return;
    setState(() => _sending = false);
    result.fold((_) {
      _input.clear();
      _refresh();
      _scrollToBottom();
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _close() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Close conversation?',
      message: 'You can start a new conversation any time.',
      confirmLabel: 'Close',
    );
    if (!confirmed || !mounted) return;
    final result = await ref
        .read(supportChatRepositoryProvider)
        .closeMyConversation(widget.conversationId);
    if (!mounted) return;
    result.fold((_) {
      showSnack(context, 'Conversation closed');
      ref.invalidate(myConversationsProvider);
      context.pop();
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _setStatus(String status) async {
    final result = await ref
        .read(supportChatRepositoryProvider)
        .setStaffStatus(widget.conversationId, status);
    if (!mounted) return;
    result.fold((_) {
      showSnack(context, 'Status set to ${Fmt.humanize(status)}');
      ref.invalidate(staffConversationsProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.staff
        ? ref.watch(staffMessagesProvider(widget.conversationId))
        : ref.watch(myMessagesProvider(widget.conversationId));
    final caps = ref.watch(capabilitiesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.subject ?? 'Support conversation'),
        actions: [
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          if (widget.staff && caps.has(Perm.supportChatManage))
            PopupMenuButton<String>(
              tooltip: 'Set status',
              onSelected: _setStatus,
              itemBuilder: (_) => [
                for (final status in const [
                  'open',
                  'pending',
                  'resolved',
                  'closed',
                ])
                  PopupMenuItem(
                    value: status,
                    child: Text(Fmt.humanize(status)),
                  ),
              ],
            )
          else if (!widget.staff)
            IconButton(
              tooltip: 'Close conversation',
              onPressed: _close,
              icon: const Icon(Icons.check_circle_outline),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(20),
                child: SkeletonList(rows: 4, shrinkWrap: true),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.all(20),
                child: ChatUnavailable(
                  failure: _asFailure(error, 'Could not load messages.'),
                  onRetry: _refresh,
                ),
              ),
              data: (list) {
                if (list.length != _lastCount) {
                  _lastCount = list.length;
                  _scrollToBottom();
                }
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.forum_outlined,
                    title: 'No messages yet',
                    message: 'Write the first message below.',
                  );
                }
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  itemCount: list.length,
                  itemBuilder: (context, i) => _MessageBubble(
                    message: list[i],
                    mine: widget.staff
                        ? list[i].fromStaff
                        : list[i].fromCustomer,
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Write a message…',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_outlined),
                    label: const Text('Send'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.mine});
  final SupportChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mine
                  ? 'You'
                  : message.fromStaff
                  ? 'LeadTend team'
                  : message.fromCustomer
                  ? 'Customer'
                  : Fmt.humanize(message.senderRole),
              style: theme.textTheme.labelSmall?.copyWith(
                color: mine ? scheme.onPrimary : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              message.body,
              style: TextStyle(
                color: mine ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              Fmt.dateTime(message.createdAt),
              style: theme.textTheme.labelSmall?.copyWith(
                color: mine
                    ? scheme.onPrimary.withValues(alpha: 0.8)
                    : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
