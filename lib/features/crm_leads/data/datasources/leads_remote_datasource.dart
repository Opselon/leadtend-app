import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class LeadsRemoteDataSource {
  const LeadsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    required int limit,
    required int offset,
  }) =>
      _api.getMap(
        '/api/v1/leads',
        query: {
          if (search != null && search.isNotEmpty) 'search': search,
          if (status != null && status.isNotEmpty) 'status': status,
          if (segment != null && segment.isNotEmpty) 'segment': segment,
          if (country != null && country.isNotEmpty) 'country': country,
          'limit': limit,
          'offset': offset,
        },
      );

  Future<Result<JsonMap>> get(String id) => _api.getMap('/api/v1/leads/$id');

  Future<Result<JsonMap>> patch(String id, JsonMap body) =>
      _api.patchMap('/api/v1/leads/$id', body: body);

  Future<Result<JsonMap>> activities(String id) =>
      _api.getMap('/api/v1/leads/$id/activities');

  Future<Result<JsonMap>> addActivity(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/activities', body: body);

  // Lead subresource reads. Endpoint paths only; permission gating is
  // server-side RBAC and mirrored in the UI capability checks.
  Future<Result<JsonMap>> brief(String id) =>
      _api.getMap('/api/v1/leads/$id/brief');

  Future<Result<JsonMap>> intelligence(String id) =>
      _api.getMap('/api/v1/leads/$id/intelligence');

  Future<Result<JsonMap>> drafts(String id) =>
      _api.getMap('/api/v1/leads/$id/drafts');

  Future<Result<JsonMap>> proposals(String id) =>
      _api.getMap('/api/v1/leads/$id/proposals');

  Future<Result<JsonMap>> negotiation(String id) =>
      _api.getMap('/api/v1/leads/$id/negotiation');

  Future<Result<JsonMap>> negotiationHistory(String id) =>
      _api.getMap('/api/v1/leads/$id/negotiation/history');

  Future<Result<JsonMap>> negotiationEvents(String id) =>
      _api.getMap('/api/v1/leads/$id/negotiation/events');

  Future<Result<JsonMap>> tags(String id) =>
      _api.getMap('/api/v1/leads/$id/tags');

  Future<Result<JsonMap>> competitors(String id) =>
      _api.getMap('/api/v1/leads/$id/competitors');

  Future<Result<JsonMap>> serviceMatches(String id) =>
      _api.getMap('/api/v1/leads/$id/service-matches');

  Future<Result<JsonMap>> analysisPoints(String id) =>
      _api.getMap('/api/v1/leads/$id/analysis-points');

  Future<Result<JsonMap>> analysisJobs(String id) =>
      _api.getMap('/api/v1/leads/$id/analysis/jobs');
}
