import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// BI/KPI/usage endpoints (contract: app issue #58, backend PR #126).
/// All under `/api/v1`, session auth.
final class BiRemoteDataSource {
  const BiRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> metrics() => _api.getMap('/api/v1/kpis/metrics');
  Future<Result<JsonMap>> kpiValues() => _api.getMap('/api/v1/kpis/values');

  /// GET /kpis (kpi.view): ALL definitions, active and inactive,
  /// ordered by key server-side. Values are active-only, so this
  /// is the only way an inactive KPI stays visible/re-activatable.
  Future<Result<JsonMap>> kpiDefinitions() =>
      _api.getMap('/api/v1/kpis', query: {'limit': 200});
  Future<Result<JsonMap>> library() => _api.getMap('/api/v1/kpis/library');
  Future<Result<JsonMap>> instantiate(String key) =>
      _api.postMap('/api/v1/kpis/library/$key/instantiate');
  Future<Result<JsonMap>> createKpi(JsonMap body) =>
      _api.postMap('/api/v1/kpis', body: body);
  Future<Result<void>> deleteKpi(String id) =>
      _api.deleteVoid('/api/v1/kpis/$id');
  Future<Result<JsonMap>> updateKpi(String id, JsonMap body) =>
      _api.patchMap('/api/v1/kpis/$id', body: body);
  Future<Result<JsonMap>> kpiHistory(String id) =>
      _api.getMap('/api/v1/kpis/$id/history', query: {'limit': 50});
  Future<Result<JsonMap>> series(String metric, int days) =>
      _api.getMap('/api/v1/bi/query', query: {'metric': metric, 'days': days});
  Future<Result<JsonMap>> forecast(String metric, int days, int horizon) =>
      _api.getMap(
        '/api/v1/bi/forecast',
        query: {'metric': metric, 'days': days, 'horizon': horizon},
      );
  Future<Result<JsonMap>> dashboards() => _api.getMap('/api/v1/bi/dashboards');

  /// GET /bi/dashboards/{id} (kpi.view): fresh single dashboard;
  /// server 404s private dashboards of other users.
  Future<Result<JsonMap>> dashboard(String id) =>
      _api.getMap('/api/v1/bi/dashboards/$id');
  Future<Result<JsonMap>> createDashboard(JsonMap body) =>
      _api.postMap('/api/v1/bi/dashboards', body: body);
  Future<Result<void>> deleteDashboard(String id) =>
      _api.deleteVoid('/api/v1/bi/dashboards/$id');
  Future<Result<JsonMap>> updateDashboard(String id, JsonMap body) =>
      _api.patchMap('/api/v1/bi/dashboards/$id', body: body);
  Future<Result<JsonMap>> reports() => _api.getMap('/api/v1/bi/reports');
  Future<Result<JsonMap>> createReport(JsonMap body) =>
      _api.postMap('/api/v1/bi/reports', body: body);
  Future<Result<void>> deleteReport(String id) =>
      _api.deleteVoid('/api/v1/bi/reports/$id');
  Future<Result<JsonMap>> updateReport(String id, JsonMap body) =>
      _api.patchMap('/api/v1/bi/reports/$id', body: body);
  Future<Result<JsonMap>> runReport(String id) =>
      _api.postMap('/api/v1/bi/reports/$id/run');
  Future<Result<JsonMap>> reportRuns(String id) =>
      _api.getMap('/api/v1/bi/reports/$id/runs');
  Future<Result<List<int>>> exportReport(String id, String format) =>
      _api.getBytes(
        '/api/v1/bi/reports/$id/export.$format',
        accept: format == 'xlsx'
            ? 'application/vnd.openxmlformats-officedocument'
                  '.spreadsheetml.sheet'
            : 'text/csv',
      );
  Future<Result<JsonMap>> usageSummary(int days) =>
      _api.getMap('/api/v1/usage/summary', query: {'days': days});
}
