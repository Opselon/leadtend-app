import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';
import 'package:leadtend_app/features/crm_bi/presentation/controllers/bi_controller.dart';
import 'package:leadtend_app/features/crm_bi/presentation/widgets/bi_common.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Saved/shared dashboards tab. Private = owner-only,
/// workspace = shared with the workspace (server-enforced).
class BiDashboardsTab extends ConsumerWidget {
  const BiDashboardsTab({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final metrics = ref.read(biMetricsProvider).value ?? const <BiMetric>[];
    final nameController = TextEditingController();
    var visibility = 'private';
    final selected = <String>{};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Create dashboard'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: visibility,
                  decoration: const InputDecoration(labelText: 'Visibility'),
                  items: const [
                    DropdownMenuItem(
                      value: 'private',
                      child: Text('Private (only me)'),
                    ),
                    DropdownMenuItem(
                      value: 'workspace',
                      child: Text('Workspace (shared)'),
                    ),
                  ],
                  onChanged: (value) =>
                      setLocal(() => visibility = value ?? 'private'),
                ),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Metrics on this dashboard'),
                ),
                for (final metric in metrics)
                  CheckboxListTile(
                    dense: true,
                    title: Text(metric.label),
                    value: selected.contains(metric.key),
                    onChanged: (value) => setLocal(() {
                      if (value == true) {
                        selected.add(metric.key);
                      } else {
                        selected.remove(metric.key);
                      }
                    }),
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
    if (confirmed != true || !context.mounted) return;
    final result = await ref
        .read(biRepositoryProvider)
        .createDashboard(
          name: nameController.text.trim(),
          visibility: visibility,
          metricKeys: selected.toList(),
        );
    if (!context.mounted) return;
    if (result.isOk) {
      ref.invalidate(biDashboardsProvider);
      showSnack(context, 'Dashboard created.');
    } else {
      showSnack(context, result.failureOrNull!.message);
    }
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    BiDashboard item,
  ) async {
    final metrics = ref.read(biMetricsProvider).value ?? const <BiMetric>[];
    final nameController = TextEditingController(text: item.name);
    var visibility = item.visibility;
    final selected = item.metricKeys.toSet();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Edit dashboard'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: visibility,
                  decoration: const InputDecoration(labelText: 'Visibility'),
                  items: const [
                    DropdownMenuItem(
                      value: 'private',
                      child: Text('Private (only me)'),
                    ),
                    DropdownMenuItem(
                      value: 'workspace',
                      child: Text('Workspace (shared)'),
                    ),
                  ],
                  onChanged: (value) =>
                      setLocal(() => visibility = value ?? 'private'),
                ),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Metrics on this dashboard'),
                ),
                for (final metric in metrics)
                  CheckboxListTile(
                    dense: true,
                    title: Text(metric.label),
                    value: selected.contains(metric.key),
                    onChanged: (value) => setLocal(() {
                      if (value == true) {
                        selected.add(metric.key);
                      } else {
                        selected.remove(metric.key);
                      }
                    }),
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
    if (confirmed != true || !context.mounted) return;
    final name = nameController.text.trim();
    if (name.isEmpty) {
      showSnack(context, 'Name cannot be empty.');
      return;
    }
    // PATCH is COALESCE server-side: send only what changed. The
    // layout replaces wholesale when sent, so merge the stored
    // layout and override metric_keys; filters is never sent.
    final metricsChanged =
        selected.length != item.metricKeys.length ||
        !selected.containsAll(item.metricKeys);
    final result = await ref
        .read(biRepositoryProvider)
        .updateDashboard(
          item.id,
          name: name == item.name ? null : name,
          visibility: visibility == item.visibility ? null : visibility,
          layout: metricsChanged
              ? {...item.layout, 'metric_keys': selected.toList()}
              : null,
        );
    if (!context.mounted) return;
    if (result.isOk) {
      ref.invalidate(biDashboardsProvider);
      showSnack(context, 'Dashboard updated.');
    } else {
      showSnack(context, result.failureOrNull!.message);
    }
  }

  /// GET /bi/dashboards/{id} (kpi.view): fetch the fresh single
  /// dashboard on tap only — never on list render — and show
  /// exactly what the server returns (owner, layout metrics,
  /// filters, timestamps). A private dashboard of another user
  /// 404s server-side and that error is shown verbatim.
  Future<void> _view(
    BuildContext context,
    WidgetRef ref,
    BiDashboard item,
    bool canManage,
  ) async {
    final result = await ref.read(biRepositoryProvider).dashboard(item.id);
    if (!context.mounted) return;
    final dash = result.valueOrNull;
    if (dash == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    String row(String label, String value) => '$label: $value';
    final filters = dash.filters.entries
        .map((e) => '${e.key} = ${e.value}')
        .join(', ');
    final edit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(dash.name),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row(
                  'Visibility',
                  dash.visibility == 'workspace'
                      ? 'Workspace (shared)'
                      : 'Private (only me)',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                row(
                  'Metrics',
                  dash.metricKeys.isEmpty
                      ? 'None selected'
                      : dash.metricKeys.join(', '),
                ),
              ),
              const SizedBox(height: 8),
              Text(row('Filters', filters.isEmpty ? 'None' : filters)),
              const SizedBox(height: 8),
              Text(row('Owner', dash.ownerUserId ?? '—')),
              const SizedBox(height: 8),
              Text(row('Created', Fmt.dateTime(dash.createdAt))),
              const SizedBox(height: 8),
              Text(row('Updated', Fmt.dateTime(dash.updatedAt))),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Close'),
          ),
          if (canManage)
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Edit'),
            ),
        ],
      ),
    );
    if (edit == true && context.mounted) {
      await _edit(context, ref, dash);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref.watch(capabilitiesProvider).has(Perm.kpiManage);
    final dashboards = ref.watch(biDashboardsProvider);
    // Warm the catalog so the create dialog can offer metrics.
    ref.watch(biMetricsProvider);
    return SectionCard(
      title: 'Saved dashboards',
      subtitle:
          'Private dashboards are owner-only; workspace ones '
          'are shared',
      trailing: canManage
          ? FilledButton.icon(
              onPressed: () => _create(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Create'),
            )
          : null,
      child: dashboards.when(
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.dashboard_outlined,
                title: 'No dashboards yet',
                message:
                    'Create a private or workspace-shared dashboard '
                    'from the metric catalog.',
              )
            : Column(
                children: [
                  for (final item in items)
                    ListTile(
                      minTileHeight: 56,
                      leading: Icon(
                        item.visibility == 'workspace'
                            ? Icons.groups_outlined
                            : Icons.lock_outline,
                      ),
                      title: Text(item.name),
                      subtitle: Text(
                        '${Fmt.humanize(item.visibility)}'
                        '${item.metricKeys.isEmpty ? '' : ' · ${item.metricKeys.join(', ')}'}'
                        '${item.updatedAt == null ? '' : ' · updated ${Fmt.date(item.updatedAt)}'}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'View dashboard',
                            icon: const Icon(Icons.visibility_outlined),
                            onPressed: () =>
                                _view(context, ref, item, canManage),
                          ),
                          if (canManage)
                            IconButton(
                              tooltip: 'Edit dashboard',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _edit(context, ref, item),
                            ),
                          if (canManage)
                            IconButton(
                              tooltip: 'Delete dashboard',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                final ok = await confirmDialog(
                                  context,
                                  title: 'Delete dashboard?',
                                  message: '"${item.name}" will be removed.',
                                  confirmLabel: 'Delete',
                                );
                                if (!ok || !context.mounted) return;
                                final result = await ref
                                    .read(biRepositoryProvider)
                                    .deleteDashboard(item.id);
                                if (!context.mounted) return;
                                if (result.isOk) {
                                  ref.invalidate(biDashboardsProvider);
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
            biErrorState(error, () => ref.invalidate(biDashboardsProvider)),
      ),
    );
  }
}

/// Reports tab: definitions, manual run, run history (failures
/// carry their error), CSV/XLSX export via the share sheet, and
/// UTC cron scheduling (`next_run_at` from the server).
class BiReportsTab extends ConsumerWidget {
  const BiReportsTab({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final metrics = ref.read(biMetricsProvider).value ?? const <BiMetric>[];
    final nameController = TextEditingController();
    final cronController = TextEditingController();
    var format = 'csv';
    var visibility = 'private';
    var periodDays = 30;
    final selected = <String>{};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Create report'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: periodDays,
                  decoration: const InputDecoration(labelText: 'Period'),
                  items: const [
                    DropdownMenuItem(value: 7, child: Text('7 days')),
                    DropdownMenuItem(value: 30, child: Text('30 days')),
                    DropdownMenuItem(value: 90, child: Text('90 days')),
                  ],
                  onChanged: (value) =>
                      setLocal(() => periodDays = value ?? 30),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: format,
                  decoration: const InputDecoration(labelText: 'Format'),
                  items: const [
                    DropdownMenuItem(value: 'csv', child: Text('CSV')),
                    DropdownMenuItem(value: 'xlsx', child: Text('XLSX')),
                  ],
                  onChanged: (value) => setLocal(() => format = value ?? 'csv'),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: visibility,
                  decoration: const InputDecoration(labelText: 'Visibility'),
                  items: const [
                    DropdownMenuItem(
                      value: 'private',
                      child: Text('Private (only me)'),
                    ),
                    DropdownMenuItem(
                      value: 'workspace',
                      child: Text('Workspace (shared)'),
                    ),
                  ],
                  onChanged: (value) =>
                      setLocal(() => visibility = value ?? 'private'),
                ),
                TextField(
                  controller: cronController,
                  decoration: const InputDecoration(
                    labelText: 'Schedule cron (UTC, optional)',
                    hintText: '0 6 * * 1',
                  ),
                ),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Metrics'),
                ),
                for (final metric in metrics)
                  CheckboxListTile(
                    dense: true,
                    title: Text(metric.label),
                    value: selected.contains(metric.key),
                    onChanged: (value) => setLocal(() {
                      if (value == true) {
                        selected.add(metric.key);
                      } else {
                        selected.remove(metric.key);
                      }
                    }),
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
    if (confirmed != true || !context.mounted) return;
    if (selected.isEmpty) {
      showSnack(context, 'Pick at least one metric.');
      return;
    }
    final cron = cronController.text.trim();
    final result = await ref
        .read(biRepositoryProvider)
        .createReport(
          name: nameController.text.trim(),
          metricKeys: selected.toList(),
          periodDays: periodDays,
          format: format,
          scheduleCron: cron.isEmpty ? null : cron,
          visibility: visibility,
        );
    if (!context.mounted) return;
    if (result.isOk) {
      ref.invalidate(biReportsProvider);
      showSnack(context, 'Report created.');
    } else {
      showSnack(context, result.failureOrNull!.message);
    }
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, BiReport item) async {
    final metrics = ref.read(biMetricsProvider).value ?? const <BiMetric>[];
    final nameController = TextEditingController(text: item.name);
    final cronController = TextEditingController(text: item.scheduleCron ?? '');
    var format = item.format;
    var visibility = item.visibility;
    var periodDays = item.periodDays ?? 30;
    var isActive = item.isActive;
    final selected = item.metricKeys.toSet();
    final periodOptions = {7, 30, 90, periodDays}.toList()..sort();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Edit report'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: periodDays,
                  decoration: const InputDecoration(labelText: 'Period'),
                  items: [
                    for (final days in periodOptions)
                      DropdownMenuItem(value: days, child: Text('$days days')),
                  ],
                  onChanged: (value) =>
                      setLocal(() => periodDays = value ?? periodDays),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: format,
                  decoration: const InputDecoration(labelText: 'Format'),
                  items: const [
                    DropdownMenuItem(value: 'csv', child: Text('CSV')),
                    DropdownMenuItem(value: 'xlsx', child: Text('XLSX')),
                  ],
                  onChanged: (value) =>
                      setLocal(() => format = value ?? format),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: visibility,
                  decoration: const InputDecoration(labelText: 'Visibility'),
                  items: const [
                    DropdownMenuItem(
                      value: 'private',
                      child: Text('Private (only me)'),
                    ),
                    DropdownMenuItem(
                      value: 'workspace',
                      child: Text('Workspace (shared)'),
                    ),
                  ],
                  onChanged: (value) =>
                      setLocal(() => visibility = value ?? visibility),
                ),
                TextField(
                  controller: cronController,
                  decoration: const InputDecoration(
                    labelText: 'Schedule cron (UTC, optional)',
                    hintText: '0 6 * * 1',
                    helperText: 'Clear the field to remove the schedule',
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Active'),
                  subtitle: const Text(
                    'Inactive reports do not run on schedule',
                  ),
                  value: isActive,
                  onChanged: (value) => setLocal(() => isActive = value),
                ),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Metrics'),
                ),
                for (final metric in metrics)
                  CheckboxListTile(
                    dense: true,
                    title: Text(metric.label),
                    value: selected.contains(metric.key),
                    onChanged: (value) => setLocal(() {
                      if (value == true) {
                        selected.add(metric.key);
                      } else {
                        selected.remove(metric.key);
                      }
                    }),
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
    if (confirmed != true || !context.mounted) return;
    final name = nameController.text.trim();
    if (name.isEmpty) {
      showSnack(context, 'Name cannot be empty.');
      return;
    }
    if (selected.isEmpty) {
      showSnack(context, 'Pick at least one metric.');
      return;
    }
    // PATCH is COALESCE server-side: send only what changed. The
    // schedule is the one clearable field — emptying it sends the
    // server's explicit clear signal, not an omission.
    final cron = cronController.text.trim();
    final cronChanged = cron != (item.scheduleCron ?? '');
    final metricsChanged =
        selected.length != item.metricKeys.length ||
        !selected.containsAll(item.metricKeys);
    final result = await ref
        .read(biRepositoryProvider)
        .updateReport(
          item.id,
          name: name == item.name ? null : name,
          metricKeys: metricsChanged ? selected.toList() : null,
          periodDays: periodDays == item.periodDays ? null : periodDays,
          format: format == item.format ? null : format,
          scheduleCron: cronChanged && cron.isNotEmpty ? cron : null,
          clearSchedule: cronChanged && cron.isEmpty,
          visibility: visibility == item.visibility ? null : visibility,
          isActive: isActive == item.isActive ? null : isActive,
        );
    if (!context.mounted) return;
    if (result.isOk) {
      ref.invalidate(biReportsProvider);
      showSnack(context, 'Report updated.');
    } else {
      showSnack(context, result.failureOrNull!.message);
    }
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    BiReport report,
  ) async {
    final result = await ref
        .read(biRepositoryProvider)
        .exportReport(report.id, report.format);
    if (!context.mounted) return;
    final bytes = result.valueOrNull;
    if (bytes == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    final share = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(bytes),
            name: 'leadtend-report.${report.format}',
            mimeType: report.format == 'xlsx'
                ? 'application/vnd.openxmlformats-officedocument'
                      '.spreadsheetml.sheet'
                : 'text/csv',
          ),
        ],
        subject: report.name,
      ),
    );
    if (!context.mounted) return;
    if (share.status == ShareResultStatus.unavailable) {
      showSnack(
        context,
        'Sharing is not available on this device, so the export '
        'could not be handed to another app.',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref.watch(capabilitiesProvider).has(Perm.kpiManage);
    final reports = ref.watch(biReportsProvider);
    ref.watch(biMetricsProvider);
    return SectionCard(
      title: 'Reports',
      subtitle:
          'Scheduled runs execute server-side (UTC cron); '
          'failures are recorded, never hidden',
      trailing: canManage
          ? FilledButton.icon(
              onPressed: () => _create(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Create'),
            )
          : null,
      child: reports.when(
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.summarize_outlined,
                title: 'No reports yet',
                message:
                    'Create a report over catalog metrics, run it '
                    'now or schedule it with a UTC cron expression.',
              )
            : Column(
                children: [
                  for (final item in items)
                    _ReportTile(
                      report: item,
                      canManage: canManage,
                      onExport: () => _export(context, ref, item),
                      onEdit: () => _edit(context, ref, item),
                    ),
                ],
              ),
        loading: () => const LoadingState(),
        error: (error, _) =>
            biErrorState(error, () => ref.invalidate(biReportsProvider)),
      ),
    );
  }
}

class _ReportTile extends ConsumerStatefulWidget {
  const _ReportTile({
    required this.report,
    required this.canManage,
    required this.onExport,
    required this.onEdit,
  });
  final BiReport report;
  final bool canManage;
  final VoidCallback onExport;
  final VoidCallback onEdit;

  @override
  ConsumerState<_ReportTile> createState() => _ReportTileState();
}

class _ReportTileState extends ConsumerState<_ReportTile> {
  bool _showRuns = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    return Column(
      children: [
        ListTile(
          minTileHeight: 56,
          title: Text(report.name),
          subtitle: Text(
            '${report.metricKeys.join(', ')} · '
            '${report.periodDays ?? '—'}d · ${report.format}'
            '${report.scheduleCron == null ? '' : ' · cron ${report.scheduleCron} (UTC)'}'
            '${report.nextRunAt == null ? '' : ' · next ${Fmt.dateTime(report.nextRunAt)}'}'
            '${report.lastRunAt == null ? '' : ' · last ${Fmt.dateTime(report.lastRunAt)}'}'
            '${report.isActive ? '' : ' · inactive'}',
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Run now',
                icon: const Icon(Icons.play_arrow_outlined),
                onPressed: () async {
                  final result = await ref
                      .read(biRepositoryProvider)
                      .runReport(report.id);
                  if (!context.mounted) return;
                  if (result.isOk) {
                    ref.invalidate(biReportRunsProvider(report.id));
                    ref.invalidate(biReportsProvider);
                    showSnack(
                      context,
                      'Run ${result.valueOrNull!.status}'
                      '${result.valueOrNull!.rowCount == null ? '' : ' (${result.valueOrNull!.rowCount} rows)'}.',
                    );
                  } else {
                    showSnack(context, result.failureOrNull!.message);
                  }
                },
              ),
              IconButton(
                tooltip: 'Export ${report.format}',
                icon: const Icon(Icons.download_outlined),
                onPressed: widget.onExport,
              ),
              IconButton(
                tooltip: 'Run history',
                icon: Icon(
                  _showRuns ? Icons.expand_less : Icons.history_outlined,
                ),
                onPressed: () => setState(() => _showRuns = !_showRuns),
              ),
              if (widget.canManage)
                IconButton(
                  tooltip: 'Edit report',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: widget.onEdit,
                ),
              if (widget.canManage)
                IconButton(
                  tooltip: 'Delete report',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Delete report?',
                      message: '"${report.name}" will be removed.',
                      confirmLabel: 'Delete',
                    );
                    if (!ok || !context.mounted) return;
                    final result = await ref
                        .read(biRepositoryProvider)
                        .deleteReport(report.id);
                    if (!context.mounted) return;
                    if (result.isOk) {
                      ref.invalidate(biReportsProvider);
                    } else {
                      showSnack(context, result.failureOrNull!.message);
                    }
                  },
                ),
            ],
          ),
        ),
        if (_showRuns)
          ref
              .watch(biReportRunsProvider(report.id))
              .when(
                data: (runs) => runs.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('No runs yet.'),
                      )
                    : Column(
                        children: [
                          for (final run in runs)
                            ListTile(
                              dense: true,
                              title: Text(Fmt.humanize(run.status)),
                              subtitle: Text(
                                '${Fmt.dateTime(run.startedAt)}'
                                '${run.rowCount == null ? '' : ' · ${run.rowCount} rows'}'
                                '${run.error == null ? '' : ' · ${run.error}'}',
                              ),
                            ),
                        ],
                      ),
                loading: () => const LoadingState(),
                error: (error, _) => biErrorState(
                  error,
                  () => ref.invalidate(biReportRunsProvider(report.id)),
                ),
              ),
      ],
    );
  }
}
