import 'dart:convert';

import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [OfflineCache] backed by SharedPreferences (already a dependency;
/// secure storage stays reserved for the session cookie only — bulk
/// read-model cache never goes there).
///
/// Envelope: `{v: 1, fetched_at: <iso8601>, payload: {...}}`.
/// Schema mismatch, corruption, expiry or an implausible future
/// timestamp discards the entry safely. Entries over [maxEntryBytes]
/// are not stored. All operations are best-effort and never throw.
final class SharedPrefsOfflineCache implements OfflineCache {
  SharedPrefsOfflineCache({
    Future<SharedPreferences> Function()? prefs,
    DateTime Function()? clock,
  }) : _prefs = prefs ?? SharedPreferences.getInstance,
       _clock = clock ?? DateTime.now;

  static const int schemaVersion = 1;
  static const int maxEntryBytes = 512 * 1024;
  static const String _prefix = 'offline_cache.v$schemaVersion.';

  final Future<SharedPreferences> Function() _prefs;
  final DateTime Function() _clock;

  String _storageKey(CacheScope scope, String key) =>
      '$_prefix${scope.keySegment}.$key';

  @override
  Future<Cached<JsonMap>?> read(
    CacheScope scope,
    String key, {
    required Duration maxAge,
  }) async {
    final storageKey = _storageKey(scope, key);
    try {
      final prefs = await _prefs();
      final raw = prefs.getString(storageKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return await _discard(prefs, storageKey);
      final envelope = asJsonMap(decoded);
      final fetchedAt = envelope.date('fetched_at');
      final payload = envelope['payload'];
      if (envelope.integer('v') != schemaVersion ||
          fetchedAt == null ||
          payload is! Map) {
        return await _discard(prefs, storageKey);
      }
      final age = _clock().difference(fetchedAt);
      // Expired, or timestamped implausibly in the future (clock skew /
      // tampering): never serve it as "last known".
      if (age > maxAge || age < const Duration(minutes: -5)) {
        return await _discard(prefs, storageKey);
      }
      return Cached.stale(asJsonMap(payload), fetchedAt: fetchedAt);
    } on Object {
      return null;
    }
  }

  Future<Null> _discard(SharedPreferences prefs, String storageKey) async {
    await prefs.remove(storageKey);
    return null;
  }

  @override
  Future<void> write(CacheScope scope, String key, JsonMap payload) async {
    try {
      final encoded = jsonEncode({
        'v': schemaVersion,
        'fetched_at': _clock().toUtc().toIso8601String(),
        'payload': payload,
      });
      if (encoded.length > maxEntryBytes) return;
      final prefs = await _prefs();
      await prefs.setString(_storageKey(scope, key), encoded);
    } on Object {
      // Best-effort: a failed cache write must not fail the read.
    }
  }

  @override
  Future<void> clearScope(CacheScope scope) =>
      _clearPrefix('$_prefix${scope.keySegment}.');

  @override
  Future<void> clearAccountScopes() => _clearPrefix('${_prefix}account.');

  @override
  Future<void> clearOtherAccountScopes(CacheScope keep) async {
    try {
      final prefs = await _prefs();
      final keepPrefix = '$_prefix${keep.keySegment}.';
      for (final key in prefs.getKeys().where(
        (k) => k.startsWith('${_prefix}account.') && !k.startsWith(keepPrefix),
      )) {
        await prefs.remove(key);
      }
    } on Object {
      // Best-effort; scope isolation still prevents cross-account reads.
    }
  }

  Future<void> _clearPrefix(String prefix) async {
    try {
      final prefs = await _prefs();
      for (final key in prefs.getKeys().where((k) => k.startsWith(prefix))) {
        await prefs.remove(key);
      }
    } on Object {
      // Best-effort wipe; scope isolation still prevents cross-account
      // reads even if a removal fails.
    }
  }
}
