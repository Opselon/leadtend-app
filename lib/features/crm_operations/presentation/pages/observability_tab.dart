// Observability tab for the staff operations hub: SLO windows,
// rolling error budget, RED rows, gauges and alert history.
//
// Reason: platform staff need the backend's error-budget view in
// the app, beside the other platform-admin operations surfaces.
// Dependencies: operations controller provider
// (observabilitySummaryProvider), design-system cards/states,
// Fmt formatting. Rendered only with `observability.view` (the
// caller gates; the handler additionally requires the platform
// workspace server-side, and its refusal surfaces verbatim).
// Live-only, never cached; a window with no data shows "No data",
// never a faked 100%.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:material_ui/material_ui.dart';

class ObservabilityTab extends ConsumerWidget {
  const ObservabilityTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(observabilitySummaryProvider)
        .when(
          data: (summary) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(observabilitySummaryProvider),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [PageBody(child: _ObservabilityView(summary: summary))],
            ),
          ),
          loading: () => const LoadingState(label: 'Loading observability…'),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(observabilitySummaryProvider),
          ),
        );
  }
}

class _ObservabilityView extends StatelessWidget {
  const _ObservabilityView({required this.summary});
  final ObservabilitySummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Service level & error budget',
          icon: Icons.monitor_heart_outlined,
          subtitle:
              'SLO target ${Fmt.percent(summary.sloTargetPercent)} · '
              'rolling 30-day budget',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DetailRows(
                rows: [
                  ('Budget requests (30d)', '${summary.budgetRequests}'),
                  ('Budget errors (30d)', '${summary.budgetErrors}'),
                  (
                    'Allowed errors',
                    summary.budgetAllowedErrors.toStringAsFixed(1),
                  ),
                  (
                    'Budget consumed',
                    Fmt.percent(summary.budgetConsumedPercent),
                  ),
                  (
                    'Budget remaining',
                    Fmt.percent(summary.budgetRemainingPercent),
                  ),
                  ('In flight now', '${summary.inFlight}'),
                  ('Rate-limited total', '${summary.rateLimitedTotal}'),
                ],
              ),
              const SizedBox(height: 12),
              for (final window in summary.windows)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text('Last ${window.window}'),
                  subtitle: Text(
                    window.availabilityPercent == null
                        ? 'No data in this window · ${window.requests} '
                              'requests · ${window.errors} errors'
                        : '${Fmt.percent(window.availabilityPercent)} '
                              'available · ${window.requests} requests · '
                              '${window.errors} errors'
                              '${window.burnRate == null ? '' : ' · burn '
                                        '${window.burnRate!.toStringAsFixed(2)}×'}'
                              '${window.avgMs == null ? '' : ' · avg '
                                        '${window.avgMs!.toStringAsFixed(0)} ms'}',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Alerting',
          icon: Icons.notifications_active_outlined,
          subtitle:
              '${summary.firingAlerts} firing of '
              '${summary.alerts.length} recent alerts',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DetailRows(
                rows: [
                  (
                    'Evaluator',
                    summary.evaluatorEnabled ? 'Enabled' : 'Disabled',
                  ),
                  (
                    'Alert email',
                    summary.alertEmailConfigured
                        ? 'Configured'
                        : 'Not configured',
                  ),
                  (
                    'Alert webhook',
                    summary.alertWebhookConfigured
                        ? 'Configured'
                        : 'Not configured',
                  ),
                  (
                    'SMTP',
                    summary.smtpConfigured ? 'Configured' : 'Not configured',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (summary.alerts.isEmpty)
                const EmptyState(
                  compact: true,
                  icon: Icons.check_circle_outline,
                  title: 'No alerts recorded',
                  message:
                      'The server has no alert history to show. '
                      'Channel state above is exactly as configured.',
                )
              else
                for (final alert in summary.alerts)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      alert.isResolved
                          ? Icons.check_circle_outline
                          : Icons.warning_amber_outlined,
                      color: alert.isResolved
                          ? null
                          : Theme.of(context).colorScheme.error,
                    ),
                    title: Text(alert.title),
                    subtitle: Text(
                      '${Fmt.humanize(alert.severity)} · '
                      '${Fmt.humanize(alert.status)} · ${alert.detail}'
                      '${alert.firstSeenAt == null ? '' : ' · first seen '
                                '${Fmt.dateTime(alert.firstSeenAt)}'}'
                      '${alert.resolvedAt == null ? '' : ' · resolved '
                                '${Fmt.dateTime(alert.resolvedAt)}'}',
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _RedSection(title: 'Routes', rows: summary.routes),
        const SizedBox(height: 16),
        _RedSection(title: 'Workers', rows: summary.workers),
        const SizedBox(height: 16),
        _RedSection(title: 'Providers', rows: summary.providers),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Gauges',
          icon: Icons.speed_outlined,
          subtitle: 'Queue, pool and burn gauges from the server',
          child: summary.gauges.isEmpty
              ? const Text('The server reports no gauges right now.')
              : DetailRows(
                  rows: [
                    for (final gauge in summary.gauges)
                      (gauge.name, _gaugeValue(gauge.value)),
                  ],
                ),
        ),
      ],
    );
  }

  static String _gaugeValue(double value) =>
      value % 1 == 0 ? '${value.toInt()}' : value.toStringAsFixed(2);
}

class _RedSection extends StatelessWidget {
  const _RedSection({required this.title, required this.rows});
  final String title;
  final List<RedMetricRow> rows;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      icon: Icons.insights_outlined,
      subtitle: 'Rate, errors and duration since server start',
      child: rows.isEmpty
          ? Text('No $title traffic recorded yet.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final row in rows)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(row.name),
                    subtitle: Text(
                      '${row.total} total · ${row.errors} errors '
                      '(${Fmt.percent(row.errorPercent)}) · avg '
                      '${row.avgMs.toStringAsFixed(0)} ms · p95 '
                      '${row.p95Ms} ms',
                    ),
                  ),
              ],
            ),
    );
  }
}
