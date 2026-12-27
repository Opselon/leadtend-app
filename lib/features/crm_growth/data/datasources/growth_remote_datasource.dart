import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend OpenAPI, master-wave audit):
/// contact-submissions (5), saved-segments (7), sender-profiles (4).
final class GrowthRemoteDataSource {
  const GrowthRemoteDataSource(this._api);
  final ApiClient _api;

  // Contact-submission triage. The list handler accepts
  // status/search/limit/offset (ContactTriageQuery); the generated
  // OpenAPI omits those query params — documented in
  // docs/FEATURE-SOURCES.md as a contract gap.
  Future<Result<JsonMap>> submissions({
    String? status,
    String? search,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/contact-submissions',
    query: {
      'limit': limit,
      'offset': offset,
      'status': ?status,
      if (search != null && search.isNotEmpty) 'search': search,
    },
  );

  Future<Result<JsonMap>> submission(String id) =>
      _api.getMap('/api/v1/contact-submissions/$id');

  Future<Result<JsonMap>> markSubmissionRead(String id) =>
      _api.postMap('/api/v1/contact-submissions/$id/read');

  Future<Result<JsonMap>> archiveSubmission(String id) =>
      _api.postMap('/api/v1/contact-submissions/$id/archive');

  Future<Result<JsonMap>> convertSubmission(String id, JsonMap body) =>
      _api.postMap('/api/v1/contact-submissions/$id/convert', body: body);

  // Saved segments.
  Future<Result<JsonMap>> segments({required int limit, required int offset}) =>
      _api.getMap(
        '/api/v1/saved-segments',
        query: {'limit': limit, 'offset': offset},
      );

  Future<Result<JsonMap>> segment(String id) =>
      _api.getMap('/api/v1/saved-segments/$id');

  Future<Result<JsonMap>> createSegment(JsonMap body) =>
      _api.postMap('/api/v1/saved-segments', body: body);

  Future<Result<JsonMap>> updateSegment(String id, JsonMap body) =>
      _api.patchMap('/api/v1/saved-segments/$id', body: body);

  Future<Result<void>> deleteSegment(String id) =>
      _api.deleteVoid('/api/v1/saved-segments/$id');

  Future<Result<JsonMap>> executeSegment(
    String id, {
    required int limit,
    required int offset,
  }) => _api.postMap(
    '/api/v1/saved-segments/$id/execute',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> applySegment(String id, JsonMap body) =>
      _api.postMap('/api/v1/saved-segments/$id/apply', body: body);

  // Sender profiles.
  Future<Result<JsonMap>> senderProfiles({String? channel}) =>
      _api.getMap('/api/v1/sender-profiles', query: {'channel': ?channel});

  Future<Result<JsonMap>> createSenderProfile(JsonMap body) =>
      _api.postMap('/api/v1/sender-profiles', body: body);

  Future<Result<JsonMap>> updateSenderProfile(String id, JsonMap body) =>
      _api.patchMap('/api/v1/sender-profiles/$id', body: body);

  Future<Result<void>> deleteSenderProfile(String id) =>
      _api.deleteVoid('/api/v1/sender-profiles/$id');
}
