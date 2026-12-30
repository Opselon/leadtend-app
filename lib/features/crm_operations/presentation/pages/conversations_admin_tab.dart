import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/conversation_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Staff conversations (wave 42): the full conversations
/// group 4/4 (list, create, messages, record message).
///
/// The tab renders — and fetches — only with
/// `conversations.view`; creating needs
/// `conversations.manage`. Record-only: messages are stored
/// as an internal record and nothing is ever sent; approving
/// a message does not send it. Nothing is cached.
class ConversationsAdminTab extends ConsumerStatefulWidget {
  const ConversationsAdminTab({super.key});

  @override
  ConsumerState<ConversationsAdminTab> createState() =>
      _ConversationsAdminTabState();
}

class _ConversationsAdminTabState extends ConsumerState<ConversationsAdminTab> {
  String? _statusFilter;
  List<AdminConversation> _extra = const [];
  int _total = 0;
  bool _loadingMore = false;
  String? _loadMoreError;

  /// Bumped on filter change/refresh so a load-more response
  /// for a stale filter is discarded (wave 41 review pattern).
  int _generation = 0;

  Future<void> _loadMore(int loaded) async {
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    final result = await ref
        .read(operationsRepositoryProvider)
        .conversations(status: _statusFilter, offset: loaded);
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
    ref.invalidate(conversationsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final canManage = ref
        .watch(capabilitiesProvider)
        .has(Perm.conversationsManage);
    final conversations = ref.watch(conversationsProvider(_statusFilter ?? ''));
    return RefreshIndicator(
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
                        'Conversations',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (canManage)
                      FilledButton.icon(
                        onPressed: () => _openCreate(context),
                        icon: const Icon(Icons.add),
                        label: const Text('New conversation'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Recorded only — nothing is sent. Conversations '
                  'and their messages are an internal record; '
                  'approving a message never sends it.',
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in const [
                      null,
                      ...ConversationStatus.known,
                    ])
                      ChoiceChip(
                        label: Text(
                          status == null ? 'All' : Fmt.humanize(status),
                        ),
                        selected: _statusFilter == status,
                        onSelected: (_) => setState(() {
                          _generation++;
                          _loadingMore = false;
                          _statusFilter = status;
                          _extra = const [];
                          _loadMoreError = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                conversations.when(
                  data: (page) {
                    final items = [...page.items, ..._extra];
                    if (items.isEmpty) {
                      return const EmptyState(
                        compact: true,
                        icon: Icons.forum_outlined,
                        title: 'No conversations',
                        message:
                            'Conversations matching this filter will '
                            'appear here.',
                      );
                    }
                    final total = _extra.isEmpty ? page.total : _total;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final conversation in items) ...[
                          _ConversationCard(conversation: conversation),
                          const SizedBox(height: 10),
                        ],
                        if (items.length < total) ...[
                          Text(
                            'Showing ${items.length} of $total '
                            'conversations.',
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _loadingMore
                                ? null
                                : () => _loadMore(items.length),
                            child: Text(
                              _loadingMore
                                  ? 'Loading…'
                                  : 'Load more conversations',
                            ),
                          ),
                        ],
                        if (_loadMoreError != null) ...[
                          const SizedBox(height: 8),
                          NoticeBanner(message: _loadMoreError!, isError: true),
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
                      conversationsProvider(_statusFilter ?? ''),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCreate(BuildContext context) async {
    final form = _ConversationForm();
    final saved = await showAdminFormDialog(
      context,
      title: 'New conversation',
      submitLabel: 'Create conversation',
      onDispose: form.dispose,
      builder: form.build,
      onSubmit: () async {
        final input = form.input();
        final problem = input.validate();
        if (problem != null) return ValidationFailure(problem);
        final result = await ref
            .read(operationsRepositoryProvider)
            .createConversation(input);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (saved && context.mounted) {
      _refresh();
      showSnack(context, 'Conversation created.');
    }
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({required this.conversation});
  final AdminConversation conversation;

  @override
  Widget build(BuildContext context) {
    final count = conversation.messageCount;
    final activity = conversation.lastMessageAt ?? conversation.updatedAt;
    final details = [
      Fmt.humanize(conversation.channel),
      if (count != null) count == 1 ? '1 message' : '$count messages',
      if (activity != null) 'Last activity ${Fmt.dateTime(activity)}',
    ].join(' · ');
    return Card(
      child: ListTile(
        leading: const Icon(Icons.forum_outlined),
        title: Text(conversation.subject ?? 'No subject'),
        subtitle: Text(details),
        trailing: StatusChip(status: conversation.status),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ConversationDetailPage(conversation: conversation),
          ),
        ),
      ),
    );
  }
}

/// Create form state: channel, optional subject, and exactly
/// one linked record chosen by type with its UUID pasted in.
/// No picker infrastructure is invented for this wave.
final class _ConversationForm {
  final subject = TextEditingController();
  final linkedId = TextEditingController();
  String channel = ConversationChannel.known.first;
  String linkedType = 'lead';

  static const _linkedTypes = {
    'lead': 'Lead',
    'account': 'Account',
    'contact': 'Contact',
    'opportunity': 'Opportunity',
  };

  void dispose() {
    subject.dispose();
    linkedId.dispose();
  }

  ConversationInput input() => ConversationInput(
    channel: channel,
    subject: subject.text,
    leadId: linkedType == 'lead' ? linkedId.text : null,
    accountId: linkedType == 'account' ? linkedId.text : null,
    contactId: linkedType == 'contact' ? linkedId.text : null,
    opportunityId: linkedType == 'opportunity' ? linkedId.text : null,
  );

  Widget build() => StatefulBuilder(
    builder: (context, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: channel,
          decoration: const InputDecoration(labelText: 'Channel *'),
          items: [
            for (final c in ConversationChannel.known)
              DropdownMenuItem(value: c, child: Text(Fmt.humanize(c))),
          ],
          onChanged: (v) => setState(() => channel = v ?? channel),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: subject,
          decoration: const InputDecoration(labelText: 'Subject'),
        ),
        const SizedBox(height: 16),
        const Text('Link to one record:'),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: linkedType,
          decoration: const InputDecoration(labelText: 'Linked record type'),
          items: [
            for (final entry in _linkedTypes.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (v) => setState(() => linkedType = v ?? linkedType),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: linkedId,
          decoration: InputDecoration(
            labelText: '${_linkedTypes[linkedType]} ID (UUID) *',
          ),
        ),
      ],
    ),
  );
}
