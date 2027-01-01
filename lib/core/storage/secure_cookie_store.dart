import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists session cookies in platform secure storage
/// (iOS Keychain, Android Keystore-backed storage, Windows DPAPI).
/// The session cookie is never written to a plaintext file.
///
/// Storage format since flutter_secure_storage 10 (11.x removes the
/// deprecated options outright): on Android the Jetpack
/// `EncryptedSharedPreferences` backend is gone; values are encrypted
/// with AES-GCM under a key wrapped by an RSA-OAEP Android Keystore
/// key. The app shipped the 10.x bridge (10.3.4) first, so values
/// written by 9.x were already migrated to the new ciphers before
/// 11.x dropped the legacy readers. [androidOptions] keeps the
/// plugin's automatic migration enabled (with crash-resistant backup
/// copies) so any not-yet-migrated value still converts on first
/// access and the user stays signed in across the upgrade.
/// iOS keeps the same Keychain item and accessibility, and Windows
/// keeps the same DPAPI-encrypted storage file, so the session
/// survives there too (Windows legacy Credential Manager reads stay
/// off, as in 9.x: this app never wrote pre-DPAPI entries).
/// If a stored value is nevertheless unreadable or corrupt, [load]
/// fails closed to signed-out instead of crashing or looping.
final class SecureCookieStore {
  SecureCookieStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: androidOptions,
            iOptions: iosOptions,
          );

  /// Android options for the session store.
  ///
  /// `migrateOnAlgorithmChange` (the plugin default; a unit test pins
  /// it via `toMap()` so the guarantee cannot silently regress)
  /// migrates any value still on a legacy cipher to the AES-GCM/
  /// RSA-OAEP ciphers on first access; `migrateWithBackup` keeps
  /// backup copies during that one-time migration so a crash
  /// mid-migration cannot lose the session. `resetOnError` stays at
  /// its default (`true`): unrecoverable keystore damage resets the
  /// store and the user signs in again, rather than every read
  /// failing forever. 11.x removed the `encryptedSharedPreferences`
  /// and `sharedPreferencesName` options; this app never set either,
  /// so no namespace switch is involved.
  static const androidOptions = AndroidOptions(migrateWithBackup: true);

  /// iOS options: unchanged across plugin majors so the existing Keychain item
  /// stays readable after the upgrade.
  static const iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock,
  );

  static const _key = 'leadtend.session_cookies.v1';
  final FlutterSecureStorage _storage;
  Map<String, String>? _cache;

  Future<Map<String, String>> load() async {
    if (_cache != null) return _cache!;
    final String? raw;
    try {
      raw = await _storage.read(key: _key);
    } on Object {
      // Unavailable secure storage (e.g. Keychain still locked before
      // first unlock, or a keystore error the plugin could not reset)
      // must not crash the app; the session starts signed out. The
      // failure is deliberately not cached and the stored value is
      // not deleted: a later call in this run may succeed once the
      // platform store becomes available, and a transient error must
      // never wipe a valid session.
      return {};
    }
    if (raw == null || raw.isEmpty) return _cache = {};
    final cookies = _decode(raw);
    if (cookies == null) {
      // Decrypted but corrupt (not the JSON cookie map this app
      // writes): remove it so the user gets a clean sign-in instead
      // of re-reading the same corrupt value on every launch.
      try {
        await _storage.delete(key: _key);
      } on Object {
        // Best effort; the next successful save overwrites it anyway.
      }
      return _cache = {};
    }
    return _cache = cookies;
  }

  static Map<String, String>? _decode(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    final cookies = <String, String>{};
    for (final entry in decoded.entries) {
      final value = entry.value;
      if (value is! String) return null;
      cookies[entry.key.toString()] = value;
    }
    return cookies;
  }

  Future<void> save(Map<String, String> cookies) async {
    _cache = Map.of(cookies);
    try {
      if (cookies.isEmpty) {
        await _storage.delete(key: _key);
      } else {
        await _storage.write(key: _key, value: jsonEncode(cookies));
      }
    } on Object {
      // Keep the in-memory copy for this run; persistence is best-effort
      // when the platform keystore is unavailable.
    }
  }

  Future<void> clear() => save(const {});

  /// Applies `Set-Cookie` header values. Expired/empty cookies are removed.
  Future<void> applySetCookieHeaders(List<String> headers) async {
    if (headers.isEmpty) return;
    final cookies = Map<String, String>.of(await load());
    for (final header in headers) {
      final first = header.split(';').first.trim();
      final eq = first.indexOf('=');
      if (eq <= 0) continue;
      final name = first.substring(0, eq).trim();
      final value = first.substring(eq + 1).trim();
      final lower = header.toLowerCase();
      final expired =
          value.isEmpty ||
          lower.contains('max-age=0') ||
          lower.contains('expires=thu, 01 jan 1970');
      if (expired) {
        cookies.remove(name);
      } else {
        cookies[name] = value;
      }
    }
    await save(cookies);
  }

  Future<String?> cookieHeader() async {
    final cookies = await load();
    if (cookies.isEmpty) return null;
    return cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }
}
