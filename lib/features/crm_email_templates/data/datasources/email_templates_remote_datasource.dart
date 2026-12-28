import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend OpenAPI wave-30 audit, email
/// templates 0/4 before this wave). Responses are bare typed
/// objects (no `{data: ...}` envelope): `{items}` list, single
/// template on create/update, 204 on delete.
final class EmailTemplatesRemoteDataSource {
  const EmailTemplatesRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> list() => _api.getMap('/api/v1/email-templates');

  Future<Result<JsonMap>> create(JsonMap body) =>
      _api.postMap('/api/v1/email-templates', body: body);

  Future<Result<JsonMap>> update(String id, JsonMap body) => _api.patchMap(
    '/api/v1/email-templates/${Uri.encodeComponent(id)}',
    body: body,
  );

  Future<Result<void>> delete(String id) =>
      _api.deleteVoid('/api/v1/email-templates/${Uri.encodeComponent(id)}');
}
