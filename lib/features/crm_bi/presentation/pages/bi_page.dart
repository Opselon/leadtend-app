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
                // Four segment labels overflow a narrow phone at
                // large text (and shrinking them with FittedBox
                // defeats the text size); narrow widths get
                // wrapping choice chips instead, like the AI page.
                if (MediaQuery.sizeOf(context).width < 640)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < tabs.length; i++)
                        ChoiceChip(
                          label: Text(tabs[i].$1),
                          selected: selected == i,
                          onSelected: (_) => setState(() => _tab = i),
                        ),
                    ],
                  )
                else
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      for (var i = 0; i < tabs.length; i++)
                        ButtonSegment(value: i, label: Text(tabs[i].$1)),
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
      ref.invalidate(kpiDefinitionsProvider);
      showSnack(context, 'KPI created.');
    } else {
      showSnack(context, result.failureOrNull!.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canManage = capabilities.has(Perm.kpiManage);
    final canView = capabilities.has(Perm.kpiView);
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
    final definitions = ref.watch(kpiDefinitionsProvider);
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
                        _KpiTile(
                          item: item,
                          canManage: canManage,
                          canView: canView,
                          metrics: metrics.value ?? const <BiMetric>[],
                        ),
                    ],
                  ),
            loading: () => const LoadingState(),
            error: (error, _) =>
                biErrorState(error, () => ref.invalidate(kpiValuesProvider)),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'All KPI definitions',
          subtitle:
              'Active and inactive, ordered by key. Inactive KPIs '
              'leave the values list above but stay manageable here',
          child: definitions.when(
            data: (list) => list.items.isEmpty
                ? const EmptyState(
                    icon: Icons.speed_outlined,
                    title: 'No KPI definitions',
                    message:
                        'Definitions you create or instantiate '
                        'from the library will appear here, '
                        'including inactive ones.',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (list.total > list.items.length)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Showing ${list.items.length} of '
                            '${list.total} definitions',
                          ),
                        ),
                      for (final def in list.items)
                        _KpiDefinitionTile(
                          def: def,
                          canManage: canManage,
                          metrics: metrics.value ?? const <BiMetric>[],
                        ),
                    ],
                  ),
            loading: () => const LoadingState(),
            error: (error, _) => biErrorState(
              error,
              () => ref.invalidate(kpiDefinitionsProvider),
            ),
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
                  // A long metric label gives the dropdown an
                  // intrinsic width wider than a narrow phone at
                  // large text; expand it to the card width and
                  // put the range selector on its own row.
                  DropdownButton<String>(
                    value: metric,
                    isExpanded: true,
                    items: [
                      for (final item in dayMetrics)
                        DropdownMenuItem(
                          value: item.key,
                          child: Text(item.label),
                        ),
                    ],
                    onChanged: (value) => setState(() => _metric = value),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 7, label: Text('7d')),
                        ButtonSegment(value: 30, label: Text('30d')),
                        ButtonSegment(value: 90, label: Text('90d')),
                      ],
                      selected: {_days},
                      onSelectionChanged: (value) =>
                          setState(() => _days = value.first),
                    ),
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
                                      ref.invalidate(kpiDefinitionsProvider);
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

