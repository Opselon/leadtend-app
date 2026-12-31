import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/usecases/operations_usecases.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/approval_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Approval center: queue grouped by kind, server kind filter, client-side
/// status/search over loaded items, bulk decisions behind
/// `approvals.decide`. Approving never sends anything.
class ApprovalCenterTab extends ConsumerStatefulWidget {
  const ApprovalCenterTab({super.key});

  @override
  ConsumerState<ApprovalCenterTab> createState() => _ApprovalCenterTabState();
}

class _ApprovalCenterTabState extends ConsumerState<ApprovalCenterTab> {
  final _scroll = ScrollController();
  final _searchFocus = FocusNode();
  final _searchController = TextEditingController();
  bool _bulkBusy = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.pixels > position.maxScrollExtent - 480) {
      ref.read(approvalQueueProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final queue = ref.watch(approvalQueueProvider);
    final state = queue.value;
    // Quick/bulk decisions need approvals.decide exactly, and
    // pause while the loaded rows are stale (failed refresh)
    // until a retry refresh succeeds (wave 82).
    final canDecide =
        capabilities.has(Perm.approvalsDecide) && state?.refreshFailure == null;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            _searchFocus.requestFocus,
      },
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Focus(
                    focusNode: _searchFocus,
                    child: SearchField(
                      controller: _searchController,
                      hint: 'Search loaded drafts by business, title or text',
                      onChanged: (value) => ref
                          .read(approvalQueueProvider.notifier)
                          .setQuery(value),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      ChoiceChip(
                        label: const Text('All kinds'),
                        selected: state?.kindFilter == null,
                        onSelected: (_) => ref
                            .read(approvalQueueProvider.notifier)
                            .setKindFilter(null),
                      ),
                      for (final kind in ApprovalKind.known)
                        ChoiceChip(
                          label: Text(
                            kind == ApprovalKind.messageDraft
                                ? 'Messages'
                                : 'Proposals',
                          ),
                          selected: state?.kindFilter == kind,
                          onSelected: (_) => ref
                              .read(approvalQueueProvider.notifier)
                              .setKindFilter(kind),
                        ),
                      if (state != null) ...[
                        for (final status in approvalStatuses(state.items))
                          ChoiceChip(
                            label: Text(Fmt.humanize(status)),
                            selected: state.statusFilter == status,
                            onSelected: (selected) => ref
                                .read(approvalQueueProvider.notifier)
                                .setStatusFilter(selected ? status : null),
                          ),
                      ],
                    ],
                  ),
                  if (capabilities.has(Perm.analyticsView)) ...[
                    const SizedBox(height: 10),
                    const _AgingSummary(),
                  ],
                  if (state != null && state.items.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      state.hasMore
                          ? 'Showing ${state.visible.length} of '
                                '${state.items.length} loaded '
                                '(${state.total} in queue). Search and status '
                                'filter apply to loaded items.'
                          : 'Showing ${state.visible.length} of '
                                '${state.total} in queue.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (state?.refreshFailure != null) ...[
                    const SizedBox(height: 10),
                    NoticeBanner(
                      isError: true,
                      message:
                          'This queue may be stale: refreshing failed '
                          '(${state!.refreshFailure!.message}). Decisions '
                          'are paused until a refresh succeeds.',
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () =>
                          ref.read(approvalQueueProvider.notifier).refresh(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry refresh'),
                    ),
                  ],
                  if (canDecide && state != null && state.items.isNotEmpty)
                    _SelectionBar(
                      state: state,
                      busy: _bulkBusy,
                      onSelectVisible: () => ref
                          .read(approvalQueueProvider.notifier)
                          .selectVisible(),
                      onClear: () => ref
                          .read(approvalQueueProvider.notifier)
                          .clearSelection(),
                      onBulk: (approve) => _bulkDecide(state, approve),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: queue.when(
              data: (data) => _buildList(data, canDecide, capabilities),
              loading: () => const SkeletonList(),
              error: (error, _) => ErrorState(
                failure: error is Failure
                    ? error
                    : UnknownFailure(error.toString()),
                onRetry: () =>
                    ref.read(approvalQueueProvider.notifier).refresh(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    ApprovalQueueState state,
    bool canDecide,
    Capabilities capabilities,
  ) {
    if (state.items.isEmpty) {
      return EmptyState(
        icon: Icons.rate_review_outlined,
        title: 'Approval queue is empty',
        message:
            'Drafts awaiting review will appear here. '
            'Approving never sends anything by itself.',
        action: OutlinedButton.icon(
          onPressed: () => ref.read(approvalQueueProvider.notifier).refresh(),
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      );
    }
    final visible = state.visible;
    if (visible.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_outlined,
        title: 'No loaded drafts match',
        message:
            'Search and status filter apply to the '
            '${state.items.length} loaded items'
            '${state.hasMore ? ' of ${state.total} in the queue' : ''}.',
        action: OutlinedButton(
          onPressed: () {
            ref.read(approvalQueueProvider.notifier).setStatusFilter(null);
            _searchController.clear();
            ref.read(approvalQueueProvider.notifier).setQuery('');
          },
          child: const Text('Clear search and status'),
        ),
      );
    }

    final rows = <Widget>[];
    final grouped = state.kindFilter == null;
    if (grouped) {
      for (final (kind, items) in groupApprovalsByKind(visible)) {
        rows.add(_GroupHeader(kind: kind, count: items.length));
        rows.addAll([
          for (final item in items)
            _ApprovalCard(
              item: item,
              canDecide: canDecide,
              canViewLead: capabilities.has(Perm.leadsView),
              selected: state.selection.contains(item.ref),
              onToggleSelection: () => ref
                  .read(approvalQueueProvider.notifier)
                  .toggleSelection(item.ref),
              onDecide: (approve) => _decide(item, approve),
            ),
        ]);
      }
    } else {
      rows.addAll([
        for (final item in visible)
          _ApprovalCard(
            item: item,
            canDecide: canDecide,
            canViewLead: capabilities.has(Perm.leadsView),
            selected: state.selection.contains(item.ref),
            onToggleSelection: () => ref
                .read(approvalQueueProvider.notifier)
                .toggleSelection(item.ref),
            onDecide: (approve) => _decide(item, approve),
          ),
      ]);
    }
    rows.add(_ListFooter(state: state));

    return RefreshIndicator(
      onRefresh: () => ref.read(approvalQueueProvider.notifier).refresh(),
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        itemCount: rows.length,
        itemBuilder: (context, index) => PageBody(child: rows[index]),
      ),
    );
  }

  /// Quick decision straight from the queue row (wave 82) via
  /// POST /approval-queue/{kind}/{id}/approve|reject
  /// (approvals.decide, optional `review_note`). The confirm
  /// names the item, discloses approval never sends, and a
  /// refusal stays verbatim in-dialog; the row only changes
  /// after the server confirms and the queue refreshes.
  Future<void> _decide(ApprovalItem item, bool approve) async {
    final note = TextEditingController();
    ApprovalQueueDecision? decision;
    final subject = item.title == null
        ? 'draft for ${item.businessName}'
        : '"${item.title}" for ${item.businessName}';
    final done = await showAdminFormDialog(
      context,
      title: '${approve ? 'Approve' : 'Reject'} $subject?',
      submitLabel: approve ? 'Approve' : 'Reject',
      destructive: !approve,
      onDispose: note.dispose,
      builder: () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoticeBanner(
            message: approve
                ? approvalNeverSends
                : 'Rejecting marks the draft rejected internally and '
                      'records the decision in the audit history. '
                      'Nothing is sent to the lead.',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: note,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: approve
                  ? 'Review note (optional)'
                  : 'Reason (optional)',
              hintText: 'Recorded in the decision history',
            ),
          ),
        ],
      ),
      onSubmit: () async {
        final repository = ref.read(operationsRepositoryProvider);
        final result = approve
            ? await repository.queueApprove(
                item.kind,
                item.id,
                reviewNote: note.text,
              )
            : await repository.queueReject(
                item.kind,
                item.id,
                reviewNote: note.text,
              );
        return result.fold((value) {
          decision = value;
          return null;
        }, (failure) => failure);
      },
    );
    if (!done || !mounted) return;
    final status = decision?.status;
    showSnack(
      context,
      '${approve ? 'Approved' : 'Rejected'}'
      '${status == null || status.isEmpty ? '' : ' (server status: $status)'}'
      '. Nothing was sent.',
    );
    unawaited(ref.read(approvalQueueProvider.notifier).refresh());
    ref.invalidate(approvalAgingProvider);
  }

  Future<void> _bulkDecide(ApprovalQueueState state, bool approve) async {
    final selected = state.selection.toList();
    if (selected.isEmpty || _bulkBusy) return;
    final note = await showApprovalDecisionDialog(
      context,
      approve: approve,
      subject: '',
      count: selected.length,
    );
    if (note == null || !mounted) return;
    setState(() => _bulkBusy = true);
    final repository = ref.read(operationsRepositoryProvider);
    final result = approve
        ? await repository.bulkApprove(selected, note: note)
        : await repository.bulkReject(selected, note: note);
    if (!mounted) return;
    setState(() => _bulkBusy = false);
    await result.fold((bulk) async {
      ref.read(approvalQueueProvider.notifier).applyBulkResult(bulk);
      await ref.read(approvalQueueProvider.notifier).refresh();
      ref.invalidate(approvalAgingProvider);
      if (!mounted) return;
      await showBulkApprovalReport(
        context,
        approve: approve,
        result: bulk,
        labels: {
          for (final item in state.items)
            item.ref: '${approvalKindLabel(item.kind)} · ${item.businessName}',
        },
      );
    }, (failure) async => showSnack(context, failure.message));
  }
}

