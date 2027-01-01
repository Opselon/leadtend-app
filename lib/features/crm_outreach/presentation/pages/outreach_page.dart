import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/controllers/outreach_controller.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/widgets/outreach_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff outreach planner: planned queue, first-batch
/// candidates, suppressions and settings — all 9 backend outreach
/// operations. Renders and fetches only with `outreach.view`; write
/// actions only with `outreach.manage` (exact backend rbac_guard
/// keys). Planning NEVER sends: there is no send action here or in
/// the backend contract.
class OutreachPage extends ConsumerStatefulWidget {
  const OutreachPage({super.key});

  @override
  ConsumerState<OutreachPage> createState() => _OutreachPageState();
}

class _OutreachPageState extends ConsumerState<OutreachPage> {
  int _tab = 0;

  static const _tabs = <(String, IconData)>[
    ('Queue', Icons.event_note_outlined),
    ('First batch', Icons.auto_awesome_outlined),
    ('Suppressions', Icons.block_outlined),
    ('Settings', Icons.tune_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.outreachView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include the outreach planner. Ask a '
            'workspace admin if you need access.',
      );
    }
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 0.0;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PageHeader(
                  title: 'Outreach planner',
                  subtitle:
                      'Plan who to contact, on which channel, inside '
                      'each lead\u2019s local business hours. Planning '
                      'never sends anything.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  // Four segmented labels wrap mid-word on phones
                  // (golden defect hunt); narrow widths get
                  // single-line choice chips instead.
                  child: width < 640
                      ? Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < _tabs.length; i++)
                              ChoiceChip(
                                avatar: Icon(_tabs[i].$2, size: 18),
                                label: Text(_tabs[i].$1),
                                selected: _tab == i,
                                onSelected: (_) => setState(() => _tab = i),
                              ),
                          ],
                        )
                      : SegmentedButton<int>(
                          showSelectedIcon: false,
                          segments: [
                            for (var i = 0; i < _tabs.length; i++)
                              ButtonSegment(
                                value: i,
                                icon: Icon(_tabs[i].$2),
                                label: Text(_tabs[i].$1),
                              ),
                          ],
                          selected: {_tab},
                          onSelectionChanged: (s) =>
                              setState(() => _tab = s.first),
                        ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
          sliver: switch (_tab) {
            0 => const _QueueTab(),
            1 => const _FirstBatchTab(),
            2 => const _SuppressionsTab(),
            _ => const _SettingsTab(),
          },
        ),
      ],
    );
  }
}

bool _canManage(WidgetRef ref) =>
    ref.watch(capabilitiesProvider).has(Perm.outreachManage);