/// Shared KPI edit dialog (kpi.manage): used from the values
/// list and from the all-definitions list, so an inactive KPI
/// can be edited/re-activated exactly like an active one.
/// Returns true only after the server confirms the PATCH.
Future<bool> _editKpi(
  BuildContext context,
  WidgetRef ref,
  KpiDefinition def,
  List<BiMetric> metrics,
) async {
  final nameController = TextEditingController(text: def.name);
  final descriptionController = TextEditingController(
    text: def.description ?? '',
  );
  final unitController = TextEditingController(text: def.unit);
  final targetController = TextEditingController(
    text: def.targetValue?.toString() ?? '',
  );
  final warningController = TextEditingController(
    text: def.warningThreshold?.toString() ?? '',
  );
  final periodController = TextEditingController(
    text: (def.periodDays ?? 30).toString(),
  );
  final originalScale = def.scale ?? 1.0;
  final scaleController = TextEditingController(text: originalScale.toString());
  var numerator = def.numerator ?? (metrics.isEmpty ? '' : metrics.first.key);
  String? denominator = def.denominator;
  var direction = def.direction ?? 'higher_better';
  var isActive = def.isActive;
  final metricKeys = {for (final m in metrics) m.key};
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Edit KPI'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              TextField(
                controller: descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: numerator,
                decoration: const InputDecoration(labelText: 'Metric'),
                items: [
                  if (!metricKeys.contains(numerator) && numerator.isNotEmpty)
                    DropdownMenuItem(value: numerator, child: Text(numerator)),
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
                  if (denominator != null && !metricKeys.contains(denominator))
                    DropdownMenuItem<String?>(
                      value: denominator,
                      child: Text(denominator ?? ''),
                    ),
                  for (final metric in metrics)
                    DropdownMenuItem(
                      value: metric.key,
                      child: Text(metric.label),
                    ),
                ],
                onChanged: (value) => setLocal(() => denominator = value),
              ),
              TextField(
                controller: scaleController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Formula scale (100 for %)',
                ),
              ),
              TextField(
                controller: unitController,
                decoration: const InputDecoration(labelText: 'Unit (optional)'),
              ),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: direction,
                decoration: const InputDecoration(labelText: 'Direction'),
                items: const [
                  DropdownMenuItem(
                    value: 'higher_better',
                    child: Text('Higher is better'),
                  ),
                  DropdownMenuItem(
                    value: 'lower_better',
                    child: Text('Lower is better'),
                  ),
                ],
                onChanged: (value) =>
                    setLocal(() => direction = value ?? direction),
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
              TextField(
                controller: warningController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Warning threshold (optional)',
                ),
              ),
              TextField(
                controller: periodController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Period (days)'),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Active'),
                subtitle: const Text('Inactive KPIs leave the values list'),
                value: isActive,
                onChanged: (value) => setLocal(() => isActive = value),
              ),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'A target or warning threshold, once set, '
                  'cannot be cleared — the server keeps the '
                  'stored value when the field is omitted.',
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
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  final name = nameController.text.trim();
  if (name.isEmpty) {
    showSnack(context, 'Name cannot be empty.');
    return false;
  }
  final periodDays = int.tryParse(periodController.text.trim());
  if (periodDays == null || periodDays < 1 || periodDays > 366) {
    showSnack(context, 'Period must be 1–366 days.');
    return false;
  }
  double? parseOptional(String text) =>
      text.trim().isEmpty ? null : double.tryParse(text.trim());
  final targetText = targetController.text.trim();
  final warningText = warningController.text.trim();
  final target = parseOptional(targetText);
  final warning = parseOptional(warningText);
  if ((targetText.isNotEmpty && target == null) ||
      (warningText.isNotEmpty && warning == null)) {
    showSnack(context, 'Target and warning must be numbers.');
    return false;
  }
  if ((targetText.isEmpty && def.targetValue != null) ||
      (warningText.isEmpty && def.warningThreshold != null)) {
    showSnack(
      context,
      'Target/warning cannot be cleared once set; '
      'enter a new value instead.',
    );
    return false;
  }
  final scale = double.tryParse(scaleController.text.trim());
  if (scale == null || !scale.isFinite || scale == 0) {
    showSnack(context, 'Scale must be a non-zero number.');
    return false;
  }
  // PATCH is COALESCE server-side: send only what changed. The
  // formula replaces wholesale when sent, so it carries the
  // full numerator/denominator/scale; omitting denominator
  // inside it is how a denominator is removed.
  final formulaChanged =
      numerator != (def.numerator ?? '') ||
      denominator != def.denominator ||
      scale != originalScale;
  final description = descriptionController.text.trim();
  final unit = unitController.text.trim();
  final result = await ref
      .read(biRepositoryProvider)
      .updateKpi(
        def.id,
        name: name == def.name ? null : name,
        description: description == (def.description ?? '')
            ? null
            : description,
        formula: formulaChanged
            ? {
                'numerator': numerator,
                'denominator': ?denominator,
                'scale': scale,
              }
            : null,
        unit: unit == def.unit ? null : unit,
        direction: direction == (def.direction ?? 'higher_better')
            ? null
            : direction,
        targetValue: target == def.targetValue ? null : target,
        warningThreshold: warning == def.warningThreshold ? null : warning,
        periodDays: periodDays == def.periodDays ? null : periodDays,
        isActive: isActive == def.isActive ? null : isActive,
      );
  if (!context.mounted) return false;
  if (result.isOk) {
    ref.invalidate(kpiValuesProvider);
    ref.invalidate(kpiDefinitionsProvider);
    ref.invalidate(kpiHistoryProvider(def.id));
    showSnack(context, 'KPI updated.');
    return true;
  }
  showSnack(context, result.failureOrNull!.message);
  return false;
}

