import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/presentation/controllers/ai_controller.dart';
import 'package:leadtend_app/features/crm_ai/presentation/pages/ai_budget_tab.dart';
import 'package:leadtend_app/features/crm_ai/presentation/widgets/ai_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff AI center: AI Engine status/runs/suggestions,
/// lead-analysis coverage/batches, provider status and usage —
/// all 14 backend AI operations. Every tab and section renders
/// and fetches only with its own exact backend rbac_guard view
/// key; writes only with `ai_engine.run`, `ai_engine.decide` or
/// `ai.analysis.run` (scope `all` for batches, as the server
/// requires). The engine only produces suggestions: approval
/// applies internal status/task effects and never sends anything.
class AiPage extends ConsumerStatefulWidget {
  const AiPage({super.key});

  @override
  ConsumerState<AiPage> createState() => _AiPageState();
}

class _AiPageState extends ConsumerState<AiPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasAiAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include AI tools. Ask a workspace '
            'admin if you need access.',
      );
    }
    final tabs = <(String, IconData, Widget)>[
      ('Overview', Icons.auto_awesome_outlined, const _OverviewTab()),
      if (caps.has(Perm.aiEngineView))
        ('Suggestions', Icons.rate_review_outlined, const _SuggestionsTab()),
      if (caps.has(Perm.aiEngineView))
        ('Runs', Icons.play_circle_outline, const _RunsTab()),
      if (caps.has(Perm.analysisCoverageView) ||
          caps.has(Perm.aiAnalysisRun) ||
          caps.has(Perm.analysisCoverageManage))
        ('Analysis', Icons.analytics_outlined, const _AnalysisTab()),
      if (caps.has(Perm.aiUsageView))
        ('Usage', Icons.receipt_long_outlined, const _UsageTab()),
      if (caps.has(Perm.aiUsageView) || caps.has(Perm.aiBudgetsManage))
        ('Budget', Icons.account_balance_wallet_outlined, const AiBudgetTab()),
    ];
    final tab = _tab.clamp(0, tabs.length - 1);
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
                  title: 'AI',
                  subtitle:
                      'AI Engine suggestions for human decision, '
                      'lead analysis, provider status and usage. '
                      'Nothing here ever sends anything to a lead.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  // Segmented labels wrap mid-word on phones
                  // (golden defect hunt); narrow widths get
                  // single-line choice chips instead.
                  child: width < 640
                      ? Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < tabs.length; i++)
                              ChoiceChip(
                                avatar: Icon(tabs[i].$2, size: 18),
                                label: Text(tabs[i].$1),
                                selected: tab == i,
                                onSelected: (_) => setState(() => _tab = i),
                              ),
                          ],
                        )
                      : SegmentedButton<int>(
                          showSelectedIcon: false,
                          segments: [
                            for (var i = 0; i < tabs.length; i++)
                              ButtonSegment(
                                value: i,
                                icon: Icon(tabs[i].$2),
                                label: Text(tabs[i].$1),
                              ),
                          ],
                          selected: {tab},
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
          sliver: tabs[tab].$3,
        ),
      ],
    );
  }
}

Widget _row(BuildContext context, String label, String value) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(value, style: theme.textTheme.titleSmall),
        ),
      ],
    ),
  );
}

/// Provider-reported cost: null is "not reported", never $0.
String _cost(int? micros) {
  if (micros == null) return 'Not reported';
  final dollars = micros / 1000000;
  return '\$${dollars.toStringAsFixed(dollars < 1 ? 4 : 2)}';
}

String _tokens(int? tokens) =>
    tokens == null ? 'Not reported' : Fmt.compact(tokens);

Widget _sectionError(Object error, VoidCallback onRetry) => Padding(
  padding: const EdgeInsets.only(bottom: 16),
  child: ErrorState(failure: aiFailure(error), onRetry: onRetry),
);

Widget _sectionLoading(String label) => Padding(
  padding: const EdgeInsets.only(bottom: 16),
  child: LoadingState(label: label),
);

// ---------------------------------------------------------------------
// Overview: each section fetches only with its own view key.
// ---------------------------------------------------------------------

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (caps.has(Perm.aiEngineView)) ...[
              const _EngineStatusSection(),
              const _EngineOverviewSection(),
            ],
            if (caps.has(Perm.aiAnalysisView)) const _ProviderSection(),
            if (caps.has(Perm.aiUsageView)) const _CenterSection(),
          ],
        ),
      ),
    );
  }
}

