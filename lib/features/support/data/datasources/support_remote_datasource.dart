import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class SupportRemoteDataSource {
  const SupportRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> channels() =>
      _api.getMap('/api/v1/public/support/channels');

  Future<Result<JsonMap>> submitContact(JsonMap body) =>
      _api.postMap('/api/v1/public/contact', body: body);

  Future<Result<JsonMap>> legalDocuments() =>
      _api.getMap('/api/v1/public/legal/documents');

  Future<Result<JsonMap>> legalDocument(String key) =>
      _api.getMap('/api/v1/public/legal/documents/$key');
}