/// One KPI definition + current value, with edit (kpi.manage),
/// delete (kpi.manage) and snapshot history (kpi.view). History
/// is fetched only when expanded — never on list render, and
/// never without kpi.view.
class _KpiTile extends ConsumerStatefulWidget {
  const _KpiTile({
    required this.item,
    required this.canManage,
    required this.canView,
    required this.metrics,
  });
  final KpiValue item;
  final bool canManage;
  final bool canView;
  final List<BiMetric> metrics;

  @override
  ConsumerState<_KpiTile> createState() => _KpiTileState();
}

class _KpiTileState extends ConsumerState<_KpiTile> {
  bool _showHistory = false;

  Future<void> _edit() =>
      _editKpi(context, ref, widget.item.definition, widget.metrics);

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final def = item.definition;
    // Plain row that grows with content: a ListTile trailing slot
    // (value + three icon buttons) consumes the whole tile width
    // at large text sizes.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(def.name, style: Theme.of(context).textTheme.titleSmall),
              Text(
                item.isMissing
                    ? 'Unavailable — source data missing for this period'
                    : '${formatDelta(item.deltaPct)} · '
                          '${Fmt.humanize(item.targetStatus)}'
                          '${def.targetValue == null ? '' : ' · target ${formatKpiValue(def.targetValue, def.unit)}'}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    formatKpiValue(item.value, def.unit),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (widget.canView)
                    IconButton(
                      tooltip: 'KPI history',
                      icon: Icon(
                        _showHistory
                            ? Icons.expand_less
                            : Icons.history_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _showHistory = !_showHistory),
                    ),
                  if (widget.canManage)
                    IconButton(
                      tooltip: 'Edit KPI',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: _edit,
                    ),
                  if (widget.canManage)
                    IconButton(
                      tooltip: 'Delete KPI',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await confirmDialog(
                          context,
                          title: 'Delete KPI?',
                          message: '"${def.name}" will be removed.',
                          confirmLabel: 'Delete',
                        );
                        if (!ok || !context.mounted) return;
                        final result = await ref
                            .read(biRepositoryProvider)
                            .deleteKpi(def.id);
                        if (!context.mounted) return;
                        if (result.isOk) {
                          ref.invalidate(kpiValuesProvider);
                          ref.invalidate(kpiDefinitionsProvider);
                        } else {
                          showSnack(context, result.failureOrNull!.message);
                        }
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        if (_showHistory && widget.canView)
          ref
              .watch(kpiHistoryProvider(def.id))
              .when(
                data: (history) => history.items.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'No snapshots yet — history accumulates '
                          'from real computations when KPI values '
                          'are calculated.',
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: Text(
                              history.total > history.items.length
                                  ? 'Snapshot history (newest first) — '
                                        'showing latest '
                                        '${history.items.length} of '
                                        '${history.total}'
                                  : 'Snapshot history (newest first)',
                            ),
                          ),
                          for (final snap in history.items)
                            ListTile(
                              dense: true,
                              title: Text(
                                '${Fmt.date(snap.periodStart)} – '
                                '${Fmt.date(snap.periodEnd)}',
                              ),
                              subtitle: Text(
                                '${Fmt.humanize(snap.dataStatus)}'
                                '${snap.sampleSize == null ? '' : ' · sample ${snap.sampleSize}'}'
                                '${snap.computedAt == null ? '' : ' · computed ${Fmt.dateTime(snap.computedAt)}'}',
                              ),
                              trailing: Text(
                                snap.isMissing
                                    ? 'Unavailable'
                                    : formatKpiValue(snap.value, def.unit),
                              ),
                            ),
                        ],
                      ),
                loading: () => const LoadingState(),
                error: (error, _) => biErrorState(
                  error,
                  () => ref.invalidate(kpiHistoryProvider(def.id)),
                ),
              ),
      ],
    );
  }
}

