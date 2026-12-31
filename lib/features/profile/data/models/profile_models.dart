import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';

abstract final class ProfileModels {
  static CustomerProfile profile(JsonMap json) => CustomerProfile(
    fields: json.nested('profile'),
    email: json.str('email') ?? '',
    emailVerified: json.boolean('email_verified') ?? false,
    phoneVerified: json.boolean('phone_verified') ?? false,
    phoneVerification: json.str('phone_verification') ?? 'unknown',
    verificationLevel: json.str('verification_level') ?? 'unknown',
    completionPercent: json.integer('completion_percent') ?? 0,
    missingEssentialFields: json.stringList('missing_essential_fields'),
    readyToOrder: json.boolean('ready_to_order') ?? false,
  );
}

abstract final class AccountSecurityModels {
  static IdentityList identities(JsonMap json) => IdentityList(
    identities: json
        .nestedList('identities')
        .map(
          (row) => LinkedIdentity(
            id: row.str('id') ?? '',
            provider: row.str('provider') ?? '',
            issuer: row.str('issuer') ?? '',
            email: row.str('email'),
            displayName: row.str('display_name'),
            createdAt: row.date('created_at'),
            lastLoginAt: row.date('last_login_at'),
          ),
        )
        .toList(growable: false),
    hasPassword: json.boolean('has_password') ?? false,
  );

  static ConsentStatus consent(JsonMap json) {
    final marketing = json.nested('marketing');
    return ConsentStatus(
      currentVersion: json.str('current_version'),
      mandatoryDocuments: json.stringList('mandatory_documents'),
      missing: json.stringList('missing'),
      consentCurrent: json.boolean('consent_current') ?? false,
      acceptances: json
          .nestedList('acceptances')
          .map(
            (row) => ConsentAcceptance(
              documentKey: row.str('document_key') ?? '',
              documentVersion: row.str('document_version'),
              source: row.str('source'),
              acceptedAt: row.date('accepted_at'),
            ),
          )
          .toList(growable: false),
      marketingGranted: marketing.boolean('granted') ?? false,
      marketingSource: marketing.str('source'),
      marketingUpdatedAt: marketing.date('updated_at'),
    );
  }
}

abstract final class DataRightsModels {
  static LegalHoldCounts _hold(JsonMap json) => LegalHoldCounts(
    invoicesPreserved: json.integer('invoices_preserved_anonymized') ?? 0,
    ordersPreserved: json.integer('orders_preserved_anonymized') ?? 0,
    legalAcceptancesPreserved:
        json.integer('legal_acceptances_preserved_anonymized') ?? 0,
    paymentsPreserved: json.integer('payments_preserved_anonymized') ?? 0,
    auditEventsPreserved: json.integer('audit_events_preserved') ?? 0,
  );

  static ErasureRequest _request(JsonMap json) => ErasureRequest(
    id: json.str('id') ?? '',
    kind: json.str('kind') ?? '',
    status: json.str('status') ?? '',
    reason: json.str('reason'),
    coolingOffUntil: json.date('cooling_off_until'),
    createdAt: json.date('created_at'),
  );

  /// Parses `{request: {...}}` (create/cancel/execute responses).
  static ErasureRequest request(JsonMap json) =>
      _request(json.nested('request'));

  static DataRightsStatus status(JsonMap json) {
    final export = json.nested('export');
    final erasure = json.nested('erasure');
    final pending = erasure['pending_request'];
    return DataRightsStatus(
      canOwn: export.boolean('can_own') ?? false,
      canWorkspace: export.boolean('can_workspace') ?? false,
      formats: export.stringList('formats'),
      sectionRowCap: export.integer('section_row_cap'),
      canRequestAccount: erasure.boolean('can_request_account') ?? false,
      canRequestWorkspace: erasure.boolean('can_request_workspace') ?? false,
      workspaceSlug: erasure.str('workspace_slug'),
      coolingOffDays: erasure.integer('cooling_off_days'),
      accountBlockedOwnsSharedWorkspace:
          erasure.boolean('account_blocked_owns_shared_workspace') ?? false,
      pendingRequest: pending is Map ? _request(asJsonMap(pending)) : null,
      accountLegalHold: _hold(erasure.nested('account_legal_hold')),
      workspaceLegalHold: _hold(erasure.nested('workspace_legal_hold')),
    );
  }
}

abstract final class ApiKeyModels {
  static ApiKeyInfo key(JsonMap json) => ApiKeyInfo(
    id: json.str('id') ?? '',
    name: json.str('name') ?? '',
    keyPrefix: json.str('key_prefix') ?? '',
    scopes: json.stringList('scopes'),
    rateLimitPerMinute: json.integer('rate_limit_per_minute') ?? 0,
    status: json.str('status') ?? 'unknown',
    expiresAt: json.date('expires_at'),
    revokedAt: json.date('revoked_at'),
    lastUsedAt: json.date('last_used_at'),
    createdAt: json.date('created_at'),
  );

  /// Flat `{items, total}` list (metadata only, capped server-side).
  static ApiKeyList list(JsonMap json) => ApiKeyList(
    items: json.nestedList('items').map(key).toList(growable: false),
    total: json.integer('total') ?? 0,
  );

  /// `{key, secret}` — the secret exists only in this response.
  static ApiKeySecret secret(JsonMap json) => ApiKeySecret(
    key: key(json.nested('key')),
    secret: json.str('secret') ?? '',
  );
}

