import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';

/// Staff insights endpoints (waves 49, 76). All under `/api/v1`,
/// session auth; the only write is the discovery budget PUT.
final class InsightsRemoteDataSource {
  const InsightsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> globalSearch(String query, int limit) =>
      _api.getMap('/api/v1/search', query: {'q': query, 'limit': limit});

  Future<Result<JsonMap>> revenueSummary() =>
      _api.getMap('/api/v1/revenue/summary');

  Future<Result<JsonMap>> upcomingTasks(int limit) =>
      _api.getMap('/api/v1/tasks/upcoming', query: {'limit': limit});

  Future<Result<JsonMap>> geoSummary(int limit) =>
      _api.getMap('/api/v1/geo/summary', query: {'limit': limit});

  Future<Result<JsonMap>> relationshipGraph(int limit) =>
      _api.getMap('/api/v1/graph', query: {'limit': limit});

  Future<Result<JsonMap>> discoveryStatus() =>
      _api.getMap('/api/v1/discovery/status');

  Future<Result<JsonMap>> integrationsStatus() =>
      _api.getMap('/api/v1/integrations/status');

  Future<Result<JsonMap>> discoveryBudget() =>
      _api.getMap('/api/v1/discovery/budget');

  /// Replace one provider's budget (`discovery.manage` + fresh
  /// step-up). Null caps are sent explicitly: uncapped.
  Future<Result<JsonMap>> updateDiscoveryBudget(
    String provider,
    DiscoveryBudgetInput input,
  ) => _api.putMap(
    '/api/v1/discovery/budget/${Uri.encodeComponent(provider)}',
    body: {
      'enabled': input.enabled,
      'daily_unit_cap': input.dailyUnitCap,
      'monthly_unit_cap': input.monthlyUnitCap,
      'unit_cost_micros': input.unitCostMicros,
    },
  );

  Future<Result<JsonMap>> discoveryCostLedger(int limit) =>
      _api.getMap('/api/v1/discovery/cost-ledger', query: {'limit': limit});
}
