import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/charts.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';
import 'package:leadtend_app/features/crm_bi/presentation/controllers/bi_controller.dart';
import 'package:leadtend_app/features/crm_bi/presentation/pages/bi_dashboards_reports.dart';
import 'package:leadtend_app/features/crm_bi/presentation/pages/bi_usage.dart';
import 'package:leadtend_app/features/crm_bi/presentation/widgets/bi_common.dart';
import 'package:material_ui/material_ui.dart';

/// BI hub (contract issue #58, backend PR #126): KPI engine,
/// saved/shared dashboards, scheduled reports and usage analytics
/// over real stored rows. Unavailable is never rendered as zero:
/// missing KPI values, insufficient-history forecasts and a
/// not-yet-deployed backend all say so explicitly.
class BiPage extends ConsumerStatefulWidget {
  const BiPage({super.key});

  @override
  ConsumerState<BiPage> createState() => _BiPageState();
}

class _BiPageState extends ConsumerState<BiPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canKpi = capabilities.has(Perm.kpiView);
    final canUsage = capabilities.has(Perm.usageView);
    final tabs = <(String, Widget)>[
      if (canKpi) ('KPIs', const _KpiTab()),
      if (canKpi) ('Dashboards', const BiDashboardsTab()),
      if (canKpi) ('Reports', const BiReportsTab()),
      if (canUsage) ('Usage', const BiUsageTab()),
    ];
    if (tabs.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: const [
          PageHeader(title: 'BI', subtitle: 'Dashboards, KPIs and usage'),
          PageBody(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: NoticeBanner(
                message:
                    'Unavailable for your role: BI needs the '
                    'kpi.view or usage.view permission.',
              ),
            ),
          ),
        ],
      );
    }
    final selected = _tab.clamp(0, tabs.length - 1);
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        const PageHeader(
          title: 'BI',
          subtitle: 'Dashboards, reports, KPIs and usage — real data only',
        ),
        PageBody(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    for (var i = 0; i < tabs.length; i++)
                      ButtonSegment(
                        value: i,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(tabs[i].$1, softWrap: false),
                        ),
                      ),
                  ],
                  selected: {selected},
                  onSelectionChanged: (value) =>
                      setState(() => _tab = value.first),
                ),
                const SizedBox(height: 16),
                tabs[selected].$2,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiTab extends ConsumerStatefulWidget {
  const _KpiTab();

  @override
  ConsumerState<_KpiTab> createState() => _KpiTabState();
}

class _KpiTabState extends ConsumerState<_KpiTab> {
  String? _metric;
  int _days = 30;

