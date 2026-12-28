import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend OpenAPI wave-31 audit,
/// enrichment-jobs 0/3 before this wave). List answers the bare
/// `{items,total}` envelope; create (201) and patch (200) answer
/// `{data: row}`.
final class EnrichmentJobsRemoteDataSource {
  const EnrichmentJobsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> list({
    String? status,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/enrichment-jobs',
    query: {'limit': limit, 'offset': offset, 'status': ?status},
  );

  Future<Result<JsonMap>> create(JsonMap body) =>
      _api.postMap('/api/v1/enrichment-jobs', body: body);

  Future<Result<JsonMap>> patch(String id, JsonMap body) => _api.patchMap(
    '/api/v1/enrichment-jobs/${Uri.encodeComponent(id)}',
    body: body,
  );
}
