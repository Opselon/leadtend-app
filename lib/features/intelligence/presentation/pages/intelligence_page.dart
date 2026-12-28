import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/charts.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_analytics/crm_analytics.dart';
import 'package:leadtend_app/features/intelligence/domain/intelligence.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// BI + Market Intelligence + B2B hub (expansion directive).
///
/// Real data only: this page renders the existing /analytics
/// funnel (full BI dashboards/reports/KPIs/usage live in
/// `crm_bi`, contract issue #58); market sizing is a user-input
/// calculator labelled as an estimate; RFQ/quotation/PO/supplier
/// and competitor data render honest unavailable states until
/// their backend contracts deploy — never placeholder numbers.
/// Saved views/searches here are device-only and say so.
class IntelligencePage extends ConsumerStatefulWidget {
  const IntelligencePage({super.key});

  @override
  ConsumerState<IntelligencePage> createState() => _IntelligencePageState();
}

class _IntelligencePageState extends ConsumerState<IntelligencePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        const PageHeader(
          title: 'BI & Market',
          subtitle: 'Dashboards, market research and B2B workflows',
        ),
        PageBody(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('BI')),
                    ButtonSegment(value: 1, label: Text('Market')),
                    ButtonSegment(value: 2, label: Text('B2B')),
                    ButtonSegment(value: 3, label: Text('Comms')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (value) =>
                      setState(() => _tab = value.first),
                ),
                const SizedBox(height: 16),
                switch (_tab) {
                  0 => const _BiTab(),
                  1 => const _MarketTab(),
                  2 => const _B2bTab(),
                  _ => const _CommsTab(),
                },
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BiTab extends ConsumerStatefulWidget {
  const _BiTab();

  @override
  ConsumerState<_BiTab> createState() => _BiTabState();
}

class _BiTabState extends ConsumerState<_BiTab> {
  static const _prefsKey = 'bi_saved_views_v1';
  String _dimension = 'status';
  String _chart = 'bars';
  bool _descending = true;
  bool _showShare = true;
  int _minCount = 0;
  List<SavedView> _views = const [];

  @override
  void initState() {
    super.initState();
    _loadViews();
  }

