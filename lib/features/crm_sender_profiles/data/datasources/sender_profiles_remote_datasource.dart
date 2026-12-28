import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend wave-34 audit,
/// sender-profiles 0/4 before this wave). List answers
/// `{items}` with an optional server-side `channel` filter;
/// create answers 201 and update 200 with the bare row;
/// delete answers 204. Profiles are display identity only —
/// never credentials — and nothing here sends a message.
final class SenderProfilesRemoteDataSource {
  const SenderProfilesRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> list({String? channel}) => _api.getMap(
    '/api/v1/sender-profiles',
    query: channel == null ? null : {'channel': channel},
  );

  Future<Result<JsonMap>> create(JsonMap body) =>
      _api.postMap('/api/v1/sender-profiles', body: body);

  Future<Result<JsonMap>> update(String id, JsonMap body) => _api.patchMap(
    '/api/v1/sender-profiles/${Uri.encodeComponent(id)}',
    body: body,
  );

  Future<Result<void>> delete(String id) =>
      _api.deleteVoid('/api/v1/sender-profiles/${Uri.encodeComponent(id)}');
}
