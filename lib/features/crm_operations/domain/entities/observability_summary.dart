// Platform observability summary: SLO windows, error budget,
// RED (rate/errors/duration) rows, gauges and alert history.
//
// Reason: operations staff need the same error-budget view the
// backend computes, without leaving the app; it sits beside the
// other platform-admin operations surfaces. Dependencies: none
// (pure Dart domain); shapes verified against the backend handler
// (`observability/handler.rs`) and the OpenAPI contract
// (`ObservabilitySummary`). The read needs `observability.view`
// AND the platform workspace, both enforced server-side; no
// step-up (reads never step up). Live-only, never cached. A null
// availability/burn/average means the window has no data — the
// server never fakes 100%, and neither does the client.

/// One SLO window (`1h`, `6h`, `24h`, `30d` as sent).
final class SloWindow {
  const SloWindow({
    required this.window,
    required this.requests,
    required this.errors,
    this.availabilityPercent,
    this.burnRate,
    this.avgMs,
  });

  final String window;
  final int requests;
  final int errors;

  /// Null when the window has no data.
  final double? availabilityPercent;
  final double? burnRate;
  final double? avgMs;
}

/// One RED row: a route, worker or provider with its request
/// total, error count/share and latency figures.
final class RedMetricRow {
  const RedMetricRow({
    required this.name,
    required this.total,
    required this.errors,
    required this.errorPercent,
    required this.avgMs,
    required this.p95Ms,
  });

  final String name;
  final int total;
  final int errors;
  final double errorPercent;
  final double avgMs;
  final int p95Ms;
}

/// One named gauge (queue depth/age, pool, burn) as rendered on
/// the server's metrics endpoint.
final class MetricGauge {
  const MetricGauge({required this.name, required this.value});
  final String name;
  final double value;
}

/// One alert-history row (server caps the list at the latest 50).
final class PlatformAlert {
  const PlatformAlert({
    required this.id,
    required this.kind,
    required this.severity,
    required this.title,
    required this.detail,
    required this.measured,
    required this.status,
    this.firstSeenAt,
    this.lastSeenAt,
    this.resolvedAt,
  });

  final String id;
  final String kind;
  final String severity;
  final String title;
  final String detail;
  final double measured;
  final String status;
  final DateTime? firstSeenAt;
  final DateTime? lastSeenAt;
  final DateTime? resolvedAt;

  bool get isResolved => resolvedAt != null || status == 'resolved';
}

/// The full observability summary. Budget figures are the rolling
/// 30-day error budget; the `*Configured` flags and
/// [evaluatorEnabled] are honest server configuration state.
final class ObservabilitySummary {
  const ObservabilitySummary({
    required this.sloTargetPercent,
    required this.windows,
    required this.budgetRequests,
    required this.budgetErrors,
    required this.budgetAllowedErrors,
    required this.budgetConsumedPercent,
    required this.budgetRemainingPercent,
    required this.routes,
    required this.workers,
    required this.providers,
    required this.gauges,
    required this.inFlight,
    required this.rateLimitedTotal,
    required this.alerts,
    required this.alertEmailConfigured,
    required this.alertWebhookConfigured,
    required this.smtpConfigured,
    required this.evaluatorEnabled,
  });

  final double sloTargetPercent;
  final List<SloWindow> windows;
  final int budgetRequests;
  final int budgetErrors;
  final double budgetAllowedErrors;
  final double budgetConsumedPercent;
  final double budgetRemainingPercent;
  final List<RedMetricRow> routes;
  final List<RedMetricRow> workers;
  final List<RedMetricRow> providers;
  final List<MetricGauge> gauges;
  final int inFlight;
  final int rateLimitedTotal;
  final List<PlatformAlert> alerts;
  final bool alertEmailConfigured;
  final bool alertWebhookConfigured;
  final bool smtpConfigured;
  final bool evaluatorEnabled;

  int get firingAlerts => alerts.where((a) => !a.isResolved).length;
}