  Future<void> _createKpi(List<BiMetric> metrics) async {
    final nameController = TextEditingController();
    final keyController = TextEditingController();
    final targetController = TextEditingController();
    var numerator = metrics.first.key;
    String? denominator;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Create KPI'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                TextField(
                  controller: keyController,
                  decoration: const InputDecoration(
                    labelText: 'Key (lowercase, underscores)',
                  ),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: numerator,
                  decoration: const InputDecoration(labelText: 'Metric'),
                  items: [
                    for (final metric in metrics)
                      DropdownMenuItem(
                        value: metric.key,
                        child: Text(metric.label),
                      ),
                  ],
                  onChanged: (value) =>
                      setLocal(() => numerator = value ?? numerator),
                ),
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: denominator,
                  decoration: const InputDecoration(
                    labelText: 'Denominator (optional, % ratio)',
                  ),
                  items: [
                    const DropdownMenuItem(child: Text('None')),
                    for (final metric in metrics)
                      DropdownMenuItem(
                        value: metric.key,
                        child: Text(metric.label),
                      ),
                  ],
                  onChanged: (value) => setLocal(() => denominator = value),
                ),
                TextField(
                  controller: targetController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Target (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await ref
        .read(biRepositoryProvider)
        .createKpi(
          key: keyController.text.trim(),
          name: nameController.text.trim(),
          numerator: numerator,
          denominator: denominator,
          targetValue: double.tryParse(targetController.text.trim()),
          periodDays: _days,
        );
    if (!mounted) return;
    if (result.isOk) {
      ref.invalidate(kpiValuesProvider);
      showSnack(context, 'KPI created.');
    } else {
      showSnack(context, result.failureOrNull!.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canManage = capabilities.has(Perm.kpiManage);
    final values = ref.watch(kpiValuesProvider);
    final metrics = ref.watch(biMetricsProvider);
    final library = ref.watch(kpiLibraryProvider);
    // One honest banner for the whole tab when the backend is not
    // deployed / not permitted, instead of repeating it per section.
    final tabError = values.error;
    if (tabError is NotFoundFailure || tabError is ForbiddenFailure) {
      return SectionCard(
        title: 'KPIs',
        child: biErrorState(tabError!, () => ref.invalidate(kpiValuesProvider)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'KPI values',
          subtitle: 'Actuals from stored rows; missing is never zero',
          trailing: canManage
              ? metrics.maybeWhen(
                  data: (items) => items.isEmpty
                      ? null
                      : FilledButton.icon(
                          onPressed: () => _createKpi(items),
                          icon: const Icon(Icons.add),
                          label: const Text('Create KPI'),
                        ),
                  orElse: () => null,
                )
              : null,
          child: values.when(
            data: (items) => items.isEmpty
                ? const EmptyState(
                    icon: Icons.speed_outlined,
                    title: 'No KPIs yet',
                    message:
                        'Create a KPI from the metric catalog or '
                        'instantiate a library template below.',
                  )
                : Column(
                    children: [
                      for (final item in items)
                        ListTile(
                          minTileHeight: 56,
                          title: Text(item.definition.name),
                          subtitle: Text(
                            item.isMissing
                                ? 'Unavailable — source data missing '
                                      'for this period'
                                : '${formatDelta(item.deltaPct)} · '
                                      '${Fmt.humanize(item.targetStatus)}'
                                      '${item.definition.targetValue == null ? '' : ' · target ${formatKpiValue(item.definition.targetValue, item.definition.unit)}'}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatKpiValue(
                                  item.value,
                                  item.definition.unit,
                                ),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (canManage)
                                IconButton(
                                  tooltip: 'Delete KPI',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () async {
                                    final ok = await confirmDialog(
                                      context,
                                      title: 'Delete KPI?',
                                      message:
                                          '"${item.definition.name}" '
                                          'will be removed.',
                                      confirmLabel: 'Delete',
                                    );
                                    if (!ok || !context.mounted) return;
                                    final result = await ref
                                        .read(biRepositoryProvider)
                                        .deleteKpi(item.definition.id);
                                    if (!context.mounted) return;
                                    if (result.isOk) {
                                      ref.invalidate(kpiValuesProvider);
                                    } else {
                                      showSnack(
                                        context,
                                        result.failureOrNull!.message,
                                      );
                                    }
                                  },
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
            loading: () => const LoadingState(),
            error: (error, _) =>
                biErrorState(error, () => ref.invalidate(kpiValuesProvider)),
          ),
        ),
        const SizedBox(height: 16),
        metrics.when(
          data: (items) {
            final dayMetrics = items.where((m) => m.hasDayDimension).toList();
            if (dayMetrics.isEmpty) return const SizedBox.shrink();
            final metric = _metric ?? dayMetrics.first.key;
            final series = ref.watch(
              biSeriesProvider((metric: metric, days: _days)),
            );
            final forecast = ref.watch(
              biForecastProvider((metric: metric, days: _days, horizon: 7)),
            );
            return SectionCard(
              title: 'Time series & forecast',
              subtitle:
                  'UTC daily series; forecast is labelled, '
                  'never an actual',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DropdownButton<String>(
                        value: metric,
                        items: [
                          for (final item in dayMetrics)
                            DropdownMenuItem(
                              value: item.key,
                              child: Text(item.label),
                            ),
                        ],
                        onChanged: (value) => setState(() => _metric = value),
                      ),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 7, label: Text('7d')),
                          ButtonSegment(value: 30, label: Text('30d')),
                          ButtonSegment(value: 90, label: Text('90d')),
                        ],
                        selected: {_days},
                        onSelectionChanged: (value) =>
                            setState(() => _days = value.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  series.when(
                    data: (data) => data.points.isEmpty
                        ? const Text('No daily points in this window.')
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Total ${Fmt.compact(data.total)} over '
                                '${data.windowDays ?? _days} days',
                              ),
                              const SizedBox(height: 8),
                              RankedBars(
                                slices: [
                                  for (final point in data.points)
                                    ChartSlice(
                                      label: point.day,
                                      value: point.value,
                                    ),
                                ],
                              ),
                            ],
                          ),
                    loading: () => const LoadingState(),
                    error: (error, _) => biErrorState(
                      error,
                      () => ref.invalidate(
                        biSeriesProvider((metric: metric, days: _days)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  forecast.when(
                    data: (data) => !data.available
                        ? NoticeBanner(
                            message:
                                'Forecast unavailable: insufficient '
                                'history (${data.historyDays ?? 0} days, '
                                '${data.pointsUsed ?? 0} points). '
                                'No projection is shown instead of '
                                'inventing one.',
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Forecast (7 days, ${data.method ?? ''}, '
                                'confidence ${data.confidence ?? '—'}'
                                '${data.rSquared == null ? '' : ', R² ${data.rSquared!.toStringAsFixed(2)}'})',
                              ),
                              for (final point in data.forecast)
                                ListTile(
                                  minTileHeight: 48,
                                  title: Text(point.day),
                                  trailing: Text(
                                    point.value.toStringAsFixed(1),
                                  ),
                                ),
                              for (final assumption in data.assumptions)
                                Text('• $assumption'),
                            ],
                          ),
                    loading: () => const LoadingState(),
                    error: (error, _) => biErrorState(
                      error,
                      () => ref.invalidate(
                        biForecastProvider((
                          metric: metric,
                          days: _days,
                          horizon: 7,
                        )),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
          loading: () =>
              const SectionCard(title: 'Metric catalog', child: LoadingState()),
          error: (error, _) => SectionCard(
            title: 'Metric catalog',
            child: biErrorState(error, () => ref.invalidate(biMetricsProvider)),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'KPI library',
          subtitle: 'Templates from the metric catalog',
          child: library.when(
            data: (items) => items.isEmpty
                ? const Text('No library templates.')
                : Column(
                    children: [
                      for (final item in items)
                        ListTile(
                          minTileHeight: 56,
                          title: Text(item.name),
                          subtitle: Text(
                            item.isAvailable
                                ? (item.description ?? item.key)
                                : 'Unavailable: ${item.unavailableReason}',
                          ),
                          trailing: canManage && item.isAvailable
                              ? FilledButton(
                                  onPressed: () async {
                                    final result = await ref
                                        .read(biRepositoryProvider)
                                        .instantiateLibraryKpi(item.key);
                                    if (!context.mounted) return;
                                    if (result.isOk) {
                                      ref.invalidate(kpiValuesProvider);
                                      showSnack(context, 'KPI added.');
                                    } else {
                                      showSnack(
                                        context,
                                        result.failureOrNull!.message,
                                      );
                                    }
                                  },
                                  child: const Text('Add'),
                                )
                              : null,
                        ),
                    ],
                  ),
            loading: () => const LoadingState(),
            error: (error, _) =>
                biErrorState(error, () => ref.invalidate(kpiLibraryProvider)),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Metric catalog',
          subtitle: 'Stable metric IDs and their source of truth',
          child: metrics.when(
            data: (items) => Column(
              children: [
                for (final item in items)
                  ListTile(
                    minTileHeight: 56,
                    title: Text(item.label),
                    subtitle: Text(
                      '${item.key} · ${item.kind ?? ''} · '
                      '${item.calculation ?? ''}\n'
                      'Source: ${item.source ?? '—'}',
                    ),
                    isThreeLine: true,
                  ),
              ],
            ),
            loading: () => const LoadingState(),
            error: (error, _) =>
                biErrorState(error, () => ref.invalidate(biMetricsProvider)),
          ),
        ),
      ],
    );
  }
}
