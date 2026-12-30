import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';

/// BI/KPI/usage port. Reads need `kpi.view` (usage: `usage.view`);
/// writes need `kpi.manage`. The backend enforces RBAC + workspace
/// isolation; this client only renders what it is given.
abstract interface class BiRepository {
  Future<Result<List<BiMetric>>> metrics();
  Future<Result<List<KpiValue>>> kpiValues();

  /// GET /kpis (kpi.view): all definitions incl. inactive
  /// (values are active-only server-side).
  Future<Result<KpiDefinitionList>> kpiDefinitions();
  Future<Result<List<KpiLibraryItem>>> library();
  Future<Result<KpiDefinition>> instantiateLibraryKpi(String key);
  Future<Result<KpiDefinition>> createKpi({
    required String key,
    required String name,
    required String numerator,
    String? denominator,
    double? targetValue,
    int? periodDays,
  });
  Future<Result<void>> deleteKpi(String id);

  /// PATCH /kpis/{id} (kpi.manage). Server semantics are COALESCE:
  /// a null/omitted field is unchanged, so only fields the user
  /// actually changed are passed non-null; nullable numerics
  /// (target/warning) cannot be cleared server-side. [formula] is
  /// a whole-object replace when non-null
  /// (`{numerator, denominator?, scale?}`); omitting `denominator`
  /// inside it removes the denominator.
  Future<Result<KpiDefinition>> updateKpi(
    String id, {
    String? name,
    String? description,
    JsonMap? formula,
    String? unit,
    String? direction,
    double? targetValue,
    double? warningThreshold,
    int? periodDays,
    bool? isActive,
  });

  /// GET /kpis/{id}/history (kpi.view): real persisted snapshots,
  /// newest first.
  Future<Result<KpiHistory>> kpiHistory(String id);
  Future<Result<BiSeries>> series({required String metric, required int days});
  Future<Result<BiForecast>> forecast({
    required String metric,
    required int days,
    required int horizon,
  });
  Future<Result<List<BiDashboard>>> dashboards();

  /// GET /bi/dashboards/{id} (kpi.view): fresh detail for one
  /// own or workspace-shared dashboard; 404 otherwise.
  Future<Result<BiDashboard>> dashboard(String id);
  Future<Result<BiDashboard>> createDashboard({
    required String name,
    required String visibility,
    required List<String> metricKeys,
  });
  Future<Result<void>> deleteDashboard(String id);

  /// PATCH /bi/dashboards/{id} (kpi.manage, owner only). COALESCE
  /// semantics: null = unchanged. [layout] replaces the whole
  /// layout JSON when non-null, so callers merge the current
  /// layout and override only what changed; `filters` is never
  /// sent by this client and stays untouched server-side.
  Future<Result<BiDashboard>> updateDashboard(
    String id, {
    String? name,
    String? visibility,
    JsonMap? layout,
  });
  Future<Result<List<BiReport>>> reports();
  Future<Result<BiReport>> createReport({
    required String name,
    required List<String> metricKeys,
    required int periodDays,
    required String format,
    String? scheduleCron,
    required String visibility,
  });
  Future<Result<void>> deleteReport(String id);

  /// PATCH /bi/reports/{id} (kpi.manage, owner only). COALESCE
  /// semantics: null = unchanged — except the schedule, where the
  /// server treats a present empty string as "clear": pass
  /// [clearSchedule] to unschedule, or [scheduleCron] to (re)set.
  /// Deactivating clears `next_run_at` server-side.
  Future<Result<BiReport>> updateReport(
    String id, {
    String? name,
    List<String>? metricKeys,
    int? periodDays,
    String? format,
    String? scheduleCron,
    bool clearSchedule = false,
    String? visibility,
    bool? isActive,
  });
  Future<Result<BiReportRun>> runReport(String id);
  Future<Result<List<BiReportRun>>> reportRuns(String id);
  Future<Result<List<int>>> exportReport(String id, String format);
  Future<Result<UsageSummary>> usageSummary({required int days});
}
