import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend wave-33 audit,
/// email-domain-checks 0/3 before this wave). List answers
/// `{items, checklist}`; record is a PUT upsert answering the
/// bare row; delete answers 204. Recording a status changes
/// no DNS and sends no mail.
final class EmailDomainChecksRemoteDataSource {
  const EmailDomainChecksRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> list() => _api.getMap('/api/v1/email-domain-checks');

  Future<Result<JsonMap>> record(JsonMap body) =>
      _api.putMap('/api/v1/email-domain-checks', body: body);

  Future<Result<void>> delete(String id) =>
      _api.deleteVoid('/api/v1/email-domain-checks/${Uri.encodeComponent(id)}');
}
