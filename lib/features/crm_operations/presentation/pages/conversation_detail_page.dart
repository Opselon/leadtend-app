import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// One conversation's recorded messages (wave 42), newest
/// first. Record-only: recording a message stores it as an
/// internal record — nothing is sent, and approving a
/// message never sends it. Recording needs
/// `conversations.manage` and an explicit confirmation.
class ConversationDetailPage extends ConsumerStatefulWidget {
  const ConversationDetailPage({super.key, required this.conversation});
  final AdminConversation conversation;

  @override
  ConsumerState<ConversationDetailPage> createState() =>
      _ConversationDetailPageState();
}

class _ConversationDetailPageState
    extends ConsumerState<ConversationDetailPage> {
  List<ConversationMessage> _extra = const [];
  int _total = 0;
  bool _loadingMore = false;
  String? _loadMoreError;

  /// Bumped on refresh/record so a load-more response for a
  /// stale list is discarded (wave 41 review pattern).
  int _generation = 0;

  String get _conversationId => widget.conversation.id;

  Future<void> _loadMore(int loaded) async {
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    final result = await ref
        .read(operationsRepositoryProvider)
        .conversationMessages(_conversationId, offset: loaded);
    if (!mounted || generation != _generation) return;
    result.fold(
      (page) => setState(() {
        _extra = [..._extra, ...page.items];
        _total = page.total;
        _loadingMore = false;
      }),
      (failure) => setState(() {
        _loadingMore = false;
        _loadMoreError = failure.message;
      }),
    );
  }

  void _refresh() {
    _generation++;
    setState(() {
      _extra = const [];
      _loadingMore = false;
      _loadMoreError = null;
    });
    ref.invalidate(conversationMessagesProvider(_conversationId));
  }

  @override
  Widget build(BuildContext context) {
    final conversation = widget.conversation;
    final canManage = ref
        .watch(capabilitiesProvider)
        .has(Perm.conversationsManage);
    final messages = ref.watch(conversationMessagesProvider(_conversationId));
    return Scaffold(
      appBar: AppBar(title: Text(conversation.subject ?? 'No subject')),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${Fmt.humanize(conversation.channel)} · '
                          '${Fmt.humanize(conversation.status)}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (canManage)
                        FilledButton.icon(
                          onPressed: () => _openRecord(context),
                          icon: const Icon(Icons.note_add_outlined),
                          label: const Text('Record message'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Recorded only — nothing is sent. Approving a '
                    'message never sends it.',
                  ),
                  const SizedBox(height: 16),
                  messages.when(
                    data: (page) {
                      final items = [...page.items, ..._extra];
                      if (items.isEmpty) {
                        return const EmptyState(
                          compact: true,
                          icon: Icons.forum_outlined,
                          title: 'No messages recorded',
                          message:
                              'Recorded messages for this conversation '
                              'will appear here.',
                        );
                      }
                      final total = _extra.isEmpty ? page.total : _total;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final message in items) ...[
                            _MessageCard(message: message),
                            const SizedBox(height: 10),
                          ],
                          if (items.length < total) ...[
                            Text(
                              'Showing ${items.length} of $total '
                              'messages.',
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: _loadingMore
                                  ? null
                                  : () => _loadMore(items.length),
                              child: Text(
                                _loadingMore
                                    ? 'Loading…'
                                    : 'Load more messages',
                              ),
                            ),
                          ],
                          if (_loadMoreError != null) ...[
                            const SizedBox(height: 8),
                            NoticeBanner(
                              message: _loadMoreError!,
                              isError: true,
                            ),
                          ],
                        ],
                      );
                    },
                    loading: () => const SkeletonList(shrinkWrap: true),
                    error: (error, _) => ErrorState(
                      failure: error is Failure
                          ? error
                          : UnknownFailure(error.toString()),
                      onRetry: () => ref.invalidate(
                        conversationMessagesProvider(_conversationId),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRecord(BuildContext context) async {
    final form = _MessageForm();
    final reviewed = await showAdminFormDialog(
      context,
      title: 'Record message',
      submitLabel: 'Review',
      onDispose: form.dispose,
      builder: form.build,
      onSubmit: () async {
        // Validation only — nothing is recorded until the
        // explicit confirmation below.
        final problem = form.input().validate();
        return problem == null ? null : ValidationFailure(problem);
      },
    );
    if (!reviewed || !context.mounted) return;
    // Capture before the form controllers are disposed.
    final input = form.input();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Record this message?'),
        content: const Text(
          'Recorded only — nothing is sent. The message is '
          'stored as an internal record on this conversation; '
          'approving it later never sends it either.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Record message'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await ref
        .read(operationsRepositoryProvider)
        .recordConversationMessage(_conversationId, input);
    if (!context.mounted) return;
    result.fold((_) {
      _refresh();
      showSnack(context, 'Message recorded. Nothing was sent.');
    }, (failure) => showSnack(context, failure.message));
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});
  final ConversationMessage message;

  @override
  Widget build(BuildContext context) {
    final meta = [
      Fmt.humanize(message.channel),
      if (message.occurredAt != null) Fmt.dateTime(message.occurredAt),
    ].join(' · ');
    return Card(
      child: ListTile(
        leading: Icon(switch (message.direction) {
          'inbound' => Icons.call_received_outlined,
          'internal_note' => Icons.sticky_note_2_outlined,
          _ => Icons.call_made_outlined,
        }),
        title: Text(
          [
            Fmt.humanize(message.direction),
            if (message.subject != null) message.subject!,
          ].join(' · '),
        ),
        subtitle: Text(
          [if (message.body != null) message.body!, meta].join('\n'),
        ),
        trailing: StatusChip(status: message.status),
      ),
    );
  }
}

/// Record-message form state. Channel is not asked: the
/// server defaults it to the conversation channel.
final class _MessageForm {
  final subject = TextEditingController();
  final body = TextEditingController();
  String direction = 'outbound';
  String status = 'recorded';

  void dispose() {
    subject.dispose();
    body.dispose();
  }

  MessageInput input() => MessageInput(
    direction: direction,
    body: body.text,
    subject: subject.text,
    status: status,
  );

  Widget build() => StatefulBuilder(
    builder: (context, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Recorded only — nothing is sent, whatever status '
          'you choose.',
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: direction,
          decoration: const InputDecoration(labelText: 'Direction *'),
          items: [
            for (final d in MessageDirection.known)
              DropdownMenuItem(value: d, child: Text(Fmt.humanize(d))),
          ],
          onChanged: (v) => setState(() => direction = v ?? direction),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: status,
          decoration: const InputDecoration(labelText: 'Status'),
          items: [
            for (final s in MessageStatus.known)
              DropdownMenuItem(value: s, child: Text(Fmt.humanize(s))),
          ],
          onChanged: (v) => setState(() => status = v ?? status),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: subject,
          decoration: const InputDecoration(labelText: 'Subject'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: body,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Body *'),
        ),
      ],
    ),
  );
}
