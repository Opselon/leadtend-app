// Developer platform insights: the server-generated public-API
// documentation and per-key usage metering for this workspace.
//
// Reason: API keys and webhooks already live in the profile
// feature; the docs that describe their scopes/events and the
// usage they generate belong beside them, read from the same
// `developer.view` gate. Dependencies: none (pure Dart domain);
// shapes verified against the backend handlers
// (`features/public_api/docs.rs`) and the OpenAPI contract
// (`DeveloperDocsResponse`, `DeveloperUsageResponse`). Both reads
// need `developer.view`, enforced server-side; no step-up (reads
// never step up). Docs text is server-generated from the enforced
// catalogs and is shown verbatim, never paraphrased client-side.

/// One grantable API-key scope as documented by the server.
final class DeveloperScopeDoc {
  const DeveloperScopeDoc({required this.key, required this.description});
  final String key;
  final String description;
}

/// One public-API endpoint as documented by the server. [scope] is
/// null for key-identity endpoints that need no scope.
final class DeveloperEndpointDoc {
  const DeveloperEndpointDoc({
    required this.method,
    required this.path,
    required this.description,
    this.scope,
  });
  final String method;
  final String path;
  final String? scope;
  final String description;
}

/// The full developer documentation payload. Policy texts are
/// server strings shown verbatim; [webhooksConfigured] and
/// [publicApiEnabled] are honest server configuration state.
final class DeveloperDocs {
  const DeveloperDocs({
    required this.apiVersion,
    required this.versionDate,
    required this.basePath,
    required this.authentication,
    required this.versioningPolicy,
    required this.deprecationPolicy,
    required this.rateLimitPolicy,
    required this.webhookSigning,
    required this.webhookRetryPolicy,
    required this.scopes,
    required this.eventTypes,
    required this.endpoints,
    required this.webhooksConfigured,
    required this.publicApiEnabled,
  });

  final String apiVersion;
  final String versionDate;
  final String basePath;
  final String authentication;
  final String versioningPolicy;
  final String deprecationPolicy;
  final String rateLimitPolicy;
  final String webhookSigning;
  final String webhookRetryPolicy;
  final List<DeveloperScopeDoc> scopes;
  final List<String> eventTypes;
  final List<DeveloperEndpointDoc> endpoints;
  final bool webhooksConfigured;
  final bool publicApiEnabled;
}

/// Metered requests/errors for one key on one UTC day.
final class ApiKeyUsageDay {
  const ApiKeyUsageDay({
    required this.day,
    required this.requests,
    required this.errors,
  });

  /// Calendar day as sent by the server (`YYYY-MM-DD`, UTC).
  final String day;
  final int requests;
  final int errors;
}

/// Usage totals for one API key over the requested window. The
/// server includes every workspace key (newest first, cap 200),
/// even keys with no traffic in the window — zero is a real
/// server figure here, not an invented one.
final class ApiKeyUsage {
  const ApiKeyUsage({
    required this.apiKeyId,
    required this.keyPrefix,
    required this.name,
    required this.totalRequests,
    required this.totalErrors,
    required this.days,
  });

  final String apiKeyId;

  /// Display prefix only; cannot authenticate.
  final String keyPrefix;
  final String name;
  final int totalRequests;
  final int totalErrors;
  final List<ApiKeyUsageDay> days;
}

/// Per-key usage for the workspace over [windowDays] days
/// (server-validated 1..90, default 30).
final class DeveloperUsage {
  const DeveloperUsage({required this.windowDays, required this.items});
  final int windowDays;
  final List<ApiKeyUsage> items;

  int get totalRequests =>
      items.fold(0, (sum, item) => sum + item.totalRequests);
  int get totalErrors => items.fold(0, (sum, item) => sum + item.totalErrors);
}
