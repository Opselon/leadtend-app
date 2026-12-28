import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_bi/data/datasources/bi_remote_datasource.dart';
import 'package:leadtend_app/features/crm_bi/data/models/bi_models.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';
import 'package:leadtend_app/features/crm_bi/domain/repositories/bi_repository.dart';

/// No offline cache: staff BI/KPI/usage figures are never stored
/// on device (same rule as AI/prospecting staff data).
final class BiRepositoryImpl implements BiRepository {
  const BiRepositoryImpl(this._remote);
  final BiRemoteDataSource _remote;

  @override
  Future<Result<List<BiMetric>>> metrics() async => (await _remote.metrics())
      .fold((json) => Ok(BiModels.metrics(json)), Err.new);

  @override
  Future<Result<List<KpiValue>>> kpiValues() async =>
      (await _remote.kpiValues()).fold(
        (json) => Ok(BiModels.kpiValues(json)),
        Err.new,
      );

  @override
  Future<Result<List<KpiLibraryItem>>> library() async =>
      (await _remote.library()).fold(
        (json) => Ok(BiModels.library(json)),
        Err.new,
      );

  @override
  Future<Result<KpiDefinition>> instantiateLibraryKpi(String key) async =>
      (await _remote.instantiate(key))
          .fold((json) => Ok(KpiDefinition(json)), Err.new);

  @override
  Future<Result<KpiDefinition>> createKpi({
    required String key,
    required String name,
    required String numerator,
    String? denominator,
    double? targetValue,
    int? periodDays,
  }) async => (await _remote.createKpi({
    'key': key,
    'name': name,
    'formula': {
      'numerator': numerator,
      'denominator': ?denominator,
      if (denominator != null) 'scale': 100,
    },
    'target_value': ?targetValue,
    'period_days': ?periodDays,
  })).fold((json) => Ok(KpiDefinition(json)), Err.new);

  @override
  Future<Result<void>> deleteKpi(String id) => _remote.deleteKpi(id);

  @override
  Future<Result<BiSeries>> series({
    required String metric,
    required int days,
  }) async => (await _remote.series(
    metric,
    days,
  )).fold((json) => Ok(BiSeries(json)), Err.new);

  @override
  Future<Result<BiForecast>> forecast({
    required String metric,
    required int days,
    required int horizon,
  }) async => (await _remote.forecast(
    metric,
    days,
    horizon,
  )).fold((json) => Ok(BiForecast(json)), Err.new);

  @override
  Future<Result<List<BiDashboard>>> dashboards() async =>
      (await _remote.dashboards()).fold(
        (json) => Ok(BiModels.dashboards(json)),
        Err.new,
      );

  @override
  Future<Result<BiDashboard>> createDashboard({
    required String name,
    required String visibility,
    required List<String> metricKeys,
  }) async => (await _remote.createDashboard({
    'name': name,
    'visibility': visibility,
    'layout': {'metric_keys': metricKeys},
    'filters': <String, Object?>{},
  })).fold((json) => Ok(BiDashboard(json)), Err.new);

  @override
  Future<Result<void>> deleteDashboard(String id) =>
      _remote.deleteDashboard(id);

  @override
  Future<Result<List<BiReport>>> reports() async => (await _remote.reports())
      .fold((json) => Ok(BiModels.reports(json)), Err.new);

  @override
  Future<Result<BiReport>> createReport({
    required String name,
    required List<String> metricKeys,
    required int periodDays,
    required String format,
    String? scheduleCron,
    required String visibility,
  }) async => (await _remote.createReport({
    'name': name,
    'metric_keys': metricKeys,
    'period_days': periodDays,
    'format': format,
    'schedule_cron': ?scheduleCron,
    'visibility': visibility,
  })).fold((json) => Ok(BiReport(json)), Err.new);

  @override
  Future<Result<void>> deleteReport(String id) => _remote.deleteReport(id);

  @override
  Future<Result<BiReportRun>> runReport(String id) async =>
      (await _remote.runReport(id))
          .fold((json) => Ok(BiReportRun(json)), Err.new);

  @override
  Future<Result<List<BiReportRun>>> reportRuns(String id) async =>
      (await _remote.reportRuns(id))
          .fold((json) => Ok(BiModels.reportRuns(json)), Err.new);

  @override
  Future<Result<List<int>>> exportReport(String id, String format) =>
      _remote.exportReport(id, format);

  @override
  Future<Result<UsageSummary>> usageSummary({required int days}) async =>
      (await _remote.usageSummary(days))
          .fold((json) => Ok(UsageSummary(json)), Err.new);
}
