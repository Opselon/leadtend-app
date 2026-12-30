import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';

/// Persists the pending Google sign-in PKCE verifier in platform
/// secure storage (same options as the session cookie store) so a
/// cold start from the `tech.leadtend.app://auth` deep link can
/// still exchange the one-time code. Short-lived: the browser flow
/// (consent included) must finish within [ttl]; the backend code
/// itself expires 2 minutes after it is issued. Cleared after any
/// success, error, or exchange attempt.
final class PendingGoogleSignInStore {
  PendingGoogleSignInStore([
    FlutterSecureStorage? storage,
    DateTime Function()? clock,
  ]) : _storage =
           storage ??
           const FlutterSecureStorage(
             aOptions: SecureCookieStore.androidOptions,
             iOptions: SecureCookieStore.iosOptions,
           ),
       _clock = clock ?? DateTime.now;

  static const ttl = Duration(minutes: 10);
  static const _key = 'leadtend.google_signin_pending.v1';
  static final _verifierPattern = RegExp(r'^[A-Za-z0-9\-._~]{43,128}$');

  final FlutterSecureStorage _storage;
  final DateTime Function() _clock;

  /// Throws when secure storage is unavailable: starting a flow we
  /// cannot complete (verifier lost) must fail honestly up front.
  Future<void> save(String verifier) => _storage.write(
    key: _key,
    value: jsonEncode({
      'verifier': verifier,
      'expires_at': _clock().add(ttl).millisecondsSinceEpoch,
    }),
  );

  /// The pending verifier, or null when absent, expired, or corrupt
  /// (expired/corrupt entries are removed). Fails closed: any
  /// storage error reads as "no pending flow".
  Future<String?> read() async {
    final String? raw;
    try {
      raw = await _storage.read(key: _key);
    } on Object {
      return null;
    }
    if (raw == null || raw.isEmpty) return null;
    final verifier = _decode(raw);
    if (verifier == null) {
      await clear();
      return null;
    }
    return verifier;
  }

  String? _decode(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    final verifier = decoded['verifier'];
    final expiresAt = decoded['expires_at'];
    if (verifier is! String || expiresAt is! int) return null;
    if (!_verifierPattern.hasMatch(verifier)) return null;
    if (_clock().millisecondsSinceEpoch >= expiresAt) return null;
    return verifier;
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } on Object {
      // Best effort: an undeletable entry still expires via [ttl]
      // and is never honored past it.
    }
  }
}