/// One row of GET /kpis: every definition, active or inactive.
/// Inactive rows are the point of the section — values are
/// active-only server-side, so without this list a deactivated
/// KPI could never be seen or re-activated in-app. Mutation
/// controls render only with kpi.manage; re-activate/edit/delete
/// all go through the existing PATCH/DELETE and refresh only
/// after the server confirms.
class _KpiDefinitionTile extends ConsumerWidget {
  const _KpiDefinitionTile({
    required this.def,
    required this.canManage,
    required this.metrics,
  });
  final KpiDefinition def;
  final bool canManage;
  final List<BiMetric> metrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formula = def.denominator == null
        ? (def.numerator ?? '')
        : '${def.numerator} / ${def.denominator}';
    // Plain row that grows with content, like the KPI value row
    // above: ListTile trailing buttons squeeze the title at
    // large text sizes.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                def.isActive
                    ? Icons.speed_outlined
                    : Icons.pause_circle_outline,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  def.name,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
          Text(
            '${def.isActive ? 'Active' : 'Inactive'} · ${def.key}'
            '${formula.isEmpty ? '' : ' · $formula'}'
            '${def.periodDays == null ? '' : ' · ${def.periodDays}d'}'
            '${def.targetValue == null ? '' : ' · target ${formatKpiValue(def.targetValue, def.unit)}'}'
            '${def.updatedAt == null ? '' : ' · updated ${Fmt.date(def.updatedAt)}'}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (canManage)
            Wrap(
              children: [
                if (!def.isActive)
                  IconButton(
                    tooltip: 'Re-activate KPI',
                    icon: const Icon(Icons.play_arrow_outlined),
                    onPressed: () async {
                      final result = await ref
                          .read(biRepositoryProvider)
                          .updateKpi(def.id, isActive: true);
                      if (!context.mounted) return;
                      if (result.isOk) {
                        ref.invalidate(kpiDefinitionsProvider);
                        ref.invalidate(kpiValuesProvider);
                        showSnack(context, 'KPI re-activated.');
                      } else {
                        showSnack(context, result.failureOrNull!.message);
                      }
                    },
                  ),
                IconButton(
                  tooltip: 'Edit KPI definition',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editKpi(context, ref, def, metrics),
                ),
                IconButton(
                  tooltip: 'Delete KPI definition',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Delete KPI?',
                      message: '"${def.name}" will be removed.',
                      confirmLabel: 'Delete',
                    );
                    if (!ok || !context.mounted) return;
                    final result = await ref
                        .read(biRepositoryProvider)
                        .deleteKpi(def.id);
                    if (!context.mounted) return;
                    if (result.isOk) {
                      ref.invalidate(kpiDefinitionsProvider);
                      ref.invalidate(kpiValuesProvider);
                    } else {
                      showSnack(context, result.failureOrNull!.message);
                    }
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }
}
