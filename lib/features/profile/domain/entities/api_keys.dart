// Pure-Dart API-key entities (wave 58): workspace API keys for the
// public API.
//
// Shapes verified against the backend handler
// (`apps/api/src/features/public_api/keys.rs`): flat list
// `{items, total}` (metadata only), create/rotate return
// `{key, secret}` with the raw secret exactly once, revoke returns
// the flat key, delete is 204. Reads need `developer.view`;
// create/rotate/revoke/delete need `developer.manage` plus a
// fresh step-up (middleware), all enforced server-side. The
// secret is never cached, logged or stored by the client — it is
// shown once and dropped.

/// One grantable scope from the server's closed catalog
/// (`crates/domain/src/public_api.rs` API_SCOPES). Unknown scopes
/// are rejected by the server at creation.
final class ApiKeyScope {
  const ApiKeyScope(this.key, this.description);
  final String key;
  final String description;
}

const apiKeyScopeCatalog = <ApiKeyScope>[
  ApiKeyScope('leads:read', 'List and read leads in the workspace'),
  ApiKeyScope('leads:write', 'Create leads in the workspace'),
  ApiKeyScope('accounts:read', 'List accounts in the workspace'),
  ApiKeyScope('contacts:read', 'List contacts in the workspace'),
  ApiKeyScope('tasks:read', 'List follow-up tasks in the workspace'),
  ApiKeyScope('usage:read', "Read this key's own usage metering"),
];

/// Server bounds, mirrored for form validation only — the server
/// re-validates and its refusal surfaces verbatim.
abstract final class ApiKeyRules {
  static const minExpiryDays = 1;
  static const maxExpiryDays = 365;
  static const defaultExpiryDays = 90;
  static const minRateLimit = 10;
  static const maxRateLimit = 10000;
  static const defaultRateLimit = 600;
  static const maxGraceHours = 72;
  static const defaultGraceHours = 24;
  static const maxNameLength = 120;
}

/// Metadata for one key. Never carries the secret.
final class ApiKeyInfo {
  const ApiKeyInfo({
    required this.id,
    required this.name,
    required this.keyPrefix,
    required this.scopes,
    required this.rateLimitPerMinute,
    required this.status,
    this.expiresAt,
    this.revokedAt,
    this.lastUsedAt,
    this.createdAt,
  });

  final String id;
  final String name;

  /// Display prefix only (e.g. `lt_live_ab12cd34`); cannot
  /// authenticate.
  final String keyPrefix;
  final List<String> scopes;
  final int rateLimitPerMinute;

  /// `active` | `expired` | `revoked` (derived server-side).
  final String status;
  final DateTime? expiresAt;
  final DateTime? revokedAt;
  final DateTime? lastUsedAt;
  final DateTime? createdAt;

  bool get isRevoked => status == 'revoked' || revokedAt != null;
}

final class ApiKeyList {
  const ApiKeyList({required this.items, required this.total});

  /// Server caps the list at 200 rows; [total] is the true count.
  final List<ApiKeyInfo> items;
  final int total;
}

/// Create/rotate result: the raw [secret] is shown exactly once,
/// then dropped. It must never be cached, logged or persisted.
final class ApiKeySecret {
  const ApiKeySecret({required this.key, required this.secret});
  final ApiKeyInfo key;
  final String secret;
}

final class CreateApiKeyInput {
  const CreateApiKeyInput({
    required this.name,
    required this.scopes,
    required this.expiresInDays,
    required this.rateLimitPerMinute,
  });
  final String name;
  final List<String> scopes;
  final int expiresInDays;
  final int rateLimitPerMinute;
}
