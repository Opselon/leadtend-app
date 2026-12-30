import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class ProfileRemoteDataSource {
  const ProfileRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> profile() => _api.getMap('/api/v1/customer/profile');

  Future<Result<JsonMap>> update(JsonMap body) =>
      _api.putMap('/api/v1/customer/profile', body: body);

  Future<Result<JsonMap>> identities() =>
      _api.getMap('/api/v1/auth/identities');

  Future<Result<void>> unlinkIdentity(String provider) => _api.deleteVoid(
    '/api/v1/auth/identities/${Uri.encodeComponent(provider)}',
  );

  Future<Result<JsonMap>> consent() => _api.getMap('/api/v1/legal/consent');

  Future<Result<JsonMap>> recordConsent(JsonMap body) =>
      _api.postMap('/api/v1/legal/consent', body: body);

  Future<Result<JsonMap>> recordMarketingConsent(bool granted) => _api.postMap(
    '/api/v1/legal/marketing-consent',
    body: {'granted': granted},
  );

  // Data rights (wave 57). Export/erasure mutations require a fresh
  // step-up server-side; a `step_up_required` failure prompts for
  // proof via [stepUp] and the caller retries once.
  Future<Result<JsonMap>> dataRightsStatus() =>
      _api.getMap('/api/v1/data-rights/status');

  Future<Result<List<int>>> exportData(String scope, String format) =>
      _api.postBytes(
        '/api/v1/data-rights/export',
        body: {'scope': scope, 'format': format},
        accept: format == 'csv' ? 'text/csv' : 'application/json',
      );

  Future<Result<JsonMap>> createErasureRequest(JsonMap body) =>
      _api.postMap('/api/v1/data-rights/erasure-requests', body: body);

  Future<Result<JsonMap>> cancelErasureRequest(String id) => _api.postMap(
    '/api/v1/data-rights/erasure-requests/${Uri.encodeComponent(id)}/cancel',
  );

  Future<Result<JsonMap>> executeErasureRequest(String id) => _api.postMap(
    '/api/v1/data-rights/erasure-requests/${Uri.encodeComponent(id)}/execute',
  );

  Future<Result<JsonMap>> stepUp(JsonMap body) =>
      _api.postMap('/api/v1/auth/step-up', body: body);
}