class _QueueTab extends ConsumerWidget {
  const _QueueTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(queueStatusProvider);
    final queue = ref.watch(outreachQueueProvider);
    final manage = _canManage(ref);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: status == null,
                  onSelected: (_) =>
                      ref.read(queueStatusProvider.notifier).set(null),
                ),
                for (final s in OutreachStatuses.all)
                  ChoiceChip(
                    label: Text(Fmt.humanize(s)),
                    selected: status == s,
                    onSelected: (_) =>
                        ref.read(queueStatusProvider.notifier).set(s),
                  ),
              ],
            ),
          ),
        ),
        queue.when(
          loading: () => const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: LoadingState(label: 'Loading planned outreach…'),
            ),
          ),
          error: (error, _) => SliverToBoxAdapter(
            child: ErrorState(
              failure: outreachFailure(error),
              onRetry: () => ref.invalidate(outreachQueueProvider),
            ),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.event_note_outlined,
                  title: 'Nothing planned',
                  message:
                      'No outreach is planned for this filter. Pick '
                      'candidates from the First batch tab to build '
                      'the plan — planning never sends.',
                ),
              );
            }
            return SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    child: Text(
                      '${page.total} planned item(s) · daily cap '
                      '${page.dailyCap}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList.builder(
                    itemCount: page.items.length,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _QueueCard(
                        item: page.items[index],
                        manage: manage,
                      ),
                    ),
                  ),
                ),
                if (page.items.length < page.total)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: OutlinedButton(
                        onPressed: () =>
                            ref.read(queueLimitProvider.notifier).loadMore(),
                        child: const Text('Load more'),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _QueueCard extends ConsumerWidget {
  const _QueueCard({required this.item, required this.manage});
  final OutreachQueueItem item;
  final bool manage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final meta = [
      Fmt.humanize(item.channel),
      if (item.countryCode != null) item.countryCode!,
      if (item.plannedDate != null) 'Planned ${item.plannedDate}',
      if (item.timezone != null) item.timezone!,
      if (item.windowStart != null && item.windowEnd != null)
        '${_hhmm(item.windowStart!)}–${_hhmm(item.windowEnd!)} local',
      'Priority ${item.priority}',
    ].join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.businessName.isEmpty
                        ? 'Unnamed lead'
                        : item.businessName,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                StatusChip(status: item.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              meta,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (item.reason != null) ...[
              const SizedBox(height: 6),
              Text(item.reason!, style: theme.textTheme.bodyMedium),
            ],
            if (item.messageDraftId != null) ...[
              const SizedBox(height: 6),
              const Row(
                children: [
                  Icon(Icons.drafts_outlined, size: 16),
                  SizedBox(width: 6),
                  Text('Approved draft attached'),
                ],
              ),
            ],
            if (manage && item.isPlanned) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _setStatus(context, ref, 'done'),
                    icon: const Icon(Icons.check),
                    label: const Text('Mark done'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _setStatus(context, ref, 'skipped'),
                    icon: const Icon(Icons.skip_next_outlined),
                    label: const Text('Skip'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _setStatus(context, ref, 'cancelled'),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel plan'),
                  ),
                  TextButton.icon(
                    onPressed: () => _suppress(context, ref),
                    icon: const Icon(Icons.block_outlined),
                    label: const Text('Suppress lead'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    String status,
  ) async {
    final result = await ref
        .read(outreachRepositoryProvider)
        .setItemStatus(item.id, status);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(outreachQueueProvider);
      showSnack(context, 'Plan marked ${Fmt.humanize(status).toLowerCase()}.');
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _suppress(BuildContext context, WidgetRef ref) async {
    final done = await showSuppressionForm(
      context,
      leadId: item.leadId,
      businessName: item.businessName,
      onSubmit: (draft) async {
        final result = await ref
            .read(outreachRepositoryProvider)
            .createSuppression(draft);
        return result.failureOrNull;
      },
    );
    if (done && context.mounted) {
      ref.invalidate(suppressionsProvider);
      ref.invalidate(outreachQueueProvider);
      showSnack(context, 'Lead suppressed.');
    }
  }
}

class _FirstBatchTab extends ConsumerWidget {
  const _FirstBatchTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(firstBatchProvider);
    final manage = _canManage(ref);
    return batch.when(
      loading: () => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: LoadingState(label: 'Scoring first-batch candidates…'),
        ),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: ErrorState(
          failure: outreachFailure(error),
          onRetry: () => ref.invalidate(firstBatchProvider),
        ),
      ),
      data: (data) {
        if (data.items.isEmpty) {
          return const SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.auto_awesome_outlined,
              title: 'No candidates yet',
              message:
                  'The server found no eligible leads for a first '
                  'batch right now. Candidates appear here as leads '
                  'are analyzed and become contactable.',
            ),
          );
        }
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text(
                  '${data.items.length} candidate(s) · daily cap '
                  '${data.dailyCap} · this is a plan, nothing was '
                  'sent or queued',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.builder(
                itemCount: data.items.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _CandidateCard(
                    candidate: data.items[index],
                    manage: manage,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CandidateCard extends ConsumerWidget {
  const _CandidateCard({required this.candidate, required this.manage});
  final FirstBatchCandidate candidate;
  final bool manage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final meta = [
      if (candidate.priorityRank != null) '#${candidate.priorityRank}',
      Fmt.humanize(candidate.segment),
      if (candidate.city != null) candidate.city!,
      if (candidate.countryCode != null) candidate.countryCode!,
      if (candidate.industryGroup != null)
        Fmt.humanize(candidate.industryGroup),
      candidate.timezoneKnown
          ? candidate.timezone
          : '${candidate.timezone} (assumed)',
      if (candidate.contactability != null)
        'Contactability ${candidate.contactability}',
      if (candidate.successProbability != null)
        'Success ${candidate.successProbability}%',
    ].join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    candidate.businessName.isEmpty
                        ? 'Unnamed lead'
                        : candidate.businessName,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                StatusChip(status: candidate.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              meta,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (candidate.reasons.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final reason in candidate.reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_outline, size: 16),
                      const SizedBox(width: 6),
                      Expanded(child: Text(reason)),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  candidate.hasApprovedDraft
                      ? Icons.drafts_outlined
                      : Icons.drafts,
                  size: 16,
                ),
                const SizedBox(width: 6),
                // Flexible so the label wraps instead of
                // overflowing the card at large text sizes.
                Expanded(
                  child: Text(
                    candidate.hasApprovedDraft
                        ? 'Approved draft ready'
                        : 'No approved draft yet',
                  ),
                ),
              ],
            ),
            if (manage) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton.icon(
                    onPressed: () => _enqueue(context, ref),
                    icon: const Icon(Icons.event_note_outlined),
                    label: const Text('Plan outreach'),
                  ),
                  TextButton.icon(
                    onPressed: () => _suppress(context, ref),
                    icon: const Icon(Icons.block_outlined),
                    label: const Text('Suppress lead'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _enqueue(BuildContext context, WidgetRef ref) async {
    final done = await showEnqueueForm(
      context,
      leadId: candidate.leadId,
      businessName: candidate.businessName,
      onSubmit: (draft) async {
        final result = await ref
            .read(outreachRepositoryProvider)
            .enqueue(draft);
        return result.failureOrNull;
      },
    );
    if (done && context.mounted) {
      ref.invalidate(outreachQueueProvider);
      showSnack(context, 'Added to the outreach plan. Nothing was sent.');
    }
  }

  Future<void> _suppress(BuildContext context, WidgetRef ref) async {
    final done = await showSuppressionForm(
      context,
      leadId: candidate.leadId,
      businessName: candidate.businessName,
      onSubmit: (draft) async {
        final result = await ref
            .read(outreachRepositoryProvider)
            .createSuppression(draft);
        return result.failureOrNull;
      },
    );
    if (done && context.mounted) {
      ref.invalidate(suppressionsProvider);
      ref.invalidate(firstBatchProvider);
      showSnack(context, 'Lead suppressed.');
    }
  }
}

class _SuppressionsTab extends ConsumerWidget {
  const _SuppressionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suppressions = ref.watch(suppressionsProvider);
    final manage = _canManage(ref);
    return suppressions.when(
      loading: () => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: LoadingState(label: 'Loading suppressions…'),
        ),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: ErrorState(
          failure: outreachFailure(error),
          onRetry: () => ref.invalidate(suppressionsProvider),
        ),
      ),
      data: (page) {
        if (page.items.isEmpty) {
          return const SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.block_outlined,
              title: 'No suppressions',
              message:
                  'No leads are suppressed. Suppressed leads are '
                  'excluded from outreach planning on the chosen '
                  'channel, or on every channel.',
            ),
          );
        }
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text(
                  '${page.total} suppression(s)',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.builder(
                itemCount: page.items.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _SuppressionCard(
                    suppression: page.items[index],
                    manage: manage,
                  ),
                ),
              ),
            ),
            if (page.items.length < page.total)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: OutlinedButton(
                    onPressed: () =>
                        ref.read(suppressionsLimitProvider.notifier).loadMore(),
                    child: const Text('Load more'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SuppressionCard extends ConsumerWidget {
  const _SuppressionCard({required this.suppression, required this.manage});
  final Suppression suppression;
  final bool manage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    suppression.channel == null
                        ? 'All channels'
                        : Fmt.humanize(suppression.channel),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                StatusChip(status: suppression.source),
              ],
            ),
            const SizedBox(height: 6),
            Text(suppression.reason, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 6),
            Text(
              'Lead ${suppression.leadId}'
              '${suppression.createdAt == null ? '' : ' · ${Fmt.dateTime(suppression.createdAt)}'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (manage) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _remove(context, ref),
                icon: const Icon(Icons.undo_outlined),
                label: const Text('Remove suppression'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final confirmed = await showOutreachConfirm(
      context,
      title: 'Remove suppression?',
      message:
          'The lead becomes eligible for outreach planning again on '
          'this channel. Removing a suppression does not clear the '
          'lead\u2019s do-not-contact flag.',
      confirmLabel: 'Remove',
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(outreachRepositoryProvider)
        .deleteSuppression(suppression.id);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(suppressionsProvider);
      showSnack(context, 'Suppression removed.');
    }, (failure) => showSnack(context, failure.message));
  }
}

class _SettingsTab extends ConsumerWidget {
  const _SettingsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(outreachSettingsProvider);
    final manage = _canManage(ref);
    return settings.when(
      loading: () => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: LoadingState(label: 'Loading outreach settings…'),
        ),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: ErrorState(
          failure: outreachFailure(error),
          onRetry: () => ref.invalidate(outreachSettingsProvider),
        ),
      ),
      data: (data) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        sliver: SliverToBoxAdapter(
          child: SectionCard(
            title: 'Planning rules',
            subtitle: data.persisted
                ? 'Saved by an admin'
                      '${data.updatedAt == null ? '' : ' · ${Fmt.dateTime(data.updatedAt)}'}'
                : 'Built-in defaults — never saved yet',
            trailing: manage
                ? FilledButton.icon(
                    onPressed: () => _edit(context, ref, data),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  )
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row(context, 'Daily cap', '${data.dailyCap} per day'),
                _row(
                  context,
                  'Business-hours window',
                  '${_hhmm(data.windowStart)}–${_hhmm(data.windowEnd)} '
                      'lead-local time',
                ),
                const SizedBox(height: 12),
                const NoticeBanner(
                  message:
                      'The planner schedules at most the daily cap, '
                      'inside each lead\u2019s local window. Planning '
                      'never sends — sending stays a separate, '
                      'human-approved step outside this planner.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 200,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.titleSmall)),
        ],
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    OutreachSettings current,
  ) async {
    final done = await showOutreachSettingsForm(
      context,
      current: current,
      onSubmit: (cap, start, end) async {
        final result = await ref
            .read(outreachRepositoryProvider)
            .updateSettings(dailyCap: cap, windowStart: start, windowEnd: end);
        return result.failureOrNull;
      },
    );
    if (done && context.mounted) {
      ref.invalidate(outreachSettingsProvider);
      ref.invalidate(outreachQueueProvider);
      showSnack(context, 'Outreach settings saved.');
    }
  }
}

String _hhmm(String value) => value.length >= 5 ? value.substring(0, 5) : value;
