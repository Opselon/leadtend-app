import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend OpenAPI, wave-16 audit):
/// /opportunities (+ /move, /history) and /pipeline-stages.
final class PipelineRemoteDataSource {
  const PipelineRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> opportunities({
    String? search,
    String? stageId,
    String? status,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/opportunities',
    query: {
      'limit': limit,
      'offset': offset,
      if (search != null && search.isNotEmpty) 'search': search,
      'stage_id': ?stageId,
      'status': ?status,
    },
  );

  Future<Result<JsonMap>> opportunity(String id) =>
      _api.getMap('/api/v1/opportunities/$id');

  Future<Result<JsonMap>> createOpportunity(JsonMap body) =>
      _api.postMap('/api/v1/opportunities', body: body);

  Future<Result<JsonMap>> updateOpportunity(String id, JsonMap body) =>
      _api.patchMap('/api/v1/opportunities/$id', body: body);

  Future<Result<void>> deleteOpportunity(String id) =>
      _api.deleteVoid('/api/v1/opportunities/$id');

  Future<Result<JsonMap>> moveOpportunity(String id, JsonMap body) =>
      _api.postMap('/api/v1/opportunities/$id/move', body: body);

  /// Sets forecast inputs (opportunities.update). Returns the full
  /// opportunity row, including probability_percent/service_code.
  Future<Result<JsonMap>> patchOpportunityForecast(String id, JsonMap body) =>
      _api.patchMap('/api/v1/opportunities/$id/forecast', body: body);

  Future<Result<JsonMap>> opportunityHistory(String id) =>
      _api.getMap('/api/v1/opportunities/$id/history');

  Future<Result<JsonMap>> stages() => _api.getMap('/api/v1/pipeline-stages');

  Future<Result<JsonMap>> stage(String id) =>
      _api.getMap('/api/v1/pipeline-stages/$id');

  Future<Result<JsonMap>> createStage(JsonMap body) =>
      _api.postMap('/api/v1/pipeline-stages', body: body);

  Future<Result<JsonMap>> updateStage(String id, JsonMap body) =>
      _api.patchMap('/api/v1/pipeline-stages/$id', body: body);

  Future<Result<void>> deleteStage(String id) =>
      _api.deleteVoid('/api/v1/pipeline-stages/$id');
}