  Future<void> _loadViews() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _views = SavedView.decodeList(prefs.getString(_prefsKey)));
  }

  Future<void> _persistViews() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, SavedView.encodeList(_views));
  }

  Future<void> _saveView() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save view on this device'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'View name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    setState(() {
      _views = [
        ..._views.where((view) => view.name != name.trim()),
        SavedView(
          name: name.trim(),
          dimension: _dimension,
          chart: _chart,
          descending: _descending,
          minCount: _minCount,
          showShare: _showShare,
        ),
      ];
    });
    await _persistViews();
    if (mounted) showSnack(context, 'View saved on this device.');
  }

  @override
  Widget build(BuildContext context) {
    final funnel = ref.watch(funnelProvider(_dimension));
    final capabilities = ref.watch(capabilitiesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Dashboard builder',
          subtitle: 'Real funnel data from your workspace',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  DropdownButton<String>(
                    value: _dimension,
                    items: const [
                      DropdownMenuItem(
                        value: 'status',
                        child: Text('By status'),
                      ),
                      DropdownMenuItem(
                        value: 'segment',
                        child: Text('By segment'),
                      ),
                      DropdownMenuItem(
                        value: 'country',
                        child: Text('By country'),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => _dimension = value ?? 'status'),
                  ),
                  DropdownButton<String>(
                    value: _chart,
                    items: const [
                      DropdownMenuItem(value: 'bars', child: Text('Bars')),
                      DropdownMenuItem(value: 'donut', child: Text('Donut')),
                    ],
                    onChanged: (value) =>
                        setState(() => _chart = value ?? 'bars'),
                  ),
                  FilterChip(
                    label: const Text('Largest first'),
                    selected: _descending,
                    onSelected: (value) => setState(() => _descending = value),
                  ),
                  FilterChip(
                    label: const Text('Show share %'),
                    selected: _showShare,
                    onSelected: (value) => setState(() => _showShare = value),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(child: Text('Minimum count')),
                  IconButton(
                    tooltip: 'Decrease minimum',
                    onPressed: _minCount == 0
                        ? null
                        : () => setState(() => _minCount--),
                    icon: const Icon(Icons.remove),
                  ),
                  Text('$_minCount'),
                  IconButton(
                    tooltip: 'Increase minimum',
                    onPressed: () => setState(() => _minCount++),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const NoticeBanner(
                message:
                    'Time-range series, period comparison, saved/'
                    'shared dashboards, reports and KPIs live in '
                    'the BI section (contract issue #58). This '
                    'builder stays on the funnel; nothing here is '
                    'estimated.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        funnel.when(
          data: (rows) {
            final shaped = shapeRows(
              [
                for (final row in rows)
                  (
                    label: Fmt.humanize(row.label),
                    raw: row.label,
                    count: row.count,
                  ),
              ],
              descending: _descending,
              minCount: _minCount,
            );
            final total = shaped.fold<int>(0, (sum, row) => sum + row.count);
            return SectionCard(
              title: 'Leads by $_dimension',
              subtitle: '${Fmt.compact(total)} leads in view',
              trailing: IconButton(
                tooltip: 'Copy CSV export',
                onPressed: shaped.isEmpty
                    ? null
                    : () async {
                        await Clipboard.setData(
                          ClipboardData(text: rowsToCsv(shaped)),
                        );
                        if (context.mounted) {
                          showSnack(context, 'CSV copied to clipboard.');
                        }
                      },
                icon: const Icon(Icons.download_outlined),
              ),
              child: shaped.isEmpty
                  ? const EmptyState(
                      icon: Icons.bar_chart_outlined,
                      title: 'No data in this view',
                      message:
                          'No funnel rows match the current filter. '
                          'Lower the minimum count or change dimension.',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_chart == 'donut')
                          DonutChart(
                            slices: [
                              for (final row in shaped.take(12))
                                ChartSlice(
                                  label: row.label,
                                  value: row.count.toDouble(),
                                ),
                            ],
                          )
                        else
                          RankedBars(
                            slices: [
                              for (final row in shaped.take(12))
                                ChartSlice(
                                  label: row.label,
                                  value: row.count.toDouble(),
                                ),
                            ],
                          ),
                        const SizedBox(height: 8),
                        for (final row in shaped)
                          ListTile(
                            minTileHeight: 56,
                            title: Text(row.label),
                            subtitle: _showShare && total > 0
                                ? Text(
                                    '${(row.count * 100 / total).toStringAsFixed(1)}% of view',
                                  )
                                : null,
                            trailing: Text(Fmt.compact(row.count)),
                            onTap: capabilities.has(Perm.leadsView)
                                ? () => context.go(
                                    Uri(
                                      path: '/crm/leads',
                                      queryParameters: _dimension == 'status'
                                          ? {'status': row.raw}
                                          : {'search': row.raw},
                                    ).toString(),
                                  )
                                : null,
                          ),
                      ],
                    ),
            );
          },
          loading: () =>
              const SectionCard(title: 'Dashboard', child: LoadingState()),
          error: (error, _) => SectionCard(
            title: 'Dashboard',
            child: ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(funnelProvider(_dimension)),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Saved views',
          subtitle: 'On this device only — sharing needs the backend',
          trailing: FilledButton.icon(
            onPressed: _saveView,
            icon: const Icon(Icons.bookmark_add_outlined),
            label: const Text('Save view'),
          ),
          child: _views.isEmpty
              ? const Text('No saved views yet.')
              : Column(
                  children: [
                    for (final view in _views)
                      ListTile(
                        minTileHeight: 56,
                        title: Text(view.name),
                        subtitle: Text(
                          '${view.dimension} · ${view.chart} · '
                          'min ${view.minCount}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Delete view',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            setState(() {
                              _views = _views
                                  .where((item) => item.name != view.name)
                                  .toList();
                            });
                            await _persistViews();
                          },
                        ),
                        onTap: () => setState(() {
                          _dimension = view.dimension;
                          _chart = view.chart;
                          _descending = view.descending;
                          _minCount = view.minCount;
                          _showShare = view.showShare;
                        }),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _MarketTab extends ConsumerStatefulWidget {
  const _MarketTab();

  @override
  ConsumerState<_MarketTab> createState() => _MarketTabState();
}

class _MarketTabState extends ConsumerState<_MarketTab> {
  static const _prefsKey = 'market_saved_searches_v2';
  final _industry = TextEditingController();
  final _geo = TextEditingController();
  final _accounts = TextEditingController();
  final _value = TextEditingController();
  final _serviceable = TextEditingController();
  final _obtainable = TextEditingController();
  List<SavedSearch> _searches = const [];
  String? _error;
  ({double tam, double sam, double som})? _result;

  @override
  void initState() {
    super.initState();
    _loadSearches();
  }

  @override
  void dispose() {
    for (final controller in [
      _industry,
      _geo,
      _accounts,
      _value,
      _serviceable,
      _obtainable,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSearches() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _searches = SavedSearch.decodeList(prefs.getString(_prefsKey)),
    );
  }

  Future<void> _saveSearch() async {
    final search = SavedSearch(
      industry: _industry.text.trim(),
      geo: _geo.text.trim(),
    );
    if (search.label.isEmpty) {
      showSnack(context, 'Enter an industry or geography first.');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final next = [
      ..._searches.where((item) => item.label != search.label),
      search,
    ];
    await prefs.setString(_prefsKey, SavedSearch.encodeList(next));
    if (!mounted) return;
    setState(() => _searches = next);
    showSnack(context, 'Search saved on this device.');
  }

  void _calculate() {
    final result = marketSize(
      accounts: double.tryParse(_accounts.text) ?? 0,
      annualValue: double.tryParse(_value.text) ?? 0,
      serviceablePct: double.tryParse(_serviceable.text) ?? 0,
      obtainablePct: double.tryParse(_obtainable.text) ?? 0,
    );
    setState(() {
      _result = result;
      _error = result == null
          ? 'Enter accounts and annual value above zero, and '
                'percentages between 1 and 100.'
          : null;
    });
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool number = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Market research workspace',
          subtitle: 'Industry and geography focus',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(_industry, 'Industry'),
              _field(_geo, 'Geography'),
              FilledButton.icon(
                onPressed: _saveSearch,
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Save search on this device'),
              ),
              if (_searches.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final search in _searches)
                  ListTile(
                    minTileHeight: 56,
                    title: Text(search.label),
                    onTap: () => setState(() {
                      _industry.text = search.industry;
                      _geo.text = search.geo;
                    }),
                    trailing: IconButton(
                      tooltip: 'Delete saved search',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                        final next = _searches
                            .where((item) => item.label != search.label)
                            .toList();
                        await prefs.setString(
                          _prefsKey,
                          SavedSearch.encodeList(next),
                        );
                        if (mounted) setState(() => _searches = next);
                      },
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              const NoticeBanner(
                message:
                    'Competitor comparison and opportunity discovery '
                    'are unavailable: no backend contract exists yet, '
                    'and competitor figures will only ever render '
                    'with their source and confidence shown (issue '
                    '#58).',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'TAM / SAM / SOM estimator',
          subtitle: 'Estimate from your inputs — not verified data',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(_accounts, 'Target accounts', number: true),
              _field(_value, 'Annual value per account (USD)', number: true),
              _field(_serviceable, 'Serviceable share % (SAM)', number: true),
              _field(_obtainable, 'Obtainable share % (SOM)', number: true),
              FilledButton.icon(
                onPressed: _calculate,
                icon: const Icon(Icons.calculate_outlined),
                label: const Text('Calculate estimate'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                NoticeBanner(message: _error!, isError: true),
              ],
              if (_result case final result?) ...[
                const SizedBox(height: 12),
                DetailRows(
                  rows: [
                    ('TAM (estimate)', Fmt.moneyUsd(result.tam)),
                    ('SAM (estimate)', Fmt.moneyUsd(result.sam)),
                    ('SOM (estimate)', Fmt.moneyUsd(result.som)),
                  ],
                ),
                const Text(
                  'Methodology: TAM = accounts × annual value; '
                  'SAM = TAM × serviceable %; SOM = SAM × '
                  'obtainable %. Inputs are yours; treat results '
                  'as estimates, never verified market facts.',
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _B2bTab extends ConsumerWidget {
  const _B2bTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    Widget link(
      String title,
      String subtitle,
      IconData icon,
      String path,
      bool allowed,
    ) {
      if (!allowed) return const SizedBox.shrink();
      return ListTile(
        minTileHeight: 56,
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go(path),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'B2B commerce',
          subtitle: 'Live workflows in this workspace',
          child: Column(
            children: [
              link(
                'Directory',
                'Contacts and accounts',
                Icons.contacts_outlined,
                '/crm/directory',
                capabilities.hasAny(const [
                  Perm.contactsView,
                  Perm.accountsView,
                ]),
              ),
              link(
                'Opportunities',
                'Pipeline and stages',
                Icons.handshake_outlined,
                '/crm/pipeline',
                capabilities.hasAny(const [
                  Perm.opportunitiesView,
                  Perm.pipelineStagesView,
                ]),
              ),
              link(
                'Orders',
                'Orders, contracts and invoices',
                Icons.shopping_bag_outlined,
                '/orders',
                capabilities.has(Perm.ordersView),
              ),
              link(
                'Growth',
                'Contact triage, segments, sender profiles',
                Icons.trending_up_outlined,
                '/crm/growth',
                capabilities.hasGrowthAccess,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'RFQs, quotations, contracts, POs, suppliers',
          subtitle: 'Live B2B commerce for your businesses',
          child: Column(
            children: [
              link(
                'B2B commerce',
                'Directory, RFQs, quotations, contracts, '
                    'purchase orders and supplier relationships',
                Icons.handshake_outlined,
                '/my-business/b2b',
                capabilities.hasB2b,
              ),
              if (!capabilities.hasB2b)
                const NoticeBanner(
                  message:
                      'B2B commerce is available to customer '
                      'accounts with a registered business.',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommsTab extends ConsumerWidget {
  const _CommsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionCard(
          title: 'Communication center',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Internal notes stay internal. External messages '
                'are never sent without explicit authorization, '
                'and every message is labelled human or AI — AI '
                'drafts are never presented as human-sent.',
              ),
              SizedBox(height: 12),
              NoticeBanner(
                message:
                    'A unified inbox across email and social '
                    'channels is unavailable until official-API '
                    'channel connection lands (issues #53, #58). '
                    'Sender profiles are display identity only and '
                    'send nothing.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Live channels',
          child: Column(
            children: [
              if (capabilities.hasSupportInbox)
                ListTile(
                  minTileHeight: 56,
                  leading: const Icon(Icons.inbox_outlined),
                  title: const Text('Support inbox'),
                  subtitle: const Text('Customer conversations'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/support/inbox'),
                ),
              if (capabilities.hasGrowthAccess)
                ListTile(
                  minTileHeight: 56,
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Sender profiles'),
                  subtitle: const Text('Display identity only'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/crm/growth'),
                ),
              ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.support_agent_outlined),
                title: const Text('Support'),
                subtitle: const Text('Channels and contact form'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/support'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
