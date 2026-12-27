import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists session cookies in platform secure storage
/// (iOS Keychain, Android Keystore-backed storage, Windows DPAPI).
/// The session cookie is never written to a plaintext file.
final class SecureCookieStore {
  SecureCookieStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
          );

  static const _key = 'leadtend.session_cookies.v1';
  final FlutterSecureStorage _storage;
  Map<String, String>? _cache;

  Future<Map<String, String>> load() async {
    if (_cache != null) return _cache!;
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return _cache = {};
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return _cache = decoded.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        );
      }
    } on Object {
      // Corrupt/unavailable secure storage must not crash the app; the
      // session simply starts signed out.
    }
    return _cache = {};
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
