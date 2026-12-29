import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Tag management & media library endpoints (wave 51). All under
/// `/api/v1`, session auth.
final class LibraryRemoteDataSource {
  const LibraryRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> listTags(int limit, int offset) =>
      _api.getMap('/api/v1/tags', query: {'limit': limit, 'offset': offset});

  Future<Result<JsonMap>> getTag(String id) => _api.getMap('/api/v1/tags/$id');

  Future<Result<JsonMap>> patchTag(String id, JsonMap body) =>
      _api.patchMap('/api/v1/tags/$id', body: body);

  Future<Result<void>> deleteTag(String id) =>
      _api.deleteVoid('/api/v1/tags/$id');

  Future<Result<JsonMap>> listMedia({
    required int limit,
    required int offset,
    String? status,
    String? leadId,
    String? accountId,
  }) => _api.getMap(
    '/api/v1/media',
    query: {
      'limit': limit,
      'offset': offset,
      'status': ?status,
      'lead_id': ?leadId,
      'account_id': ?accountId,
    },
  );

  Future<Result<JsonMap>> createMedia(JsonMap body) =>
      _api.postMap('/api/v1/media', body: body);
}
