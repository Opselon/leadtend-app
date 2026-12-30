// Pure-Dart webhook entities (wave 60): workspace webhook
// endpoints for the public API.
//
// Shapes verified against the backend handler
// (`apps/api/src/features/public_api/webhooks.rs`): flat list
// `{items, total}` (cap 200, newest first), create/rotate return
// `{endpoint, signing_secret}` with the secret exactly once,
// PATCH returns the flat endpoint, delete is 204, test/replay
// return 202 `{event_id, delivery_id, status}`, deliveries are
// `{items, total, limit, offset}`. Reads need `developer.view`;
// every mutation needs `developer.manage` plus a fresh step-up
// (middleware), all enforced server-side. The signing secret is
// never cached, logged or stored by the client — it is shown
// once and dropped.

/// One subscribable event from the server's closed catalog
/// (`crates/domain/src/public_api.rs`). Unknown event types are
/// rejected by the server.
final class WebhookEventType {
  const WebhookEventType(this.key, this.description);
  final String key;
  final String description;
}

const webhookEventCatalog = <WebhookEventType>[
  WebhookEventType('lead.created', 'A new lead arrives in the workspace'),
  WebhookEventType('lead.updated', 'A lead record changes'),
  WebhookEventType('lead.status_changed', 'A lead moves to another status'),
  WebhookEventType('api_key.created', 'An API key is created'),
  WebhookEventType('api_key.revoked', 'An API key is revoked'),
  WebhookEventType('webhook.test', 'Test pings sent from this screen'),
];

/// Delivery statuses the server reports / accepts as a filter.
const webhookDeliveryStatuses = <String>[
  'pending',
  'delivering',
  'succeeded',
  'dead',
];

/// Server bounds, mirrored for form validation only — the server
/// re-validates (including public-host checks the client cannot
/// prove) and its refusal surfaces verbatim.
abstract final class WebhookRules {
  static const maxNameLength = 120;
  static const maxUrlLength = 2048;
  static const maxGraceHours = 72;
  static const defaultGraceHours = 24;

  /// Mirrors the server's URL shape rules: HTTPS only, a host,
  /// default port 443 only, no credentials, no fragment.
  static String? urlError(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return 'Enter the HTTPS URL that receives events.';
    if (url.length > maxUrlLength) {
      return 'URL must be at most $maxUrlLength characters.';
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      return 'URL must start with https:// — plain HTTP is refused.';
    }
    if (uri.host.isEmpty) return 'URL needs a public host name.';
    if (uri.userInfo.isNotEmpty) {
      return 'URL must not contain credentials.';
    }
    if (uri.hasFragment) return 'URL must not contain a #fragment.';
    if (uri.hasPort && uri.port != 443) {
      return 'Only the default HTTPS port (443) is allowed.';
    }
    return null;
  }
}

/// One endpoint. Never carries the signing secret.
final class WebhookEndpoint {
  const WebhookEndpoint({
    required this.id,
    required this.name,
    required this.url,
    required this.eventTypes,
    required this.enabled,
    required this.secretVersion,
    required this.consecutiveFailures,
    this.disabledReason,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String url;
  final List<String> eventTypes;
  final bool enabled;

  /// Bumped on every secret rotation.
  final int secretVersion;

  /// Failed deliveries in a row; re-enabling resets it server-side.
  final int consecutiveFailures;

  /// Why the server auto-disabled the endpoint, when it did.
  final String? disabledReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

final class WebhookEndpointList {
  const WebhookEndpointList({required this.items, required this.total});

  /// Server caps the list at 200 rows; [total] is the true count.
  final List<WebhookEndpoint> items;
  final int total;
}

/// Create/rotate result: the raw [signingSecret] is shown exactly
/// once, then dropped. It must never be cached, logged or
/// persisted.
final class WebhookEndpointSecret {
  const WebhookEndpointSecret({
    required this.endpoint,
    required this.signingSecret,
  });
  final WebhookEndpoint endpoint;
  final String signingSecret;
}

final class CreateWebhookInput {
  const CreateWebhookInput({
    required this.name,
    required this.url,
    required this.eventTypes,
  });
  final String name;
  final String url;
  final List<String> eventTypes;
}

/// Partial update; null fields are left unchanged server-side.
final class UpdateWebhookInput {
  const UpdateWebhookInput({
    this.name,
    this.url,
    this.eventTypes,
    this.enabled,
  });
  final String? name;
  final String? url;
  final List<String>? eventTypes;
  final bool? enabled;
}

/// One delivery attempt record from the delivery log.
final class WebhookDelivery {
  const WebhookDelivery({
    required this.id,
    required this.endpointId,
    required this.eventId,
    required this.eventType,
    required this.status,
    required this.attempts,
    this.nextAttemptAt,
    this.lastStatusCode,
    this.lastError,
    this.deliveredAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String endpointId;
  final String eventId;
  final String eventType;

  /// `pending` | `delivering` | `succeeded` | `dead`.
  final String status;
  final int attempts;
  final DateTime? nextAttemptAt;
  final int? lastStatusCode;
  final String? lastError;
  final DateTime? deliveredAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Only dead deliveries can be replayed (409 otherwise).
  bool get isDead => status == 'dead';
}

final class WebhookDeliveryList {
  const WebhookDeliveryList({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });
  final List<WebhookDelivery> items;
  final int total;
  final int limit;
  final int offset;
}

/// Test-ping / replay acknowledgement (202).
final class WebhookQueued {
  const WebhookQueued({
    required this.eventId,
    required this.deliveryId,
    required this.status,
  });
  final String eventId;
  final String deliveryId;
  final String status;
}
