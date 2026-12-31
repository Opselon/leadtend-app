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

  // API keys (wave 58). List is metadata only; create/rotate
  // return the raw secret exactly once. Every mutation requires
  // a fresh step-up server-side; a `step_up_required` failure
  // prompts for proof via [stepUp] and the caller retries once.
  Future<Result<JsonMap>> apiKeys() => _api.getMap('/api/v1/api-keys');

  Future<Result<JsonMap>> createApiKey(JsonMap body) =>
      _api.postMap('/api/v1/api-keys', body: body);

  Future<Result<JsonMap>> rotateApiKey(String id, JsonMap body) => _api.postMap(
    '/api/v1/api-keys/${Uri.encodeComponent(id)}/rotate',
    body: body,
  );

  Future<Result<JsonMap>> revokeApiKey(String id) =>
      _api.postMap('/api/v1/api-keys/${Uri.encodeComponent(id)}/revoke');

  Future<Result<void>> deleteApiKey(String id) =>
      _api.deleteVoid('/api/v1/api-keys/${Uri.encodeComponent(id)}');

  // Webhook endpoints (wave 60). List/deliveries are reads;
  // create/rotate return the signing secret exactly once. Every
  // mutation requires a fresh step-up server-side; a
  // `step_up_required` failure prompts for proof via [stepUp]
  // and the caller retries once.
  Future<Result<JsonMap>> webhookEndpoints() =>
      _api.getMap('/api/v1/webhook-endpoints');

  Future<Result<JsonMap>> createWebhookEndpoint(JsonMap body) =>
      _api.postMap('/api/v1/webhook-endpoints', body: body);

  Future<Result<JsonMap>> updateWebhookEndpoint(String id, JsonMap body) =>
      _api.patchMap(
        '/api/v1/webhook-endpoints/${Uri.encodeComponent(id)}',
        body: body,
      );

  Future<Result<void>> deleteWebhookEndpoint(String id) =>
      _api.deleteVoid('/api/v1/webhook-endpoints/${Uri.encodeComponent(id)}');

  Future<Result<JsonMap>> rotateWebhookSecret(String id, JsonMap body) =>
      _api.postMap(
        '/api/v1/webhook-endpoints/${Uri.encodeComponent(id)}/rotate-secret',
        body: body,
      );

  Future<Result<JsonMap>> testWebhookEndpoint(String id) =>
      _api.postMap('/api/v1/webhook-endpoints/${Uri.encodeComponent(id)}/test');

  Future<Result<JsonMap>> webhookDeliveries(
    String endpointId, {
    String? status,
    int offset = 0,
  }) => _api.getMap(
    '/api/v1/webhook-endpoints/${Uri.encodeComponent(endpointId)}/deliveries',
    query: {'status': ?status, if (offset > 0) 'offset': offset},
  );

  Future<Result<JsonMap>> replayWebhookDelivery(
    String endpointId,
    String deliveryId,
  ) => _api.postMap(
    '/api/v1/webhook-endpoints/${Uri.encodeComponent(endpointId)}'
    '/deliveries/${Uri.encodeComponent(deliveryId)}/replay',
  );

  // Developer docs + usage metering: server-generated public-API
  // documentation and per-key usage, both `developer.view` reads
  // (no step-up). Usage window is server-validated 1..90 days.
  Future<Result<JsonMap>> developerDocs() =>
      _api.getMap('/api/v1/developer/docs');

  Future<Result<JsonMap>> developerUsage({required int days}) =>
      _api.getMap('/api/v1/developer/usage', query: {'days': days});

  // Two-factor authentication (wave 59). Every operation is
  // authenticated-only (own account, no permission key); enroll
  // needs a fresh step-up, verify/disable/recovery-codes carry
  // their own proof in the body.
  Future<Result<JsonMap>> mfaStatus() => _api.getMap('/api/v1/auth/mfa');

  Future<Result<JsonMap>> mfaEnroll() =>
      _api.postMap('/api/v1/auth/mfa/enroll');

  Future<Result<JsonMap>> mfaEnrollVerify(String code) =>
      _api.postMap('/api/v1/auth/mfa/enroll/verify', body: {'code': code});

  Future<Result<void>> mfaDisable(JsonMap body) =>
      _api.postVoid('/api/v1/auth/mfa/disable', body: body);

  Future<Result<JsonMap>> mfaRecoveryCodes(JsonMap body) =>
      _api.postMap('/api/v1/auth/mfa/recovery-codes', body: body);

  Future<Result<JsonMap>> stepUp(JsonMap body) =>
      _api.postMap('/api/v1/auth/step-up', body: body);
}
