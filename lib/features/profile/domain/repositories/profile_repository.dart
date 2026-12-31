import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';

abstract interface class ProfileRepository {
  Future<Result<CustomerProfile>> profile();
  Future<Result<CustomerProfile>> update(ProfileInput input);

  /// Caller's own linked external identities (e.g. Google).
  Future<Result<IdentityList>> identities();

  /// Unlink one provider. The backend refuses (409) when it is the
  /// only sign-in method; that message is surfaced verbatim.
  Future<Result<void>> unlinkIdentity(String provider);

  /// Caller's legal-consent status (requires `legal.consent.view`).
  Future<Result<ConsentStatus>> consent();

  /// Record acceptance of all mandatory documents at the current
  /// version (requires `legal.consent.record`; source is the real
  /// origin, `account_settings`).
  Future<Result<ConsentStatus>> recordConsent();

  /// Grant or withdraw marketing consent (append-only server-side).
  Future<Result<ConsentStatus>> recordMarketingConsent(bool granted);

  /// Export/erasure capabilities + pending request (wave 57,
  /// requires `data.export`).
  Future<Result<DataRightsStatus>> dataRightsStatus();

  /// Download the export bundle bytes (`own`|`workspace`,
  /// `json`|`csv`). Step-up required server-side; bytes are handed
  /// to the share sheet only, never cached or logged.
  Future<Result<List<int>>> exportData(String scope, String format);

  /// Request account/workspace erasure with the exact confirmation
  /// phrase. Step-up required server-side.
  Future<Result<ErasureRequest>> createErasureRequest(
    String kind,
    String confirmation,
    String? reason,
  );

  /// Cancel a pending erasure request. Step-up required.
  Future<Result<ErasureRequest>> cancelErasureRequest(String id);

  /// Execute a pending erasure request after cooling-off. The
  /// server refuses earlier; its message surfaces verbatim.
  Future<Result<ErasureRequest>> executeErasureRequest(String id);

  /// Workspace API keys, metadata only (wave 58, requires
  /// `developer.view`).
  Future<Result<ApiKeyList>> apiKeys();

  /// Server-generated developer documentation (requires
  /// `developer.view`). Policy texts are shown verbatim.
  Future<Result<DeveloperDocs>> developerDocs();

  /// Per-key usage metering for the workspace over [days]
  /// (requires `developer.view`; server-validated 1..90).
  Future<Result<DeveloperUsage>> developerUsage({int days = 30});

  /// Create a key (requires `developer.manage` + fresh step-up).
  /// The returned secret is shown once and never stored.
  Future<Result<ApiKeySecret>> createApiKey(CreateApiKeyInput input);

  /// Rotate a key's secret (requires `developer.manage` + fresh
  /// step-up); the previous secret stays valid for [graceHours]
  /// (0 = immediate cutover). Revoked keys cannot rotate (409,
  /// surfaced verbatim).
  Future<Result<ApiKeySecret>> rotateApiKey(String id, int graceHours);

  /// Revoke a key (terminal, idempotent; requires
  /// `developer.manage` + fresh step-up).
  Future<Result<ApiKeyInfo>> revokeApiKey(String id);

  /// Delete a key and its usage history (requires
  /// `developer.manage` + fresh step-up).
  Future<Result<void>> deleteApiKey(String id);

  /// Workspace webhook endpoints (wave 60, requires
  /// `developer.view`).
  Future<Result<WebhookEndpointList>> webhookEndpoints();

  /// Create an endpoint (requires `developer.manage` + fresh
  /// step-up). The returned signing secret is shown once and
  /// never stored. 503 when server signing is not configured.
  Future<Result<WebhookEndpointSecret>> createWebhookEndpoint(
    CreateWebhookInput input,
  );

  /// Partial update (requires `developer.manage` + fresh
  /// step-up); re-enabling resets the failure counter and clears
  /// the disabled reason server-side.
  Future<Result<WebhookEndpoint>> updateWebhookEndpoint(
    String id,
    UpdateWebhookInput input,
  );

  /// Delete an endpoint; its deliveries cascade (requires
  /// `developer.manage` + fresh step-up).
  Future<Result<void>> deleteWebhookEndpoint(String id);

  /// Rotate the signing secret (requires `developer.manage` +
  /// fresh step-up); the previous secret stays signable for
  /// [graceHours] (0 = immediate cutover).
  Future<Result<WebhookEndpointSecret>> rotateWebhookSecret(
    String id,
    int graceHours,
  );

  /// Queue a `webhook.test` delivery (requires
  /// `developer.manage` + fresh step-up); 409 when disabled.
  Future<Result<WebhookQueued>> testWebhookEndpoint(String id);

  /// Delivery log for one endpoint (requires `developer.view`),
  /// optionally filtered by [status].
  Future<Result<WebhookDeliveryList>> webhookDeliveries(
    String endpointId, {
    String? status,
    int offset = 0,
  });

  /// Re-queue a dead delivery (requires `developer.manage` +
  /// fresh step-up); only dead deliveries replay (409 otherwise).
  Future<Result<WebhookQueued>> replayWebhookDelivery(
    String endpointId,
    String deliveryId,
  );

  /// Caller's two-factor state (wave 59, authenticated-only:
  /// own account, no permission key).
  Future<Result<MfaStatus>> mfaStatus();

  /// Start enrollment (fresh step-up required server-side). The
  /// returned secret is shown once and never stored; nothing is
  /// active until [mfaEnrollVerify] succeeds.
  Future<Result<MfaEnrollment>> mfaEnroll();

  /// Activate the pending enrollment with an authenticator code;
  /// returns the recovery codes, shown exactly once.
  Future<Result<List<String>>> mfaEnrollVerify(String code);

  /// Disable two-factor with password-or-code proof. Other
  /// sessions are revoked server-side.
  Future<Result<void>> mfaDisable({String? password, String? code});

  /// Replace the recovery-code set with password-or-code proof;
  /// the old set stops working, the new set is shown once.
  Future<Result<List<String>>> mfaRegenerateRecoveryCodes({
    String? password,
    String? code,
  });

  /// Fresh password-or-TOTP proof (`POST /api/v1/auth/step-up`);
  /// sent once, never stored.
  Future<Result<void>> stepUp({String? password, String? code});
}
