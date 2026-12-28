import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend OpenAPI wave-25 audit, outreach 0/9
/// before this wave). Planning never sends.
final class OutreachRemoteDataSource {
  const OutreachRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> queue({
    String? status,
    String? plannedDate,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/outreach/queue',
    query: {
      'limit': limit,
      'offset': offset,
      'status': ?status,
      'planned_date': ?plannedDate,
    },
  );

  Future<Result<JsonMap>> enqueue(JsonMap body) =>
      _api.postMap('/api/v1/outreach/queue', body: body);

  Future<Result<JsonMap>> patchItem(String id, JsonMap body) =>
      _api.patchMap('/api/v1/outreach/queue/$id', body: body);

  Future<Result<JsonMap>> firstBatch() =>
      _api.getMap('/api/v1/outreach/first-batch');

  Future<Result<JsonMap>> settings() =>
      _api.getMap('/api/v1/outreach/settings');

  Future<Result<JsonMap>> updateSettings(JsonMap body) =>
      _api.putMap('/api/v1/outreach/settings', body: body);

  Future<Result<JsonMap>> suppressions({
    String? leadId,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/outreach/suppressions',
    query: {'limit': limit, 'offset': offset, 'lead_id': ?leadId},
  );

  Future<Result<JsonMap>> createSuppression(JsonMap body) =>
      _api.postMap('/api/v1/outreach/suppressions', body: body);

  Future<Result<void>> deleteSuppression(String id) =>
      _api.deleteVoid('/api/v1/outreach/suppressions/$id');
}
