import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/controllers/enrichment_controller.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/widgets/enrichment_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff enrichment (wave 26): coverage, decision makers,
/// relationship edges, per-lead audits and runs — all 7 backend
/// enrichment operations. Renders and fetches only with
/// `enrichment.view`; write actions only with `enrichment.run`
/// (exact backend rbac_guard keys). Runs enqueue jobs that drain
/// asynchronously; this page never claims an audit completed.
/// The separate enrichment-jobs queue is not wired here.
class EnrichmentPage extends ConsumerStatefulWidget {
  const EnrichmentPage({super.key});

  @override
  ConsumerState<EnrichmentPage> createState() => _EnrichmentPageState();
}

class _EnrichmentPageState extends ConsumerState<EnrichmentPage> {
  int _tab = 0;

  static const _tabs = <(String, IconData)>[
    ('Coverage', Icons.fact_check_outlined),
    ('Decision makers', Icons.person_search_outlined),
    ('Edges', Icons.hub_outlined),
    ('Lead audit', Icons.manage_search_outlined),
  ];

  void _openAudit(String leadId) {
    ref.read(auditLeadIdProvider.notifier).set(leadId);
    setState(() => _tab = 3);
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.enrichmentView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include enrichment. Ask a workspace '
            'admin if you need access.',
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
                  title: 'Enrichment',
                  subtitle:
                      'Website audits, decision makers evidenced on '
                      'leads\u2019 own websites, and relationship '
                      'edges from stored records.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  // Segmented labels wrap mid-word on phones
                  // (wave-25 golden defect hunt); narrow widths get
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
            0 => const _CoverageTab(),
            1 => _DecisionMakersTab(onOpenAudit: _openAudit),
            2 => const _EdgesTab(),
            _ => const _LeadAuditTab(),
          },
        ),
      ],
    );
  }
}

bool _canRun(WidgetRef ref) =>
    ref.watch(capabilitiesProvider).has(Perm.enrichmentRun);

Widget _loading(String label) => SliverToBoxAdapter(
  child: Padding(
    padding: const EdgeInsets.all(32),
    child: LoadingState(label: label),
  ),
);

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

Widget _jobRows(BuildContext context, EnrichmentJobCounts jobs) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    _row(context, 'Queued', '${jobs.queued}'),
    _row(context, 'Running', '${jobs.running}'),
    _row(context, 'Succeeded', '${jobs.succeeded}'),
    _row(context, 'Failed', '${jobs.failed}'),
    _row(context, 'Skipped', '${jobs.skipped}'),
    _row(context, 'Cancelled', '${jobs.cancelled}'),
  ],
);

