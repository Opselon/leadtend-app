import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend OpenAPI wave-26 audit, enrichment
/// 0/7 before this wave). Object responses use the Wave6Object
/// envelope `{data: {...}}`; lists use `{items, total}`.
final class EnrichmentRemoteDataSource {
  const EnrichmentRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> coverage() =>
      _api.getMap('/api/v1/enrichment/coverage');

  Future<Result<JsonMap>> decisionMakers({
    String? leadId,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/enrichment/decision-makers',
    query: {'limit': limit, 'offset': offset, 'lead_id': ?leadId},
  );

  Future<Result<JsonMap>> edges({
    String? type,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/enrichment/edges',
    query: {'limit': limit, 'offset': offset, 'type': ?type},
  );

  Future<Result<JsonMap>> generateEdges(JsonMap body) =>
      _api.postMap('/api/v1/enrichment/edges/generate', body: body);

  Future<Result<JsonMap>> leadAudit(String leadId) =>
      _api.getMap('/api/v1/enrichment/leads/$leadId/audit');

  Future<Result<JsonMap>> createRun(JsonMap body) =>
      _api.postMap('/api/v1/enrichment/runs', body: body);

  Future<Result<JsonMap>> run(String id) =>
      _api.getMap('/api/v1/enrichment/runs/$id');
}
