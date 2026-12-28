import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend OpenAPI wave-28 audit, prospecting
/// 0/5 before this wave). All five responses are bare typed objects
/// (no `{data: ...}` envelope): search page, place summary, lead,
/// provider status and `{items}` history.
final class ProspectingRemoteDataSource {
  const ProspectingRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> providerStatus() =>
      _api.getMap('/api/v1/prospecting/provider');

  Future<Result<JsonMap>> search(JsonMap body) =>
      _api.postMap('/api/v1/prospecting/search', body: body);

  Future<Result<JsonMap>> placeDetails(String placeId) =>
      _api.getMap('/api/v1/prospecting/places/${Uri.encodeComponent(placeId)}');

  Future<Result<JsonMap>> save(JsonMap body) =>
      _api.postMap('/api/v1/prospecting/save', body: body);

  Future<Result<JsonMap>> history({required int limit}) =>
      _api.getMap('/api/v1/prospecting/history', query: {'limit': limit});
}
