import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';

/// Offline read-cache domain port (issue #14). Pure Dart: no Flutter,
/// network or storage-plugin imports — the data layer implements this.
///
/// Rules that every caller must keep:
/// - Only non-sensitive, read-only models are cached (public catalog,
///   the signed-in customer's own orders/billing/bookings summaries).
/// - Credentials, session tokens, passwords, checkout/contract payloads
///   and staff CRM data (leads, approvals, team, audit) are NEVER cached.
/// - Cached data is always labelled stale in the UI; it is never
///   presented as live. No cache + offline = honest error state.

/// A value plus its provenance: when it was fetched from the backend and
/// whether it is being served from the offline cache ([isStale]).
final class Cached<T> {
  const Cached({
    required this.value,
    required this.fetchedAt,
    required this.isStale,
  });

  factory Cached.fresh(T value, {DateTime? at}) =>
      Cached(value: value, fetchedAt: at ?? DateTime.now(), isStale: false);

  factory Cached.stale(T value, {required DateTime fetchedAt}) =>
      Cached(value: value, fetchedAt: fetchedAt, isStale: true);

  final T value;
  final DateTime fetchedAt;
  final bool isStale;

  Cached<R> map<R>(R Function(T value) transform) =>
      Cached(value: transform(value), fetchedAt: fetchedAt, isStale: isStale);
}

/// Who a cache entry belongs to. Guest/public data and each account are
/// fully isolated; account ids are hashed into storage keys so the raw
/// id never appears in a key name.
final class CacheScope {
  const CacheScope.guest() : _accountId = null;
  const CacheScope.account(String accountId) : _accountId = accountId;

  final String? _accountId;

  bool get isGuest => _accountId == null;

  /// Storage-key segment for this scope.
  String get keySegment =>
      isGuest ? 'guest' : 'account.${_stableHash(_accountId!)}';

  @override
  bool operator ==(Object other) =>
      other is CacheScope && other._accountId == _accountId;

  @override
  int get hashCode => _accountId.hashCode;
}

/// FNV-1a 64-bit, hex. Not a security primitive — it only keeps raw
/// account ids out of storage key names.
String _stableHash(String input) {
  var hash = 0xcbf29ce484222325;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

/// Storage port for last-known JSON read models.
abstract interface class OfflineCache {
  /// Returns the cached payload for [scope]/[key] if present, well-formed
  /// and younger than [maxAge]; otherwise null (expired/corrupt entries
  /// are discarded by the implementation).
  Future<Cached<JsonMap>?> read(
    CacheScope scope,
    String key, {
    required Duration maxAge,
  });

  /// Best-effort write; implementations enforce a size cap and never
  /// throw into the caller.
  Future<void> write(CacheScope scope, String key, JsonMap payload);

  /// Removes every entry belonging to [scope].
  Future<void> clearScope(CacheScope scope);

  /// Removes every account-scoped entry (logout / account switch).
  /// Guest/public entries are kept.
  Future<void> clearAccountScopes();

  /// Removes account entries belonging to anyone other than [keep]
  /// (sign-in: a previous account's data must not linger on device,
  /// while the returning account keeps its own offline cache).
  Future<void> clearOtherAccountScopes(CacheScope keep);
}

/// Cache TTLs: public pricing changes rarely; account data is kept short
/// so a stale view can never linger for days.
abstract final class CacheTtl {
  static const Duration publicCatalog = Duration(days: 7);
  static const Duration accountData = Duration(hours: 48);
}

/// Network-first read with honest offline fallback.
///
/// - Online success: the (sanitized) payload replaces the cache and the
///   result is [Cached.fresh].
/// - Network/server/rate-limit failure: the last-known payload is served
///   as [Cached.stale] with its original fetch time, when one exists.
/// - 401/403: never served from cache (the session/permission is gone)
///   and account entries are wiped; the failure surfaces honestly.
/// - No cache (or no [scope], i.e. account unknown): the failure
///   surfaces — empty/offline is an honest error, never invented data.
Future<Result<Cached<T>>> readThroughCache<T>({
  required OfflineCache? cache,
  required CacheScope? scope,
  required String key,
  required Duration maxAge,
  required Future<Result<JsonMap>> Function() fetch,
  required T Function(JsonMap json) decode,
  JsonMap Function(JsonMap json)? sanitizeForCache,
}) async {
  final result = await fetch();
  final json = result.valueOrNull;
  if (json != null) {
    if (cache != null && scope != null) {
      await cache.write(scope, key, sanitizeForCache?.call(json) ?? json);
    }
    return Ok(Cached.fresh(decode(json)));
  }
  final failure = result.failureOrNull!;
  if (failure is UnauthorizedFailure || failure is ForbiddenFailure) {
    if (cache != null && scope != null && !scope.isGuest) {
      await cache.clearScope(scope);
    }
    return Err(failure);
  }
  final mayServeStale =
      failure is NetworkFailure ||
      failure is ServerFailure ||
      failure is RateLimitFailure;
  if (mayServeStale && cache != null && scope != null) {
    final hit = await cache.read(scope, key, maxAge: maxAge);
    if (hit != null) {
      return Ok(Cached.stale(decode(hit.value), fetchedAt: hit.fetchedAt));
    }
  }
  return Err(failure);
}

/// Allowlist projection: keeps only [fields] of each record in the list
/// at [listKey], plus the page envelope scalars. Used before caching
/// account data so free-text/sensitive fields (requirements, manage
/// URLs, portal links, hashes) never reach local storage.
JsonMap projectPageForCache(
  JsonMap json, {
  required String listKey,
  required Set<String> fields,
}) {
  return {
    for (final scalar in const ['total', 'limit', 'offset'])
      if (json[scalar] != null) scalar: json[scalar],
    listKey: [
      for (final item in json.nestedList(listKey))
        {
          for (final field in fields)
            if (item[field] != null) field: item[field],
        },
    ],
  };
}