class _AgingSummary extends ConsumerWidget {
  const _AgingSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aging = ref.watch(approvalAgingProvider);
    return aging.when(
      data: (data) => ApprovalAgingStrip(aging: data),
      loading: () => const SizedBox.shrink(),
      error: (error, _) => Row(
        children: [
          Expanded(
            child: Text(
              'Aging summary unavailable.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Retry aging summary',
            icon: const Icon(Icons.refresh, size: 18),
            onPressed: () => ref.invalidate(approvalAgingProvider),
          ),
        ],
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.state,
    required this.busy,
    required this.onSelectVisible,
    required this.onClear,
    required this.onBulk,
  });
  final ApprovalQueueState state;
  final bool busy;
  final VoidCallback onSelectVisible;
  final VoidCallback onClear;
  final void Function(bool approve) onBulk;

  @override
  Widget build(BuildContext context) {
    final count = state.selection.length;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            count == 0 ? 'Bulk decisions:' : '$count selected',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          TextButton(
            onPressed: busy ? null : onSelectVisible,
            child: const Text('Select all shown'),
          ),
          if (count > 0) ...[
            TextButton(
              onPressed: busy ? null : onClear,
              child: const Text('Clear'),
            ),
            FilledButton.icon(
              onPressed: busy ? null : () => onBulk(true),
              icon: const Icon(Icons.done_all_outlined),
              label: Text('Approve $count'),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : () => onBulk(false),
              icon: const Icon(Icons.block_outlined),
              label: Text('Reject $count'),
            ),
          ],
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.kind, required this.count});
  final String kind;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Text(
        '${approvalKindLabel(kind)}s · $count shown',
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _ListFooter extends ConsumerWidget {
  const _ListFooter({required this.state});
  final ApprovalQueueState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.loadMoreFailure != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Text(state.loadMoreFailure!.message),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () =>
                  ref.read(approvalQueueProvider.notifier).loadMore(),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry loading more'),
            ),
          ],
        ),
      );
    }
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: () =>
                ref.read(approvalQueueProvider.notifier).loadMore(),
            icon: const Icon(Icons.expand_more),
            label: Text(
              'Load more (${state.items.length} of ${state.total} loaded)',
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 8);
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({
    required this.item,
    required this.canDecide,
    required this.canViewLead,
    required this.selected,
    required this.onToggleSelection,
    required this.onDecide,
  });
  final ApprovalItem item;
  final bool canDecide;
  final bool canViewLead;
  final bool selected;
  final VoidCallback onToggleSelection;
  final void Function(bool approve) onDecide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () =>
              context.push('/crm/operations/approvals/${item.kind}/${item.id}'),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (canDecide && item.isDecidable)
                      Semantics(
                        label: 'Select ${item.businessName} for bulk decision',
                        child: Checkbox(
                          value: selected,
                          onChanged: (_) => onToggleSelection(),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.businessName,
                            style: theme.textTheme.titleMedium,
                          ),
                          if (item.title != null)
                            Text(
                              item.title!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    StatusChip(status: item.status ?? item.kind),
                  ],
                ),
                if (item.excerpt != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    item.excerpt!,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusChip(status: item.kind),
                    WaitingChip(createdAt: item.createdAt),
                    if (item.version != null)
                      StatusChip(status: 'v${item.version}'),
                    if (item.origin != null) StatusChip(status: item.origin),
                    Text(
                      Fmt.dateTime(item.createdAt),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => context.push(
                        '/crm/operations/approvals/${item.kind}/${item.id}',
                      ),
                      icon: const Icon(Icons.rate_review_outlined),
                      label: const Text('Review'),
                    ),
                    if (canViewLead && item.leadId != null)
                      OutlinedButton.icon(
                        onPressed: () =>
                            context.push('/crm/leads/${item.leadId}'),
                        icon: const Icon(Icons.person_outline),
                        label: const Text('View lead'),
                      ),
                    if (canDecide && item.isDecidable) ...[
                      FilledButton.icon(
                        key: Key('queue-approve-${item.id}'),
                        onPressed: () => onDecide(true),
                        icon: const Icon(Icons.check),
                        label: const Text('Approve'),
                      ),
                      OutlinedButton.icon(
                        key: Key('queue-reject-${item.id}'),
                        onPressed: () => onDecide(false),
                        icon: const Icon(Icons.close),
                        label: const Text('Reject'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
