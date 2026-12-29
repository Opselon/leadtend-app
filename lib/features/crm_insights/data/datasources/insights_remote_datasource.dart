import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Staff insights endpoints (wave 49). All under `/api/v1`, session
/// auth, read-only GETs.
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
}