class _EngineStatusSection extends ConsumerWidget {
  const _EngineStatusSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(engineStatusProvider);
    return status.when(
      loading: () => _sectionLoading('Loading AI Engine status…'),
      error: (error, _) =>
          _sectionError(error, () => ref.invalidate(engineStatusProvider)),
      data: (data) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (ref.watch(capabilitiesProvider).has(Perm.aiEngineRun))
                  FilledButton.icon(
                    onPressed: () => _trigger(context, ref),
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: const Text('Run now'),
                  ),
                OutlinedButton.icon(
                  onPressed: () {
                    ref.invalidate(engineStatusProvider);
                    ref.invalidate(engineOverviewProvider);
                  },
                  icon: const Icon(Icons.refresh_outlined),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (!data.enabled || !data.providerConfigured) ...[
              NoticeBanner(
                message: !data.enabled
                    ? 'The AI Engine scheduler is disabled on the '
                          'server. Counts below are the server’s '
                          'real recorded state.'
                    : data.providerReason ??
                          'The AI provider is not configured.',
              ),
              const SizedBox(height: 16),
            ],
            KpiGrid(
              cards: [
                KpiCard(
                  label: 'Pending suggestions',
                  value: '${data.suggestionsPending}',
                  hint: 'awaiting decision',
                  icon: Icons.rate_review_outlined,
                ),
                KpiCard(
                  label: 'Leads assessed',
                  value: '${data.leadsAssessed}',
                  hint: 'of ${data.leadsTotal} leads',
                  icon: Icons.fact_check_outlined,
                ),
                KpiCard(
                  label: 'Pending assessment',
                  value: '${data.leadsPendingAssessment}',
                  hint: 'leads',
                  icon: Icons.hourglass_empty_outlined,
                ),
                KpiCard(
                  label: 'Engine runs',
                  value: '${data.runsTotal}',
                  hint:
                      '${data.runsSucceeded} succeeded · '
                      '${data.runsPartial} partial · '
                      '${data.runsFailed} failed · '
                      '${data.runsSkipped} skipped',
                  icon: Icons.play_circle_outline,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'AI Engine status',
              subtitle:
                  'Scheduler ${data.enabled ? 'enabled' : 'disabled'} · '
                  'every ${data.intervalMinutes} min · batch '
                  '${data.batchSize} · stale after ${data.staleHours}h',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row(context, 'Provider', Fmt.humanize(data.provider)),
                  _row(context, 'Model', data.model ?? 'Not configured'),
                  _row(context, 'Prompt version', data.promptVersion),
                  _row(
                    context,
                    'Next scheduled run',
                    Fmt.dateTime(data.nextRunAt),
                  ),
                  _row(
                    context,
                    'Suggestions decided',
                    '${data.suggestionsApproved} approved · '
                        '${data.suggestionsRejected} rejected',
                  ),
                  _row(
                    context,
                    'Tokens today (counted)',
                    '${Fmt.compact(data.tokensTodayCounted)} of '
                        '${Fmt.compact(data.dailyTokenCap)} cap',
                  ),
                  _row(
                    context,
                    'Tokens today (reported)',
                    _tokens(data.tokensTodayReported),
                  ),
                  _row(context, 'Cost today', _cost(data.costTodayUsdMicros)),
                  _row(
                    context,
                    'Tokens all time (reported)',
                    _tokens(data.tokensAllTimeReported),
                  ),
                  _row(
                    context,
                    'Cost all time',
                    _cost(data.costAllTimeUsdMicros),
                  ),
                  if (data.runningRun != null)
                    _row(
                      context,
                      'Running now',
                      '${Fmt.humanize(data.runningRun!.trigger)} cycle '
                          'started ${Fmt.dateTime(data.runningRun!.startedAt)}',
                    ),
                  if (data.lastRun != null)
                    _row(
                      context,
                      'Last run',
                      '${Fmt.humanize(data.lastRun!.status)} · '
                          '${data.lastRun!.leadsSucceeded}/'
                          '${data.lastRun!.leadsSelected} leads · '
                          '${Fmt.dateTime(data.lastRun!.startedAt)}',
                    ),
                ],
              ),
            ),
            if (ref.watch(lastTriggerProvider) != null) ...[
              const SizedBox(height: 16),
              NoticeBanner(message: ref.watch(lastTriggerProvider)!.message),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _trigger(BuildContext context, WidgetRef ref) async {
    AiTrigger? accepted;
    final done = await showTriggerRunForm(
      context,
      onSubmit: () async {
        final result = await ref.read(aiRepositoryProvider).triggerRun();
        return result.fold((trigger) {
          accepted = trigger;
          return null;
        }, (failure) => failure);
      },
    );
    if (!done || accepted == null || !context.mounted) return;
    ref.read(lastTriggerProvider.notifier).set(accepted!);
    ref.invalidate(engineStatusProvider);
    ref.invalidate(engineOverviewProvider);
    showSnack(context, accepted!.message);
  }
}

class _EngineOverviewSection extends ConsumerWidget {
  const _EngineOverviewSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(engineOverviewProvider);
    return overview.when(
      loading: () => _sectionLoading('Loading recent engine activity…'),
      error: (error, _) =>
          _sectionError(error, () => ref.invalidate(engineOverviewProvider)),
      data: (data) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: SectionCard(
          title: 'Recent engine activity',
          subtitle:
              '${data.runs.length} recent run(s) · '
              '${data.suggestions.length} pending suggestion(s) '
              'in this payload',
          child: data.runs.isEmpty && data.suggestions.isEmpty
              ? const Text(
                  'No engine runs or pending suggestions yet. '
                  'Scheduled cycles will appear here once the '
                  'engine runs.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final run in data.runs.take(5))
                      _row(
                        context,
                        '${Fmt.humanize(run.trigger)} · '
                            '${Fmt.dateTime(run.startedAt)}',
                        '${Fmt.humanize(run.status)} · '
                            '${run.leadsSucceeded}/${run.leadsSelected} '
                            'leads',
                      ),
                    for (final suggestion in data.suggestions.take(5))
                      _row(
                        context,
                        suggestion.businessName ?? 'Lead suggestion',
                        'Score ${suggestion.score} · confidence '
                        '${suggestion.confidence} · '
                        '${Fmt.humanize(suggestion.currentStatus)} '
                        '→ ${Fmt.humanize(suggestion.suggestedStatus)}',
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ProviderSection extends ConsumerWidget {
  const _ProviderSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(providerStatusProvider);
    return status.when(
      loading: () => _sectionLoading('Loading provider status…'),
      error: (error, _) =>
          _sectionError(error, () => ref.invalidate(providerStatusProvider)),
      data: (data) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: SectionCard(
          title: 'Analysis provider',
          subtitle: data.configured
              ? 'Configured'
              : 'Not configured — analysis cannot run',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _row(context, 'Provider', Fmt.humanize(data.provider)),
              _row(context, 'Model', data.model ?? 'Not configured'),
              if (data.baseUrl != null)
                _row(context, 'Base URL', data.baseUrl!),
              if (data.reason != null) _row(context, 'Reason', data.reason!),
              _row(context, 'Prompt version', data.promptVersion),
              _row(
                context,
                'Provider calls',
                '${data.usage.calls} (${data.usage.succeeded} '
                    'succeeded · ${data.usage.failed} failed)',
              ),
              _row(
                context,
                'Tokens (reported)',
                _tokens(data.usage.totalTokens),
              ),
              _row(
                context,
                'Cost (reported)',
                '${_cost(data.usage.costUsdMicros)}'
                    '${data.usage.costUsdMicros == null ? '' : ' across ${data.usage.costReportedCalls} call(s)'}',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterSection extends ConsumerWidget {
  const _CenterSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(centerOverviewProvider);
    return overview.when(
      loading: () => _sectionLoading('Loading AI center…'),
      error: (error, _) =>
          _sectionError(error, () => ref.invalidate(centerOverviewProvider)),
      data: (data) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: SectionCard(
          title: 'AI center',
          subtitle:
              '${data.awaitingApprovalCount} draft(s) awaiting '
              'approval · analysis jobs ${data.jobsQueued} queued · '
              '${data.jobsRunning} running · ${data.jobsSucceeded} '
              'succeeded · ${data.jobsFailed} failed',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (data.recentDrafts.isEmpty)
                const Text('No drafts are awaiting approval.'),
              for (final draft in data.recentDrafts.take(10))
                _row(
                  context,
                  draft.businessName ?? 'Lead draft',
                  '${Fmt.humanize(draft.channel)} · '
                  '${Fmt.humanize(draft.generationSource)} · '
                  '${Fmt.dateTime(draft.createdAt)}',
                ),
              _row(
                context,
                'Prompt versions in use',
                data.promptVersionsInUse.isEmpty
                    ? 'None recorded yet'
                    : data.promptVersionsInUse.join(', '),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Suggestions queue (ai_engine.view; decide with ai_engine.decide).
// ---------------------------------------------------------------------

class _SuggestionsTab extends ConsumerWidget {
  const _SuggestionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(suggestionStatusProvider);
    final suggestions = ref.watch(suggestionsProvider);
    final canDecide = ref.watch(capabilitiesProvider).has(Perm.aiEngineDecide);
    final decision = ref.watch(lastDecisionProvider);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: filter == null,
                  onSelected: (_) =>
                      ref.read(suggestionStatusProvider.notifier).set(null),
                ),
                for (final status in SuggestionStatuses.all)
                  ChoiceChip(
                    label: Text(Fmt.humanize(status)),
                    selected: filter == status,
                    onSelected: (_) =>
                        ref.read(suggestionStatusProvider.notifier).set(status),
                  ),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(suggestionsProvider),
                  icon: const Icon(Icons.refresh_outlined),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (decision != null) ...[
              NoticeBanner(
                message:
                    'Last decision: suggestion '
                    '${decision.suggestion.status}; lead status is '
                    'now ${decision.leadStatus}'
                    '${decision.suggestion.appliedStatus ? ' (moved by approval)' : ''}'
                    '${decision.suggestion.createdTaskId == null ? '' : '; internal follow-up task created'}. '
                    'Nothing was sent.',
              ),
              const SizedBox(height: 16),
            ],
            suggestions.when(
              loading: () => const LoadingState(label: 'Loading suggestions…'),
              error: (error, _) => ErrorState(
                failure: aiFailure(error),
                onRetry: () => ref.invalidate(suggestionsProvider),
              ),
              data: (page) {
                if (page.items.isEmpty) {
                  return EmptyState(
                    icon: Icons.rate_review_outlined,
                    title: 'No suggestions',
                    message: filter == 'pending'
                        ? 'The pending queue is empty. New engine '
                              'cycles will add suggestions here for '
                              'human decision.'
                        : 'No suggestions with this status yet.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Showing ${page.items.length} of ${page.total}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    for (final suggestion in page.items) ...[
                      _SuggestionCard(
                        suggestion: suggestion,
                        canDecide: canDecide,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (page.hasMore)
                      OutlinedButton.icon(
                        onPressed: () => ref
                            .read(suggestionsLimitProvider.notifier)
                            .loadMore(),
                        icon: const Icon(Icons.expand_more_outlined),
                        label: const Text('Load more'),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SuggestionCard extends ConsumerWidget {
  const _SuggestionCard({required this.suggestion, required this.canDecide});
  final AiSuggestion suggestion;
  final bool canDecide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return SectionCard(
      title: suggestion.businessName ?? 'Lead suggestion',
      subtitle:
          'Score ${suggestion.score} · confidence '
          '${suggestion.confidence} · selected as '
          '${Fmt.humanize(suggestion.selectionReason).toLowerCase()} · '
          '${Fmt.dateTime(suggestion.createdAt)}',
      trailing: StatusChip(status: suggestion.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(
            context,
            'Status change',
            '${Fmt.humanize(suggestion.currentStatus)} → '
                '${Fmt.humanize(suggestion.suggestedStatus)}',
          ),
          Text(suggestion.summary, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 10),
          _row(
            context,
            'Next action',
            '${suggestion.nextAction} (due in '
                '${suggestion.nextActionDueInDays} day(s))',
          ),
          _row(context, 'Negotiation approach', suggestion.negotiationApproach),
          if (suggestion.servicePotential.isNotEmpty) ...[
            Text('Service potential', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final service in suggestion.servicePotential)
              _row(
                context,
                Fmt.humanize(service.slug),
                'Fit ${service.potential} · confidence '
                '${service.confidence} — ${service.rationale}',
              ),
          ],
          if (suggestion.risks.isNotEmpty) ...[
            Text('Risks', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final risk in suggestion.risks)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $risk', style: theme.textTheme.bodyMedium),
              ),
          ],
          if (suggestion.evidence.isNotEmpty) ...[
            Text('Evidence', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final item in suggestion.evidence)
              _row(context, Fmt.humanize(item.field), item.detail),
          ],
          _row(
            context,
            'Model',
            '${suggestion.model ?? 'Not reported'} · '
                '${suggestion.promptVersion}',
          ),
          _row(
            context,
            'Usage',
            '${_tokens(suggestion.totalTokens)} tokens · '
                '${_cost(suggestion.costUsdMicros)}'
                '${suggestion.latencyMs == null ? '' : ' · ${suggestion.latencyMs} ms'}',
          ),
          if (!suggestion.isPending) ...[
            _row(
              context,
              'Decided',
              '${Fmt.dateTime(suggestion.decidedAt)}'
                  '${suggestion.decisionNote == null ? '' : ' — ${suggestion.decisionNote}'}',
            ),
            if (suggestion.appliedStatus)
              _row(context, 'Applied', 'Lead status was moved by approval'),
            if (suggestion.createdTaskId != null)
              _row(context, 'Task', 'Internal follow-up task created'),
          ],
          if (canDecide && suggestion.isPending) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: () => _decide(context, ref, approve: true),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Approve'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _decide(context, ref, approve: false),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Reject'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref, {
    required bool approve,
  }) async {
    AiDecision? decision;
    Future<Failure?> submit(String? note) async {
      final repo = ref.read(aiRepositoryProvider);
      final result = approve
          ? await repo.approveSuggestion(suggestion.id, note: note)
          : await repo.rejectSuggestion(suggestion.id, note: note);
      return result.fold((value) {
        decision = value;
        return null;
      }, (failure) => failure);
    }

    final done = approve
        ? await showApproveSuggestionForm(
            context,
            suggestion: suggestion,
            onSubmit: submit,
          )
        : await showRejectSuggestionForm(
            context,
            suggestion: suggestion,
            onSubmit: submit,
          );
    if (!done || decision == null || !context.mounted) return;
    ref.read(lastDecisionProvider.notifier).set(decision!);
    ref.invalidate(suggestionsProvider);
    ref.invalidate(engineStatusProvider);
    ref.invalidate(engineOverviewProvider);
    showSnack(
      context,
      approve
          ? 'Suggestion approved. Lead status: '
                '${decision!.leadStatus}. Nothing was sent.'
          : 'Suggestion rejected. The lead was left untouched.',
    );
  }
}

// ---------------------------------------------------------------------
// Engine runs (ai_engine.view; trigger with ai_engine.run).
// ---------------------------------------------------------------------

class _RunsTab extends ConsumerWidget {
  const _RunsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(engineRunsProvider);
    final canRun = ref.watch(capabilitiesProvider).has(Perm.aiEngineRun);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (canRun)
                  FilledButton.icon(
                    onPressed: () => _trigger(context, ref),
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: const Text('Run now'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(engineRunsProvider),
                  icon: const Icon(Icons.refresh_outlined),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (ref.watch(lastTriggerProvider) != null) ...[
              NoticeBanner(message: ref.watch(lastTriggerProvider)!.message),
              const SizedBox(height: 16),
            ],
            runs.when(
              loading: () => const LoadingState(label: 'Loading runs…'),
              error: (error, _) => ErrorState(
                failure: aiFailure(error),
                onRetry: () => ref.invalidate(engineRunsProvider),
              ),
              data: (page) {
                if (page.items.isEmpty) {
                  return const EmptyState(
                    icon: Icons.play_circle_outline,
                    title: 'No engine runs yet',
                    message:
                        'Scheduled and manual cycles will appear '
                        'here with their real server-reported '
                        'status.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Showing ${page.items.length} of ${page.total}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    for (final run in page.items) ...[
                      SectionCard(
                        title:
                            '${Fmt.humanize(run.trigger)} cycle · '
                            '${Fmt.dateTime(run.startedAt)}',
                        subtitle:
                            'Batch ${run.batchSize} · prompt '
                            '${run.promptVersion}'
                            '${run.model == null ? '' : ' · ${run.model}'}',
                        trailing: StatusChip(status: run.status),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _row(
                              context,
                              'Leads',
                              '${run.leadsSucceeded} succeeded · '
                                  '${run.leadsFailed} failed · '
                                  '${run.leadsSelected} selected',
                            ),
                            if (run.reason != null)
                              _row(context, 'Reason', run.reason!),
                            _row(
                              context,
                              'Usage',
                              '${_tokens(run.totalTokens)} tokens · '
                                  '${_cost(run.costUsdMicros)}',
                            ),
                            _row(
                              context,
                              'Finished',
                              Fmt.dateTime(run.finishedAt),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (page.hasMore)
                      OutlinedButton.icon(
                        onPressed: () =>
                            ref.read(runsLimitProvider.notifier).loadMore(),
                        icon: const Icon(Icons.expand_more_outlined),
                        label: const Text('Load more'),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _trigger(BuildContext context, WidgetRef ref) async {
    AiTrigger? accepted;
    final done = await showTriggerRunForm(
      context,
      onSubmit: () async {
        final result = await ref.read(aiRepositoryProvider).triggerRun();
        return result.fold((trigger) {
          accepted = trigger;
          return null;
        }, (failure) => failure);
      },
    );
    if (!done || accepted == null || !context.mounted) return;
    ref.read(lastTriggerProvider.notifier).set(accepted!);
    ref.invalidate(engineRunsProvider);
    ref.invalidate(engineStatusProvider);
    ref.invalidate(engineOverviewProvider);
    showSnack(context, accepted!.message);
  }
}

// ---------------------------------------------------------------------
// Analysis coverage + batches (analysis_coverage.view; start with
// ai.analysis.run at scope all, exactly as the server requires).
// ---------------------------------------------------------------------

class _AnalysisTab extends ConsumerWidget {
  const _AnalysisTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    final canView = caps.has(Perm.analysisCoverageView);
    final canEnqueue = caps.has(Perm.analysisCoverageManage);
    final canStart =
        caps.has(Perm.aiAnalysisRun) &&
        caps.scopeOf(Perm.aiAnalysisRun) == 'all';
    final assignedOnly =
        caps.has(Perm.aiAnalysisRun) &&
        caps.scopeOf(Perm.aiAnalysisRun) != 'all';
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (canStart)
                  FilledButton.icon(
                    onPressed: () => _startBatch(context, ref),
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: const Text('Start batch'),
                  ),
                if (canView)
                  OutlinedButton.icon(
                    onPressed: () {
                      ref.invalidate(coverageSummaryProvider);
                      ref.invalidate(analysisCoverageProvider);
                      ref.invalidate(analysisBatchesProvider);
                    },
                    icon: const Icon(Icons.refresh_outlined),
                    label: const Text('Refresh'),
                  ),
                if (canEnqueue) _EnqueueCoverageButton(canView: canView),
              ],
            ),
            const SizedBox(height: 16),
            if (assignedOnly) ...[
              const NoticeBanner(
                message:
                    'Your analysis permission is assigned-scope, '
                    'which covers single-lead runs only. Starting a '
                    'workspace batch requires the all-scope grant.',
              ),
              const SizedBox(height: 16),
            ],
            if (!canView) ...[
              const NoticeBanner(
                message:
                    'Coverage and batch history need the analysis '
                    'coverage view permission, so nothing is '
                    'fetched here. The actions above still work '
                    'with their own permissions.',
              ),
              const SizedBox(height: 16),
            ],
            if (ref.watch(lastBatchProvider) != null) ...[
              _BatchCard(
                batch: ref.watch(lastBatchProvider)!,
                title: 'Last batch',
                onRefresh: canView
                    ? () => _refreshBatch(
                        context,
                        ref,
                        ref.read(lastBatchProvider)!.id,
                      )
                    : null,
              ),
              const SizedBox(height: 16),
            ],
            if (canView) ...[
              const _CoverageSummarySection(),
              const _CoverageSection(),
              const _BatchesSection(),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _startBatch(BuildContext context, WidgetRef ref) async {
    AnalysisBatch? created;
    final done = await showStartBatchForm(
      context,
      onSubmit: (batchLimit, concurrencyCap, force) async {
        final result = await ref
            .read(aiRepositoryProvider)
            .startAnalysisBatch(
              batchLimit: batchLimit,
              concurrencyCap: concurrencyCap,
              force: force,
            );
        return result.fold((batch) {
          created = batch;
          return null;
        }, (failure) => failure);
      },
    );
    if (!done || created == null || !context.mounted) return;
    ref.read(lastBatchProvider.notifier).set(created!);
    ref.invalidate(coverageSummaryProvider);
    ref.invalidate(analysisCoverageProvider);
    ref.invalidate(analysisBatchesProvider);
    showSnack(
      context,
      'Batch ${Fmt.humanize(created!.status).toLowerCase()}: '
      '${created!.enqueuedCount} job(s) enqueued. Jobs drain '
      'asynchronously — use Refresh for live counts.',
    );
  }

  Future<void> _refreshBatch(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    final result = await ref.read(aiRepositoryProvider).analysisBatch(id);
    if (!context.mounted) return;
    result.fold((batch) {
      ref.read(lastBatchProvider.notifier).set(batch);
      showSnack(
        context,
        'Batch is ${Fmt.humanize(batch.status).toLowerCase()}: '
        '${batch.succeeded} succeeded, ${batch.failed} failed, '
        '${batch.queued + batch.running} in flight.',
      );
    }, (failure) => showSnack(context, failure.message));
  }
}

/// Runs the coverage enqueue sweep now (analysis_coverage.manage;
/// idempotent server-side). Works without the view permission —
/// counts come back in the response and are reported verbatim.
class _EnqueueCoverageButton extends ConsumerStatefulWidget {
  const _EnqueueCoverageButton({required this.canView});
  final bool canView;

  @override
  ConsumerState<_EnqueueCoverageButton> createState() =>
      _EnqueueCoverageButtonState();
}

class _EnqueueCoverageButtonState
    extends ConsumerState<_EnqueueCoverageButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _busy ? null : _run,
      icon: const Icon(Icons.playlist_add_outlined),
      label: Text(_busy ? 'Enqueueing…' : 'Enqueue missing/stale'),
    );
  }

  Future<void> _run() async {
    setState(() => _busy = true);
    final result = await ref.read(aiRepositoryProvider).enqueueCoverage();
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((sweep) {
      if (widget.canView) {
        ref.invalidate(coverageSummaryProvider);
        ref.invalidate(analysisCoverageProvider);
        ref.invalidate(analysisBatchesProvider);
      }
      showSnack(
        context,
        'Enqueue sweep done: ${sweep.inserted} inserted, '
        '${sweep.requeued} requeued.',
      );
    }, (failure) => showSnack(context, failure.message));
  }
}

/// Whole-workspace coverage summary (`GET /analysis-coverage`):
/// coverage %, buckets, recent failures, token-budget state.
/// Rendered only with `analysis_coverage.view`, so the provider
/// is never watched (and nothing fetched) without that key.
class _CoverageSummarySection extends ConsumerWidget {
  const _CoverageSummarySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(coverageSummaryProvider);
    return summary.when(
      loading: () => _sectionLoading('Loading coverage summary…'),
      error: (error, _) =>
          _sectionError(error, () => ref.invalidate(coverageSummaryProvider)),
      data: (data) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!data.enabled || !data.aiConfigured) ...[
              NoticeBanner(
                message:
                    'Coverage analysis is '
                    '${data.enabled ? 'enabled' : 'disabled'} and the AI '
                    'provider is '
                    '${data.aiConfigured ? 'configured' : 'not configured'}'
                    ' (analysis version ${data.analysisVersion}).',
              ),
              const SizedBox(height: 16),
            ],
            KpiGrid(
              cards: [
                KpiCard(
                  label: 'Coverage',
                  value: Fmt.percent(data.coveragePercent),
                  hint: '${data.complete} of ${data.totalLeads} leads',
                  icon: Icons.pie_chart_outline,
                ),
                KpiCard(
                  label: 'Missing',
                  value: '${data.missing}',
                  hint: 'never analyzed',
                  icon: Icons.search_off_outlined,
                ),
                KpiCard(
                  label: 'Retrying',
                  value: '${data.incomplete}',
                  hint: 'incomplete, backoff',
                  icon: Icons.replay_outlined,
                ),
                KpiCard(
                  label: 'Failed',
                  value: '${data.failed}',
                  hint: 'attempts exhausted',
                  icon: Icons.error_outline,
                ),
                KpiCard(
                  label: 'Queued / running',
                  value: '${data.queued} / ${data.running}',
                  hint: 'in flight now',
                  icon: Icons.sync_outlined,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'Coverage engine',
              subtitle: 'Version ${data.analysisVersion}',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row(
                    context,
                    'Throughput (last hour)',
                    '${data.completesLastHour} completed of '
                        '${data.attemptsLastHour} attempts · '
                        '${data.throughputPerMinLastHour.toStringAsFixed(1)}/min',
                  ),
                  _row(
                    context,
                    'Latency (last hour)',
                    data.avgLatencyMsLastHour == null
                        ? 'Not measured yet'
                        : 'avg ${data.avgLatencyMsLastHour!.round()} ms'
                              '${data.p95LatencyMsLastHour == null ? '' : ' · p95 ${data.p95LatencyMsLastHour!.round()} ms'}',
                  ),
                  _row(
                    context,
                    'Tokens today',
                    '${_tokens(data.tokensTodayCoverage)} coverage · '
                        '${_tokens(data.tokensTodayShared)} shared '
                        '(caps ${_tokens(data.dailyTokenCapCoverage)} / '
                        '${_tokens(data.dailyTokenCapShared)})',
                  ),
                  _row(
                    context,
                    'Limits',
                    'Concurrency ${data.concurrency} · '
                        '${data.rateLimitPerMin}/min · max '
                        '${data.maxAttempts} attempts · stale after '
                        '${data.staleDays} days',
                  ),
                  _row(
                    context,
                    'Transport',
                    data.rabbitmqTransport ? 'RabbitMQ' : 'In-process queue',
                  ),
                  _row(
                    context,
                    'Last completed',
                    data.lastCompletedAt == null
                        ? 'Never'
                        : Fmt.dateTime(data.lastCompletedAt),
                  ),
                  if (data.nextRetryAt != null)
                    _row(context, 'Next retry', Fmt.dateTime(data.nextRetryAt)),
                ],
              ),
            ),
            if (data.byCountry.isNotEmpty) ...[
              const SizedBox(height: 16),
              _bucketCard(context, 'Coverage by country', data.byCountry),
            ],
            if (data.bySegment.isNotEmpty) ...[
              const SizedBox(height: 16),
              _bucketCard(context, 'Coverage by segment', data.bySegment),
            ],
            if (data.recentFailures.isNotEmpty) ...[
              const SizedBox(height: 16),
              SectionCard(
                title: 'Recent failures',
                subtitle: 'Most recent first, exactly as reported',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final failure in data.recentFailures)
                      _row(
                        context,
                        failure.businessName ?? failure.leadId,
                        '${Fmt.humanize(failure.status)} · '
                        '${failure.attempts} attempt(s)'
                        '${failure.countryCode == null ? '' : ' · ${failure.countryCode}'}'
                        '${failure.lastError == null ? '' : ' · ${failure.lastError}'}'
                        '${failure.nextRetryAt == null ? '' : ' · retry ${Fmt.dateTime(failure.nextRetryAt)}'}',
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bucketCard(
    BuildContext context,
    String title,
    List<CoverageBucket> buckets,
  ) => SectionCard(
    title: title,
    subtitle: 'Complete of total per slice',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final bucket in buckets)
          _row(
            context,
            bucket.key.isEmpty ? 'Unknown' : bucket.key,
            '${Fmt.percent(bucket.coveragePercent)} · '
            '${bucket.complete}/${bucket.total} complete · '
            '${bucket.missing} missing · ${bucket.failed} failed',
          ),
      ],
    ),
  );
}

class _CoverageSection extends ConsumerWidget {
  const _CoverageSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coverage = ref.watch(analysisCoverageProvider);
    return coverage.when(
      loading: () => _sectionLoading('Loading analysis coverage…'),
      error: (error, _) =>
          _sectionError(error, () => ref.invalidate(analysisCoverageProvider)),
      data: (data) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (data.totalLeads == 0) ...[
              const NoticeBanner(
                message:
                    'No leads in this workspace yet, so there is '
                    'nothing to analyze. Coverage counts below are '
                    'the server’s real zeros.',
              ),
              const SizedBox(height: 16),
            ],
            KpiGrid(
              cards: [
                KpiCard(
                  label: 'Leads',
                  value: '${data.totalLeads}',
                  hint: 'in workspace',
                  icon: Icons.people_outline,
                ),
                KpiCard(
                  label: 'Analyzed',
                  value: '${data.analyzedLeads}',
                  hint: 'leads',
                  icon: Icons.fact_check_outlined,
                ),
                KpiCard(
                  label: 'Remaining',
                  value: '${data.remainingLeads}',
                  hint: 'leads',
                  icon: Icons.hourglass_empty_outlined,
                ),
                KpiCard(
                  label: 'In flight',
                  value: '${data.inFlightLeads}',
                  hint: 'leads',
                  icon: Icons.sync_outlined,
                ),
                KpiCard(
                  label: 'Failed',
                  value: '${data.failedLeads}',
                  hint: 'no success yet',
                  icon: Icons.error_outline,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'Analysis jobs',
              subtitle: 'All batches in this workspace',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row(context, 'Queued', '${data.jobsQueued}'),
                  _row(context, 'Running', '${data.jobsRunning}'),
                  _row(context, 'Succeeded', '${data.jobsSucceeded}'),
                  _row(context, 'Failed', '${data.jobsFailed}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BatchesSection extends ConsumerWidget {
  const _BatchesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batches = ref.watch(analysisBatchesProvider);
    final selected = ref.watch(selectedBatchProvider);
    return batches.when(
      loading: () => _sectionLoading('Loading analysis batches…'),
      error: (error, _) =>
          _sectionError(error, () => ref.invalidate(analysisBatchesProvider)),
      data: (page) {
        if (page.items.isEmpty) {
          return const EmptyState(
            icon: Icons.analytics_outlined,
            title: 'No analysis batches yet',
            message:
                'Started batches will appear here with live '
                'server-reported progress.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Showing ${page.items.length} of ${page.total} batches',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            for (final batch in page.items) ...[
              _BatchCard(
                batch: batch,
                title: 'Batch · ${Fmt.dateTime(batch.createdAt)}',
                onTap: () =>
                    ref.read(selectedBatchProvider.notifier).set(batch.id),
              ),
              const SizedBox(height: 12),
              if (selected == batch.id) ...[
                _BatchDetail(batchId: batch.id),
                const SizedBox(height: 12),
              ],
            ],
            if (page.hasMore)
              OutlinedButton.icon(
                onPressed: () =>
                    ref.read(batchesLimitProvider.notifier).loadMore(),
                icon: const Icon(Icons.expand_more_outlined),
                label: const Text('Load more'),
              ),
          ],
        );
      },
    );
  }
}

class _BatchDetail extends ConsumerWidget {
  const _BatchDetail({required this.batchId});
  final String batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(analysisBatchProvider(batchId));
    return batch.when(
      loading: () => _sectionLoading('Loading batch detail…'),
      error: (error, _) => _sectionError(
        error,
        () => ref.invalidate(analysisBatchProvider(batchId)),
      ),
      data: (data) => _BatchCard(
        batch: data,
        title: 'Batch detail',
        onRefresh: () => ref.invalidate(analysisBatchProvider(batchId)),
      ),
    );
  }
}

class _BatchCard extends StatelessWidget {
  const _BatchCard({
    required this.batch,
    required this.title,
    this.onTap,
    this.onRefresh,
  });
  final AnalysisBatch batch;
  final String title;
  final VoidCallback? onTap;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      subtitle:
          'Limit ${batch.batchLimit} · concurrency '
          '${batch.concurrencyCap} · prompt ${batch.promptVersion}'
          '${batch.force ? ' · forced re-analysis' : ''}',
      trailing: StatusChip(status: batch.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(
            context,
            'Jobs',
            '${batch.queued} queued · ${batch.running} running · '
                '${batch.succeeded} succeeded · ${batch.failed} failed',
          ),
          _row(
            context,
            'Selection',
            '${batch.enqueuedCount} enqueued of ${batch.totalLeads} '
                'leads · ${batch.skippedAlreadyAnalyzed} already '
                'analyzed · ${batch.skippedInFlight} in flight',
          ),
          _row(
            context,
            'Usage',
            '${batch.usageCalls} call(s) · '
                '${_tokens(batch.usageTotalTokens)} tokens · '
                '${_cost(batch.usageCostUsdMicros)}',
          ),
          _row(context, 'Updated', Fmt.dateTime(batch.updatedAt)),
          if (onTap != null || onRefresh != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (onTap != null)
                  OutlinedButton.icon(
                    onPressed: onTap,
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('View detail'),
                  ),
                if (onRefresh != null)
                  OutlinedButton.icon(
                    onPressed: onRefresh,
                    icon: const Icon(Icons.refresh_outlined),
                    label: const Text('Refresh batch'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Usage events (ai.usage.view).
// ---------------------------------------------------------------------

class _UsageTab extends ConsumerWidget {
  const _UsageTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usage = ref.watch(usageProvider);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(usageProvider),
                  icon: const Icon(Icons.refresh_outlined),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            usage.when(
              loading: () => const LoadingState(label: 'Loading AI usage…'),
              error: (error, _) => ErrorState(
                failure: aiFailure(error),
                onRetry: () => ref.invalidate(usageProvider),
              ),
              data: (page) {
                if (page.items.isEmpty) {
                  return const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No AI usage yet',
                    message:
                        'Provider calls will appear here with '
                        'tokens and cost exactly as reported.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Showing ${page.items.length} of ${page.total}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    for (final event in page.items) ...[
                      SectionCard(
                        title:
                            '${Fmt.humanize(event.operation)} · '
                            '${Fmt.dateTime(event.createdAt)}',
                        subtitle:
                            '${Fmt.humanize(event.provider)}'
                            '${event.model == null ? '' : ' · ${event.model}'}'
                            '${event.promptVersion == null ? '' : ' · ${event.promptVersion}'}',
                        trailing: StatusChip(status: event.status),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _row(
                              context,
                              'Tokens',
                              'Prompt ${_tokens(event.promptTokens)} · '
                                  'completion '
                                  '${_tokens(event.completionTokens)} · '
                                  'total ${_tokens(event.totalTokens)}',
                            ),
                            _row(context, 'Cost', _cost(event.costUsdMicros)),
                            if (event.latencyMs != null)
                              _row(context, 'Latency', '${event.latencyMs} ms'),
                            if (event.errorCode != null)
                              _row(context, 'Error', event.errorCode!),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (page.hasMore)
                      OutlinedButton.icon(
                        onPressed: () =>
                            ref.read(usageLimitProvider.notifier).loadMore(),
                        icon: const Icon(Icons.expand_more_outlined),
                        label: const Text('Load more'),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
