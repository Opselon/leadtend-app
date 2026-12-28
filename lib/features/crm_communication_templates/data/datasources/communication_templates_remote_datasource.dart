import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend wave-32 audit,
/// communication-templates 0/2 before this wave). List answers
/// the bare `{items,total}` envelope; create (201) answers
/// `{data: row}`. There is no update or delete endpoint. The
/// channel filter is sent as the shared Wave6 `status` query
/// parameter, which the backend SQL compares against the
/// template's channel (verified in the postgres adapter, not
/// just the OpenAPI description).
final class CommunicationTemplatesRemoteDataSource {
  const CommunicationTemplatesRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> list({
    String? channel,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/communication-templates',
    query: {'limit': limit, 'offset': offset, 'status': ?channel},
  );

  Future<Result<JsonMap>> create(JsonMap body) =>
      _api.postMap('/api/v1/communication-templates', body: body);
}
