import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';
import 'package:leadtend_app/features/crm_insights/presentation/pages/discovery_budget_sections.dart';
import 'package:material_ui/material_ui.dart';

/// Staff insights & global search (waves 49, 76): one destination,
/// independently permission-gated sections. A section renders and
/// fetches only when the session holds its exact backend key
/// (`search.view`, `revenue.view`, `tasks.view`, `geo.view`,
/// `graph.view`, `discovery.view`, `integrations.view`); the
/// discovery budget additionally renders an honest no-fetch
/// notice for a `discovery.manage`-only session. Customers and
/// read-only roles without those keys see and fetch nothing.
class InsightsPage extends ConsumerStatefulWidget {
  const InsightsPage({super.key});

  @override
  ConsumerState<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends ConsumerState<InsightsPage> {
  int _epoch = 0;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasInsightsAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include staff insights. '
            'Ask a workspace admin if you need access.',
      );
    }
    return RefreshIndicator(
      onRefresh: () async => setState(() => _epoch++),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PageHeader(
                    title: 'Insights',
                    subtitle:
                        'Global search, revenue, upcoming tasks, geo, '
                        'relationships, discovery and integrations — '
                        'each section behind its own permission.',
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (caps.has(Perm.searchView)) ...[
                          const _SearchSection(),
                          const SizedBox(height: 16),
                        ],
                        if (caps.has(Perm.revenueView)) ...[
                          _AsyncSection<RevenueSummary>(
                            epoch: _epoch,
                            load: () => ref
                                .read(insightsRepositoryProvider)
                                .revenueSummary(),
                            builder: (context, data) =>
                                _RevenueBody(summary: data),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (caps.has(Perm.tasksView)) ...[
                          _UpcomingTasksSection(epoch: _epoch),
                          const SizedBox(height: 16),
                        ],
                        if (caps.has(Perm.geoView)) ...[
                          _AsyncSection<GeoSummary>(
                            epoch: _epoch,
                            load: () => ref
                                .read(insightsRepositoryProvider)
                                .geoSummary(),
                            builder: (context, data) => _GeoBody(geo: data),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (caps.has(Perm.graphView)) ...[
                          _AsyncSection<RelationshipGraph>(
                            epoch: _epoch,
                            load: () => ref
                                .read(insightsRepositoryProvider)
                                .relationshipGraph(),
                            builder: (context, data) => _GraphBody(graph: data),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (caps.has(Perm.discoveryView)) ...[
                          _AsyncSection<DiscoveryStatus>(
                            epoch: _epoch,
                            load: () => ref
                                .read(insightsRepositoryProvider)
                                .discoveryStatus(),
                            builder: (context, data) =>
                                _DiscoveryBody(status: data),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (caps.has(Perm.discoveryView) ||
                            caps.has(Perm.discoveryManage)) ...[
                          DiscoveryBudgetSection(epoch: _epoch),
                          const SizedBox(height: 16),
                        ],
                        if (caps.has(Perm.discoveryView)) ...[
                          DiscoveryCostLedgerSection(epoch: _epoch),
                          const SizedBox(height: 16),
                        ],
                        if (caps.has(Perm.integrationsView))
                          _AsyncSection<IntegrationsStatus>(
                            epoch: _epoch,
                            load: () => ref
                                .read(insightsRepositoryProvider)
                                .integrationsStatus(),
                            builder: (context, data) =>
                                _IntegrationsBody(status: data),
                          ),
                      ],
                    ),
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

/// Loads one section with a stale-response guard: every reload (or
/// page refresh epoch) bumps the generation and older responses are
/// dropped. Server error envelope text is shown verbatim.
class _AsyncSection<T> extends StatefulWidget {
  const _AsyncSection({
    required this.epoch,
    required this.load,
    required this.builder,
  });

  final int epoch;
  final Future<Result<T>> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  @override
  State<_AsyncSection<T>> createState() => _AsyncSectionState<T>();
}

class _AsyncSectionState<T> extends State<_AsyncSection<T>> {
  T? _data;
  Failure? _error;
  bool _loading = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(_AsyncSection<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch) _fetch();
  }

  Future<void> _fetch() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.load();
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      result.fold((data) => _data = data, (failure) => _error = failure);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) {
      return const SectionCard(
        title: 'Loading…',
        child: LinearProgressIndicator(),
      );
    }
    if (_error != null && _data == null) {
      return SectionCard(
        title: 'Could not load',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NoticeBanner(message: _error!.message, isError: true),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _fetch,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    return widget.builder(context, data);
  }
}

/// Client-side load-more over an already-fetched list.
class _ShowMoreList extends StatefulWidget {
  const _ShowMoreList({required this.itemCount, required this.itemBuilder});

  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  State<_ShowMoreList> createState() => _ShowMoreListState();
}

class _ShowMoreListState extends State<_ShowMoreList> {
  static const _page = 10;
  int _shown = _page;

  @override
  Widget build(BuildContext context) {
    final shown = _shown.clamp(0, widget.itemCount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < shown; i++) widget.itemBuilder(context, i),
        if (shown < widget.itemCount)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _shown += _page),
              icon: const Icon(Icons.expand_more),
              label: Text('Show more ($shown of ${widget.itemCount})'),
            ),
          ),
      ],
    );
  }
}

Widget _kvRow(BuildContext context, String label, String value) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        const SizedBox(width: 12),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

Widget _basisText(BuildContext context, String? basis) {
  if (basis == null) return const SizedBox.shrink();
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      basis,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

// ------------------------------------------------------------ search

class _SearchSection extends ConsumerStatefulWidget {
  const _SearchSection();

  @override
  ConsumerState<_SearchSection> createState() => _SearchSectionState();
}

class _SearchSectionState extends ConsumerState<_SearchSection> {
  final _controller = TextEditingController();
  GlobalSearchResult? _result;
  Failure? _error;
  bool _loading = false;
  int _generation = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _controller.text.trim();
    if (query.isEmpty) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref
        .read(insightsRepositoryProvider)
        .globalSearch(query: query);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      result.fold((data) => _result = data, (failure) => _error = failure);
    });
  }

  String? _routeFor(SearchHit hit, Capabilities caps) {
    if (hit.id.isEmpty) return null;
    return switch (hit.kind) {
      'lead' when caps.has(Perm.leadsView) => '/crm/leads/${hit.id}',
      'account' when caps.has(Perm.accountsView) =>
        '/crm/directory/accounts/${hit.id}',
      'contact' when caps.has(Perm.contactsView) =>
        '/crm/directory/contacts/${hit.id}',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final result = _result;
    return SectionCard(
      title: 'Global search',
      subtitle: 'Leads, accounts and contacts in this workspace',
      icon: Icons.search,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: const InputDecoration(
                    labelText: 'Search',
                    hintText: 'Business, person or email',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _loading ? null : _search,
                child: Text(_loading ? 'Searching…' : 'Search'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            NoticeBanner(message: _error!.message, isError: true),
          ] else if (result != null) ...[
            const SizedBox(height: 12),
            if (result.items.isEmpty)
              Text('No matches for “${result.query}” in your scope.')
            else
              for (final hit in result.items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.search_outlined),
                  title: Text(hit.title),
                  subtitle: Text(
                    [
                      Fmt.humanize(hit.kind),
                      if (hit.subtitle != null) hit.subtitle!,
                      if (hit.updatedAt != null)
                        'Updated ${Fmt.dateTime(hit.updatedAt)}',
                    ].join(' · '),
                  ),
                  trailing: _routeFor(hit, caps) == null
                      ? null
                      : const Icon(Icons.chevron_right),
                  onTap: _routeFor(hit, caps) == null
                      ? null
                      : () => context.push(_routeFor(hit, caps)!),
                ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ revenue

class _RevenueBody extends StatelessWidget {
  const _RevenueBody({required this.summary});
  final RevenueSummary summary;

  Widget _category(
    BuildContext context,
    String title,
    RevenueCategory category,
    List<(String, String)> counts,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
              Text(
                Fmt.moneyUsd(category.amountUsd),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          for (final (label, key) in counts)
            _kvRow(context, label, '${category.count(key) ?? '—'}'),
          _basisText(context, category.basis),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Revenue summary',
      subtitle:
          'Potential, forecast, contracted and collected stay '
          'strictly separated — never summed (${summary.currency})',
      icon: Icons.payments_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _category(context, 'Potential', summary.potential, const [
            ('Leads with estimate', 'lead_count'),
            ('Leads without estimate', 'leads_without_estimate'),
          ]),
          _category(context, 'Forecast', summary.forecast, const [
            ('Open opportunities counted', 'opportunity_count'),
            (
              'Excluded (missing amount/probability)',
              'excluded_missing_amount_or_probability',
            ),
          ]),
          _category(context, 'Contracted', summary.contracted, const [
            ('Contracts', 'contract_count'),
            (
              'Won opportunities without contract',
              'won_opportunities_without_contract',
            ),
          ]),
          _category(context, 'Collected', summary.collected, const [
            ('Recorded payments', 'payment_count'),
            ('Pending (USD)', 'pending_usd'),
            ('Refunded (USD)', 'refunded_usd'),
          ]),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ tasks

class _UpcomingTasksSection extends ConsumerStatefulWidget {
  const _UpcomingTasksSection({required this.epoch});
  final int epoch;

  @override
  ConsumerState<_UpcomingTasksSection> createState() =>
      _UpcomingTasksSectionState();
}

class _UpcomingTasksSectionState extends ConsumerState<_UpcomingTasksSection> {
  static const _pageSize = 20;
  int _limit = _pageSize;
  UpcomingTasks? _data;
  Failure? _error;
  bool _loading = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(_UpcomingTasksSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch) {
      _limit = _pageSize;
      _fetch();
    }
  }

  Future<void> _fetch() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref
        .read(insightsRepositoryProvider)
        .upcomingTasks(limit: _limit);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      result.fold((data) => _data = data, (failure) => _error = failure);
    });
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final data = _data;
    return SectionCard(
      title: 'Upcoming tasks',
      subtitle: 'Open tasks due soonest, in your assignment scope',
      icon: Icons.task_alt_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_loading && data == null)
            const LinearProgressIndicator()
          else if (_error != null && data == null) ...[
            NoticeBanner(message: _error!.message, isError: true),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _fetch,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ),
          ] else if (data == null || data.items.isEmpty)
            const Text('No open tasks due in your scope.')
          else ...[
            _ShowMoreList(
              itemCount: data.items.length,
              itemBuilder: (context, index) {
                final task = data.items[index];
                final canOpenLead =
                    caps.has(Perm.leadsView) &&
                    task.leadId != null &&
                    task.leadId!.isNotEmpty;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule_outlined),
                  title: Text(task.title),
                  subtitle: Text(
                    [
                      'Due ${Fmt.dateTime(task.dueAt)}',
                      if (task.notes != null) task.notes!,
                    ].join(' · '),
                  ),
                  trailing: canOpenLead
                      ? const Icon(Icons.chevron_right)
                      : null,
                  onTap: canOpenLead
                      ? () => context.push('/crm/leads/${task.leadId}')
                      : null,
                );
              },
            ),
            // The endpoint has no offset: a full page may hide more,
            // so load-more re-asks with a larger limit.
            if (data.items.length >= _limit)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _loading
                      ? null
                      : () {
                          _limit += _pageSize;
                          _fetch();
                        },
                  icon: const Icon(Icons.expand_more),
                  label: Text(
                    _loading ? 'Loading…' : 'Load more upcoming tasks',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ geo

class _GeoBody extends StatelessWidget {
  const _GeoBody({required this.geo});
  final GeoSummary geo;

  Widget _rows(
    BuildContext context,
    String title,
    List<GeoCountRow> rows,
    String Function(GeoCountRow row) label,
  ) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          _ShowMoreList(
            itemCount: rows.length,
            itemBuilder: (context, index) =>
                _kvRow(context, label(rows[index]), '${rows[index].leadCount}'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final empty =
        geo.byCountry.isEmpty &&
        geo.byCity.isEmpty &&
        geo.industryDensity.isEmpty;
    return SectionCard(
      title: 'Geo summary',
      subtitle: 'Stored leads by country, city and industry density',
      icon: Icons.public_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (empty)
            const Text('No leads stored yet, so there is no geo summary.')
          else ...[
            _rows(
              context,
              'By country',
              geo.byCountry,
              (row) => row.countryCode ?? 'Unknown',
            ),
            _rows(
              context,
              'By city',
              geo.byCity,
              (row) => '${row.city ?? 'Unknown'} (${row.countryCode ?? '—'})',
            ),
            _rows(
              context,
              'Industry density',
              geo.industryDensity,
              (row) =>
                  '${row.industry ?? 'Unknown'} (${row.countryCode ?? '—'})',
            ),
          ],
          if (geo.coordinatesInRetention != null)
            _kvRow(
              context,
              'Coordinates inside retention window',
              '${geo.coordinatesInRetention}',
            ),
          _basisText(context, geo.basis),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ graph

class _GraphBody extends StatelessWidget {
  const _GraphBody({required this.graph});
  final RelationshipGraph graph;

  @override
  Widget build(BuildContext context) {
    final counts = graph.nodeCountsByType;
    return SectionCard(
      title: 'Relationship graph',
      subtitle:
          '${graph.nodes.length} nodes · ${graph.edges.length} '
          'relationships (server-capped per type)',
      icon: Icons.hub_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (graph.nodes.isEmpty)
            const Text('No relationship data in this workspace yet.')
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in counts.entries)
                  Chip(
                    label: Text('${Fmt.humanize(entry.key)}: ${entry.value}'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (graph.edges.isEmpty)
              const Text('No relationships recorded between these nodes.')
            else
              _ShowMoreList(
                itemCount: graph.edges.length,
                itemBuilder: (context, index) {
                  final edge = graph.edges[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: const Icon(Icons.link_outlined),
                    title: Text(
                      '${graph.labelOf(edge.source)} → '
                      '${graph.labelOf(edge.target)}',
                    ),
                    subtitle: Text(Fmt.humanize(edge.label ?? edge.type)),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ discovery

class _DiscoveryBody extends StatelessWidget {
  const _DiscoveryBody({required this.status});
  final DiscoveryStatus status;

  @override
  Widget build(BuildContext context) {
    final totals = status.totals;
    final coverage = status.coverage;
    final latest = status.latestRun;
    return SectionCard(
      title: 'Discovery status',
      subtitle: 'Recorded discovery runs and live coverage (read-only)',
      icon: Icons.travel_explore_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _kvRow(context, 'Running now', status.running ? 'Yes' : 'No'),
          if (status.intervalHours != null)
            _kvRow(context, 'Interval (hours)', '${status.intervalHours}'),
          if (status.nextRunAt != null)
            _kvRow(context, 'Next run', Fmt.dateTime(status.nextRunAt)),
          _kvRow(context, 'Slices covered', '${status.slicesCovered}'),
          const SizedBox(height: 8),
          Text('Totals', style: Theme.of(context).textTheme.titleSmall),
          _kvRow(context, 'Runs', '${totals.integer('runs') ?? '—'}'),
          _kvRow(
            context,
            'Succeeded / partial / failed',
            '${totals.integer('succeeded_runs') ?? '—'} / '
                '${totals.integer('partial_runs') ?? '—'} / '
                '${totals.integer('failed_runs') ?? '—'}',
          ),
          _kvRow(
            context,
            'Candidates seen',
            '${totals.integer('candidates_seen') ?? '—'}',
          ),
          _kvRow(context, 'Qualified', '${totals.integer('qualified') ?? '—'}'),
          _kvRow(
            context,
            'Leads added',
            '${totals.integer('leads_added') ?? '—'}',
          ),
          const SizedBox(height: 8),
          Text('Coverage', style: Theme.of(context).textTheme.titleSmall),
          _kvRow(
            context,
            'Leads total',
            '${coverage.integer('leads_total') ?? '—'}',
          ),
          _kvRow(
            context,
            'Leads with media',
            '${coverage.integer('leads_with_media') ?? '—'}',
          ),
          _kvRow(
            context,
            'Leads enriched',
            '${coverage.integer('leads_enriched') ?? '—'}',
          ),
          _kvRow(
            context,
            'Leads analyzed',
            '${coverage.integer('leads_analyzed') ?? '—'}',
          ),
          _kvRow(
            context,
            'Leads with intelligence',
            '${coverage.integer('leads_with_intelligence') ?? '—'}',
          ),
          if (latest != null) ...[
            const SizedBox(height: 8),
            Text('Latest run', style: Theme.of(context).textTheme.titleSmall),
            _kvRow(context, 'Status', Fmt.humanize(latest.status)),
            if (latest.sliceLabel != null)
              _kvRow(context, 'Slice', latest.sliceLabel!),
            if (latest.startedAt != null)
              _kvRow(context, 'Started', Fmt.dateTime(latest.startedAt)),
            _kvRow(
              context,
              'Candidates / qualified / added',
              '${latest.candidatesSeen ?? '—'} / '
                  '${latest.qualified ?? '—'} / '
                  '${latest.leadsAdded ?? '—'}',
            ),
          ],
          if (status.recentRuns.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Recent runs', style: Theme.of(context).textTheme.titleSmall),
            _ShowMoreList(
              itemCount: status.recentRuns.length,
              itemBuilder: (context, index) {
                final run = status.recentRuns[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.history_outlined),
                  title: Text(run.sliceLabel ?? 'Discovery run'),
                  subtitle: Text(
                    [
                      Fmt.humanize(run.status),
                      if (run.city != null) run.city!,
                      if (run.startedAt != null) Fmt.dateTime(run.startedAt),
                      'Added ${run.leadsAdded ?? '—'}',
                    ].join(' · '),
                  ),
                );
              },
            ),
          ],
          for (final error in status.errors) ...[
            const SizedBox(height: 8),
            NoticeBanner(
              message:
                  '${error.str('slice_label') ?? 'Discovery'}: '
                  '${error.str('error') ?? 'Unknown error'}',
              isError: true,
            ),
          ],
          _basisText(context, status.basis),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ integrations

class _IntegrationsBody extends StatelessWidget {
  const _IntegrationsBody({required this.status});
  final IntegrationsStatus status;

  String _configured(JsonMap map) {
    final configured = map.boolean('configured');
    if (configured == null) return Fmt.humanize(map.str('status'));
    return configured ? 'Configured' : 'Not configured';
  }

  @override
  Widget build(BuildContext context) {
    final places = status.placesProvider;
    final ai = status.aiProvider;
    return SectionCard(
      title: 'Integrations status',
      subtitle: 'Configuration status only — the server sends no secrets',
      icon: Icons.integration_instructions_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _kvRow(
            context,
            'Database',
            Fmt.humanize(status.database.str('status')),
          ),
          _kvRow(context, 'Redis', Fmt.humanize(status.redis.str('status'))),
          _basisText(context, status.redis.str('basis')),
          const SizedBox(height: 8),
          _kvRow(context, 'Places provider', places.str('provider') ?? '—'),
          _kvRow(context, 'Places status', _configured(places)),
          if (places.str('attribution') != null)
            _kvRow(context, 'Attribution', places.str('attribution')!),
          _basisText(context, places.str('basis')),
          const SizedBox(height: 8),
          _kvRow(context, 'AI provider', ai.str('provider') ?? '—'),
          _kvRow(context, 'AI status', _configured(ai)),
          if (ai.str('model') != null)
            _kvRow(context, 'AI model', ai.str('model')!),
          if (ai.str('reason') != null) _basisText(context, ai.str('reason')),
          const SizedBox(height: 8),
          _kvRow(
            context,
            'Public contact form',
            Fmt.humanize(status.publicContactForm.str('status')),
          ),
          _basisText(context, status.publicContactForm.str('basis')),
        ],
      ),
    );
  }
}