class _CoverageTab extends ConsumerWidget {
  const _CoverageTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coverage = ref.watch(coverageProvider);
    final canRun = _canRun(ref);
    return coverage.when(
      loading: () => _loading('Loading enrichment coverage…'),
      error: (error, _) => SliverToBoxAdapter(
        child: ErrorState(
          failure: enrichmentFailure(error),
          onRetry: () => ref.invalidate(coverageProvider),
        ),
      ),
      data: (data) {
        final run = ref.watch(lastRunProvider) ?? data.latestRun;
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
                        onPressed: () => _startRun(context, ref),
                        icon: const Icon(Icons.play_arrow_outlined),
                        label: const Text('Start run'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => ref.invalidate(coverageProvider),
                      icon: const Icon(Icons.refresh_outlined),
                      label: const Text('Refresh'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (data.leadsTotal == 0) ...[
                  const NoticeBanner(
                    message:
                        'No leads in this workspace yet, so there is '
                        'nothing to audit. Coverage counts below are '
                        'the server\u2019s real zeros.',
                  ),
                  const SizedBox(height: 16),
                ],
                KpiGrid(
                  cards: [
                    KpiCard(
                      label: 'Leads',
                      value: '${data.leadsTotal}',
                      hint: 'in workspace',
                      icon: Icons.people_outline,
                    ),
                    KpiCard(
                      label: 'With website',
                      value: '${data.leadsWithWebsite}',
                      icon: Icons.language_outlined,
                    ),
                    KpiCard(
                      label: 'Without website',
                      value: '${data.leadsWithoutWebsite}',
                      icon: Icons.link_off_outlined,
                    ),
                    KpiCard(
                      label: 'Audited',
                      value: '${data.leadsAuditedSuccessfully}',
                      hint: 'at least one success',
                      icon: Icons.fact_check_outlined,
                    ),
                    KpiCard(
                      label: 'Failed attempt',
                      value: '${data.leadsWithFailedAttempt}',
                      hint: 'leads',
                      icon: Icons.error_outline,
                    ),
                    KpiCard(
                      label: 'Skipped attempt',
                      value: '${data.leadsWithSkippedAttempt}',
                      hint: 'leads',
                      icon: Icons.skip_next_outlined,
                    ),
                    KpiCard(
                      label: 'Never attempted',
                      value: '${data.leadsNeverAttempted}',
                      icon: Icons.hourglass_empty_outlined,
                    ),
                    KpiCard(
                      label: 'Decision makers',
                      value: '${data.decisionMakersTotal}',
                      hint: 'total recorded',
                      icon: Icons.person_search_outlined,
                    ),
                    KpiCard(
                      label: 'Decision-maker leads',
                      value: '${data.leadsWithDecisionMaker}',
                      icon: Icons.badge_outlined,
                    ),
                    KpiCard(
                      label: 'Competitor edges',
                      value: '${data.competitorEdges}',
                      icon: Icons.hub_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Website-audit jobs',
                  subtitle: '${data.jobs.total} job(s) in this workspace',
                  child: _jobRows(context, data.jobs),
                ),
                const SizedBox(height: 16),
                _RunCard(run: run),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'How this is counted',
                  child: Text(
                    data.basis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _startRun(BuildContext context, WidgetRef ref) async {
    EnrichmentRun? created;
    final done = await showStartRunForm(
      context,
      onSubmit: (limit) async {
        final result = await ref
            .read(enrichmentRepositoryProvider)
            .createRun(limit: limit);
        return result.fold((run) {
          created = run;
          return null;
        }, (failure) => failure);
      },
    );
    if (!done || created == null || !context.mounted) return;
    ref.read(lastRunProvider.notifier).set(created!);
    ref.invalidate(coverageProvider);
    showSnack(
      context,
      'Run ${Fmt.humanize(created!.status).toLowerCase()}: '
      '${created!.jobsEnqueued} audit job(s) queued. Jobs drain '
      'asynchronously — use Refresh run for live counts.',
    );
  }
}

class _RunCard extends ConsumerWidget {
  const _RunCard({required this.run});
  final EnrichmentRun? run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = run;
    if (current == null) {
      return const SectionCard(
        title: 'Latest run',
        child: Text(
          'No enrichment run yet in this workspace. Starting a run '
          'queues website-audit jobs that drain asynchronously.',
        ),
      );
    }
    return SectionCard(
      title: 'Latest run',
      subtitle: current.createdAt == null
          ? null
          : 'Created ${Fmt.dateTime(current.createdAt)}',
      trailing: StatusChip(status: current.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(context, 'Leads considered', '${current.leadsConsidered}'),
          _row(context, 'Jobs enqueued', '${current.jobsEnqueued}'),
          _row(context, 'Skipped — no website', '${current.skippedNoWebsite}'),
          _row(
            context,
            'Skipped — already in flight',
            '${current.skippedAlreadyInFlight}',
          ),
          _row(
            context,
            'Competitor edges inserted',
            '${current.competitorEdgesInserted}',
          ),
          if (current.finishedAt != null)
            _row(context, 'Finished', Fmt.dateTime(current.finishedAt)),
          if (current.jobs != null) ...[
            const SizedBox(height: 4),
            Text(
              'Jobs in this run',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            _jobRows(context, current.jobs!),
          ],
          if (current.status != 'completed') ...[
            const NoticeBanner(
              message:
                  'Jobs drain asynchronously on the server. The '
                  'counts above are the last server response, not a '
                  'live progress estimate.',
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: () => _refresh(context, ref, current.id),
            icon: const Icon(Icons.refresh_outlined),
            label: const Text('Refresh run'),
          ),
        ],
      ),
    );
  }

  Future<void> _refresh(BuildContext context, WidgetRef ref, String id) async {
    final result = await ref.read(enrichmentRepositoryProvider).run(id);
    if (!context.mounted) return;
    result.fold((run) {
      ref.read(lastRunProvider.notifier).set(run);
      ref.invalidate(coverageProvider);
      showSnack(
        context,
        'Run is ${Fmt.humanize(run.status).toLowerCase()} '
        '(${run.jobs?.queued ?? 0} queued, '
        '${run.jobs?.running ?? 0} running).',
      );
    }, (failure) => showSnack(context, failure.message));
  }
}

class _DecisionMakersTab extends ConsumerWidget {
  const _DecisionMakersTab({required this.onOpenAudit});
  final void Function(String leadId) onOpenAudit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(decisionMakersProvider);
    return page.when(
      loading: () => _loading('Loading decision makers…'),
      error: (error, _) => SliverToBoxAdapter(
        child: ErrorState(
          failure: enrichmentFailure(error),
          onRetry: () => ref.invalidate(decisionMakersProvider),
        ),
      ),
      data: (data) {
        if (data.items.isEmpty) {
          return const SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.person_search_outlined,
              title: 'No decision makers yet',
              message:
                  'No decision makers have been evidenced on lead '
                  'websites in this workspace. They appear here after '
                  'website audits find named people on a business\u2019s '
                  'own site.',
            ),
          );
        }
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text(
                  '${data.total} decision maker(s)',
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
                  child: _DecisionMakerCard(
                    person: data.items[index],
                    onOpenAudit: onOpenAudit,
                  ),
                ),
              ),
            ),
            if (data.items.length < data.total)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: OutlinedButton(
                    onPressed: () => ref
                        .read(decisionMakersLimitProvider.notifier)
                        .loadMore(),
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

class _DecisionMakerCard extends StatelessWidget {
  const _DecisionMakerCard({required this.person, required this.onOpenAudit});
  final DecisionMaker person;
  final void Function(String leadId) onOpenAudit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = [
      person.role,
      if (person.businessName != null) person.businessName!,
      Fmt.humanize(person.source),
      if (person.confidence != null) 'Confidence ${person.confidence}%',
      if (person.collectedAt != null)
        'Collected ${Fmt.date(person.collectedAt)}',
    ].join(' · ');
    return Card(
      child: InkWell(
        onTap: () => onOpenAudit(person.leadId),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      person.fullName.isEmpty
                          ? 'Unnamed person'
                          : person.fullName,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  StatusChip(status: person.source),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                meta,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (person.evidence != null) ...[
                const SizedBox(height: 6),
                Text(person.evidence!, style: theme.textTheme.bodyMedium),
              ],
              if (person.sourceUrl.isNotEmpty) ...[
                const SizedBox(height: 6),
                SelectableText(
                  person.sourceUrl,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => onOpenAudit(person.leadId),
                icon: const Icon(Icons.manage_search_outlined),
                label: const Text('View lead audit'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EdgesTab extends ConsumerWidget {
  const _EdgesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref.watch(edgeTypeProvider);
    final page = ref.watch(edgesProvider);
    final canRun = _canRun(ref);
    final lastGenerate = ref.watch(lastGenerateProvider);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: type == null,
                      onSelected: (_) =>
                          ref.read(edgeTypeProvider.notifier).set(null),
                    ),
                    for (final t in EdgeTypes.all)
                      ChoiceChip(
                        label: Text(Fmt.humanize(t)),
                        selected: type == t,
                        onSelected: (_) =>
                            ref.read(edgeTypeProvider.notifier).set(t),
                      ),
                  ],
                ),
                if (canRun) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () => _generate(context, ref),
                      icon: const Icon(Icons.hub_outlined),
                      label: const Text('Generate competitor edges'),
                    ),
                  ),
                ],
                if (lastGenerate != null) ...[
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Last generation',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _row(
                          context,
                          'Candidates',
                          '${lastGenerate.candidates}',
                        ),
                        _row(context, 'Inserted', '${lastGenerate.inserted}'),
                        _row(
                          context,
                          'Competitor edges total',
                          '${lastGenerate.competitorEdgesTotal}',
                        ),
                        Text(
                          lastGenerate.basis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        page.when(
          loading: () => _loading('Loading relationship edges…'),
          error: (error, _) => SliverToBoxAdapter(
            child: ErrorState(
              failure: enrichmentFailure(error),
              onRetry: () => ref.invalidate(edgesProvider),
            ),
          ),
          data: (data) {
            if (data.items.isEmpty) {
              return const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.hub_outlined,
                  title: 'No edges for this filter',
                  message:
                      'No stored relationships match. Competitor '
                      'edges come from same-city, same-industry lead '
                      'records; other edges come from stored '
                      'decision-maker, contact and opportunity links.',
                ),
              );
            }
            return SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    child: Text(
                      '${data.total} edge(s)',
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
                      child: _EdgeCard(edge: data.items[index]),
                    ),
                  ),
                ),
                if (data.items.length < data.total)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: OutlinedButton(
                        onPressed: () =>
                            ref.read(edgesLimitProvider.notifier).loadMore(),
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

  Future<void> _generate(BuildContext context, WidgetRef ref) async {
    GenerateEdgesResult? generated;
    final done = await showGenerateEdgesForm(
      context,
      onSubmit: (maxEdges) async {
        final result = await ref
            .read(enrichmentRepositoryProvider)
            .generateEdges(maxEdges: maxEdges);
        return result.fold((value) {
          generated = value;
          return null;
        }, (failure) => failure);
      },
    );
    if (!done || generated == null || !context.mounted) return;
    ref.read(lastGenerateProvider.notifier).set(generated!);
    ref.invalidate(edgesProvider);
    ref.invalidate(coverageProvider);
    showSnack(
      context,
      'Inserted ${generated!.inserted} of ${generated!.candidates} '
      'candidate competitor edge(s).',
    );
  }
}

class _EdgeCard extends StatelessWidget {
  const _EdgeCard({required this.edge});
  final RelationshipEdge edge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = [
      if (edge.label != null) edge.label!,
      if (edge.confidence != null) 'Confidence ${edge.confidence}%',
      if (edge.sourceRecord != null) Fmt.humanize(edge.sourceRecord),
    ].join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${_nodeLabel(edge.source)} → ${_nodeLabel(edge.target)}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: 12),
                StatusChip(status: edge.type),
              ],
            ),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                meta,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (edge.evidence != null) ...[
              const SizedBox(height: 6),
              Text(edge.evidence!, style: theme.textTheme.bodyMedium),
            ],
            if (edge.sourceUrl != null) ...[
              const SizedBox(height: 6),
              SelectableText(
                edge.sourceUrl!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _nodeLabel(EdgeNode node) =>
      node.label.isEmpty ? Fmt.humanize(node.type) : node.label;
}

class _LeadAuditTab extends ConsumerStatefulWidget {
  const _LeadAuditTab();

  @override
  ConsumerState<_LeadAuditTab> createState() => _LeadAuditTabState();
}

class _LeadAuditTabState extends ConsumerState<_LeadAuditTab> {
  late final TextEditingController _leadId;

  @override
  void initState() {
    super.initState();
    _leadId = TextEditingController(text: ref.read(auditLeadIdProvider) ?? '');
  }

  @override
  void dispose() {
    _leadId.dispose();
    super.dispose();
  }

  void _load() {
    final id = _leadId.text.trim();
    if (id.isEmpty) {
      showSnack(context, 'Enter a lead ID first.');
      return;
    }
    if (ref.read(auditLeadIdProvider) == id) {
      ref.invalidate(leadAuditProvider(id));
    } else {
      ref.read(auditLeadIdProvider.notifier).set(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final leadId = ref.watch(auditLeadIdProvider);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _leadId,
                    decoration: const InputDecoration(
                      labelText: 'Lead ID',
                      hintText: 'Paste a lead ID, or tap a decision maker',
                    ),
                    onSubmitted: (_) => _load(),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.manage_search_outlined),
                  label: const Text('Load audit'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (leadId == null)
              const EmptyState(
                icon: Icons.manage_search_outlined,
                title: 'No lead selected',
                message:
                    'Tap a decision maker, or enter a lead ID above, '
                    'to see its latest website audit and attempts.',
              )
            else
              _AuditBody(leadId: leadId),
          ],
        ),
      ),
    );
  }
}

class _AuditBody extends ConsumerWidget {
  const _AuditBody({required this.leadId});
  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audit = ref.watch(leadAuditProvider(leadId));
    return audit.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: LoadingState(label: 'Loading lead audit…'),
      ),
      error: (error, _) => ErrorState(
        failure: enrichmentFailure(error),
        onRetry: () => ref.invalidate(leadAuditProvider(leadId)),
      ),
      data: (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            title: 'Attempts',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row(context, 'Succeeded', '${data.attemptsSucceeded}'),
                _row(context, 'Failed', '${data.attemptsFailed}'),
                _row(context, 'Skipped', '${data.attemptsSkipped}'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!data.hasAnyAttempt)
            const EmptyState(
              icon: Icons.manage_search_outlined,
              title: 'No audit attempt yet',
              message:
                  'This lead has never been website-audited. A run '
                  'that considers it will queue an audit if it has a '
                  'stored website.',
            )
          else ...[
            _AuditCard(
              title: 'Latest successful audit',
              audit: data.latestSuccessfulAudit,
              emptyMessage:
                  'No successful audit yet — failed or skipped '
                  'attempts never erase a prior success, and none '
                  'exists for this lead so far.',
            ),
            const SizedBox(height: 16),
            _AuditCard(
              title: 'Latest attempt',
              audit: data.latestAttempt,
              emptyMessage: 'No audit attempt recorded.',
            ),
          ],
          const SizedBox(height: 16),
          SectionCard(
            title: 'Decision makers',
            subtitle: '${data.decisionMakers.length} recorded for this lead',
            child: data.decisionMakers.isEmpty
                ? const Text('No decision makers recorded for this lead yet.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final person in data.decisionMakers)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            '${person.fullName} — ${person.role}'
                            '${person.confidence == null ? '' : ' · ${person.confidence}%'}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _AuditCard extends StatelessWidget {
  const _AuditCard({
    required this.title,
    required this.audit,
    required this.emptyMessage,
  });
  final String title;
  final WebsiteAudit? audit;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final current = audit;
    if (current == null) {
      return SectionCard(title: title, child: Text(emptyMessage));
    }
    final signalKeys = current.signals.keys.toList()..sort();
    return SectionCard(
      title: title,
      subtitle: current.fetchedAt == null
          ? null
          : 'Fetched ${Fmt.dateTime(current.fetchedAt)}',
      trailing: StatusChip(status: current.outcome),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(context, 'Requested URL', current.requestedUrl),
          if (current.finalUrl != null)
            _row(context, 'Final URL', current.finalUrl!),
          if (current.httpStatus != null)
            _row(context, 'HTTP status', '${current.httpStatus}'),
          _row(context, 'Robots', Fmt.humanize(current.robotsStatus)),
          if (current.failureReason != null)
            _row(
              context,
              'Failure reason',
              Fmt.humanize(current.failureReason),
            ),
          if (current.failureDetail != null)
            _row(context, 'Failure detail', current.failureDetail!),
          if (current.responseBytes != null)
            _row(context, 'Response bytes', '${current.responseBytes}'),
          if (current.durationMs != null)
            _row(context, 'Duration', '${current.durationMs} ms'),
          if (signalKeys.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Signals', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            for (final key in signalKeys)
              _row(context, Fmt.humanize(key), '${current.signals[key]}'),
          ],
        ],
      ),
    );
  }
}