abstract final class MfaModels {
  static MfaStatus status(JsonMap json) => MfaStatus(
    configured: json.boolean('configured') ?? false,
    enabled: json.boolean('enabled') ?? false,
    pending: json.boolean('pending') ?? false,
    enabledAt: json.date('enabled_at'),
    recoveryCodesRemaining: json.integer('recovery_codes_remaining') ?? 0,
  );

  /// `{otpauth_uri, secret, expires_at}` — shown once, then dropped.
  static MfaEnrollment enrollment(JsonMap json) => MfaEnrollment(
    secret: json.str('secret') ?? '',
    otpauthUri: json.str('otpauth_uri') ?? '',
    expiresAt: json.date('expires_at'),
  );

  /// `{recovery_codes: [...]}` — returned exactly once.
  static List<String> recoveryCodes(JsonMap json) =>
      json.stringList('recovery_codes');
}

abstract final class WebhookModels {
  static WebhookEndpoint endpoint(JsonMap json) => WebhookEndpoint(
    id: json.str('id') ?? '',
    name: json.str('name') ?? '',
    url: json.str('url') ?? '',
    eventTypes: json.stringList('event_types'),
    enabled: json.boolean('enabled') ?? false,
    secretVersion: json.integer('secret_version') ?? 0,
    consecutiveFailures: json.integer('consecutive_failures') ?? 0,
    disabledReason: json.str('disabled_reason'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  /// Flat `{items, total}` list (capped server-side).
  static WebhookEndpointList list(JsonMap json) => WebhookEndpointList(
    items: json.nestedList('items').map(endpoint).toList(growable: false),
    total: json.integer('total') ?? 0,
  );

  /// `{endpoint, signing_secret}` — the secret exists only in
  /// this response.
  static WebhookEndpointSecret secret(JsonMap json) => WebhookEndpointSecret(
    endpoint: endpoint(json.nested('endpoint')),
    signingSecret: json.str('signing_secret') ?? '',
  );

  static WebhookDelivery delivery(JsonMap json) => WebhookDelivery(
    id: json.str('id') ?? '',
    endpointId: json.str('endpoint_id') ?? '',
    eventId: json.str('event_id') ?? '',
    eventType: json.str('event_type') ?? '',
    status: json.str('status') ?? 'unknown',
    attempts: json.integer('attempts') ?? 0,
    nextAttemptAt: json.date('next_attempt_at'),
    lastStatusCode: json.integer('last_status_code'),
    lastError: json.str('last_error'),
    deliveredAt: json.date('delivered_at'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  /// `{items, total, limit, offset}` delivery log page.
  static WebhookDeliveryList deliveries(JsonMap json) => WebhookDeliveryList(
    items: json.nestedList('items').map(delivery).toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// 202 `{event_id, delivery_id, status}` acknowledgement.
  static WebhookQueued queued(JsonMap json) => WebhookQueued(
    eventId: json.str('event_id') ?? '',
    deliveryId: json.str('delivery_id') ?? '',
    status: json.str('status') ?? '',
  );
}

/// Developer docs + usage mappers. Reason: tolerant parsing of the
/// server-generated docs payload and per-key metering beside the
/// API-key models they describe. Dependencies: developer_insights
/// domain entities + JsonMap accessors only.
abstract final class DeveloperInsightsModels {
  static DeveloperDocs docs(JsonMap json) => DeveloperDocs(
    apiVersion: json.str('api_version') ?? '',
    versionDate: json.str('version_date') ?? '',
    basePath: json.str('base_path') ?? '',
    authentication: json.str('authentication') ?? '',
    versioningPolicy: json.str('versioning_policy') ?? '',
    deprecationPolicy: json.str('deprecation_policy') ?? '',
    rateLimitPolicy: json.str('rate_limit_policy') ?? '',
    webhookSigning: json.str('webhook_signing') ?? '',
    webhookRetryPolicy: json.str('webhook_retry_policy') ?? '',
    scopes: json
        .nestedList('scopes')
        .map(
          (row) => DeveloperScopeDoc(
            key: row.str('key') ?? '',
            description: row.str('description') ?? '',
          ),
        )
        .toList(growable: false),
    eventTypes: json.stringList('event_types'),
    endpoints: json
        .nestedList('endpoints')
        .map(
          (row) => DeveloperEndpointDoc(
            method: row.str('method') ?? '',
            path: row.str('path') ?? '',
            scope: row.str('scope'),
            description: row.str('description') ?? '',
          ),
        )
        .toList(growable: false),
    webhooksConfigured: json.boolean('webhooks_configured') ?? false,
    publicApiEnabled: json.boolean('public_api_enabled') ?? false,
  );

  static DeveloperUsage usage(JsonMap json) => DeveloperUsage(
    windowDays: json.integer('window_days') ?? 0,
    items: json
        .nestedList('items')
        .map(
          (row) => ApiKeyUsage(
            apiKeyId: row.str('api_key_id') ?? '',
            keyPrefix: row.str('key_prefix') ?? '',
            name: row.str('name') ?? '',
            totalRequests: row.integer('total_requests') ?? 0,
            totalErrors: row.integer('total_errors') ?? 0,
            days: row
                .nestedList('days')
                .map(
                  (day) => ApiKeyUsageDay(
                    day: day.str('day') ?? '',
                    requests: day.integer('requests') ?? 0,
                    errors: day.integer('errors') ?? 0,
                  ),
                )
                .toList(growable: false),
          ),
        )
        .toList(growable: false),
  );
}
