import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';

/// BI/KPI/usage port. Reads need `kpi.view` (usage: `usage.view`);
/// writes need `kpi.manage`. The backend enforces RBAC + workspace
/// isolation; this client only renders what it is given.
abstract interface class BiRepository {
  Future<Result<List<BiMetric>>> metrics();
  Future<Result<List<KpiValue>>> kpiValues();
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
  Future<Result<BiSeries>> series({required String metric, required int days});
  Future<Result<BiForecast>> forecast({
    required String metric,
    required int days,
    required int horizon,
  });
  Future<Result<List<BiDashboard>>> dashboards();
  Future<Result<BiDashboard>> createDashboard({
    required String name,
    required String visibility,
    required List<String> metricKeys,
  });
  Future<Result<void>> deleteDashboard(String id);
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
  Future<Result<BiReportRun>> runReport(String id);
  Future<Result<List<BiReportRun>>> reportRuns(String id);
  Future<Result<List<int>>> exportReport(String id, String format);
  Future<Result<UsageSummary>> usageSummary({required int days});
}
