// SecureCookieStore behavior, including the flutter_secure_storage
// major-upgrade paths (9.x -> 10.x bridge -> 11.x): a session written
// before the upgrade must load after it, and an unreadable/corrupt
// value must fail
// closed to signed-out (never crash, never loop). All cookie values
// here are synthetic test fixtures, never shown in the app.
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';

/// In-memory stand-in for the platform secure storage. [failReads],
/// [failWrites] and [failDeletes] simulate keystore/Keychain errors.
final class _FakeSecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};
  bool failReads = false;
  bool failWrites = false;
  bool failDeletes = false;
  int readCount = 0;
  int deleteCount = 0;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    readCount++;
    if (failReads) throw StateError('keystore unavailable');
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failWrites) throw StateError('keystore unavailable');
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    deleteCount++;
    if (failDeletes) throw StateError('keystore unavailable');
    values.remove(key);
  }
}

void main() {
  group('platform options (session survival across plugin majors)', () {
    test('Android cipher migration stays on under 11.x', () {
      // The app shipped the 10.x bridge before 11.x removed the
      // legacy EncryptedSharedPreferences readers, so stored values
      // are on the AES-GCM/RSA-OAEP ciphers. Keeping both migration
      // flags on converts any straggler instead of losing it;
      // turning either off would sign Android users out.
      final map = SecureCookieStore.androidOptions.toMap();
      expect(map['migrateOnAlgorithmChange'], 'true');
      expect(map['migrateWithBackup'], 'true');
      expect(map['resetOnError'], 'true');
      // Removed in 11.x; this app never set it, so it must stay gone
      // rather than silently reappearing via a downgrade.
      expect(map.containsKey('encryptedSharedPreferences'), isFalse);
      expect(
        map['keyCipherAlgorithm'],
        KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding.name,
      );
      expect(
        map['storageCipherAlgorithm'],
        StorageCipherAlgorithm.AES_GCM_NoPadding.name,
      );
    });

    test('iOS accessibility unchanged so the Keychain item survives', () {
      expect(
        SecureCookieStore.iosOptions.accessibility,
        KeychainAccessibility.first_unlock,
      );
    });
  });

  group('load/save round trip', () {
    test('session written before upgrade loads after it', () async {
      final storage = _FakeSecureStorage()
        ..values['leadtend.session_cookies.v1'] = jsonEncode({
          'session': 'fixture-value',
        });
      final store = SecureCookieStore(storage);
      expect(await store.load(), {'session': 'fixture-value'});
      expect(await store.cookieHeader(), 'session=fixture-value');
    });

    test('save persists and a fresh store reads it back', () async {
      final storage = _FakeSecureStorage();
      await SecureCookieStore(storage).save({'session': 'abc'});
      expect(await SecureCookieStore(storage).load(), {'session': 'abc'});
    });

    test('empty save and clear delete the stored value', () async {
      final storage = _FakeSecureStorage();
      final store = SecureCookieStore(storage);
      await store.save({'session': 'abc'});
      await store.clear();
      expect(storage.values, isEmpty);
      expect(await store.load(), isEmpty);
      expect(await store.cookieHeader(), isNull);
    });

    test('missing value loads as signed out', () async {
      final store = SecureCookieStore(_FakeSecureStorage());
      expect(await store.load(), isEmpty);
    });
  });

  group('corrupt or unreadable stored value', () {
    test('non-JSON value is removed and loads signed out', () async {
      final storage = _FakeSecureStorage()
        ..values['leadtend.session_cookies.v1'] = 'not json {';
      final store = SecureCookieStore(storage);
      expect(await store.load(), isEmpty);
      expect(storage.values, isEmpty);
      // No corrupt-state loop: the next launch sees a clean store and
      // a fresh sign-in can save normally.
      await store.save({'session': 'new'});
      expect(await SecureCookieStore(storage).load(), {'session': 'new'});
    });

    test('JSON that is not a cookie map is removed', () async {
      for (final raw in ['"text"', '42', '["a"]', '{"session":42}']) {
        final storage = _FakeSecureStorage()
          ..values['leadtend.session_cookies.v1'] = raw;
        expect(await SecureCookieStore(storage).load(), isEmpty, reason: raw);
        expect(storage.values, isEmpty, reason: raw);
      }
    });

    test('corrupt value with failing delete still loads signed out', () async {
      final storage = _FakeSecureStorage()
        ..values['leadtend.session_cookies.v1'] = 'not json {'
        ..failDeletes = true;
      expect(await SecureCookieStore(storage).load(), isEmpty);
    });

    test('read error signs out without deleting or caching failure', () async {
      final storage = _FakeSecureStorage()
        ..values['leadtend.session_cookies.v1'] = jsonEncode({
          'session': 'fixture-value',
        })
        ..failReads = true;
      final store = SecureCookieStore(storage);
      expect(await store.load(), isEmpty);
      // A transient error (e.g. Keychain locked before first unlock)
      // must not wipe the session, and the next call retries.
      expect(storage.deleteCount, 0);
      storage.failReads = false;
      expect(await store.load(), {'session': 'fixture-value'});
      expect(storage.readCount, 2);
    });
  });

  group('write failures', () {
    test('failed write keeps the in-memory session for this run', () async {
      final storage = _FakeSecureStorage()..failWrites = true;
      final store = SecureCookieStore(storage);
      await store.save({'session': 'abc'});
      expect(await store.cookieHeader(), 'session=abc');
    });

    test('failed delete on clear does not throw', () async {
      final storage = _FakeSecureStorage()..failDeletes = true;
      final store = SecureCookieStore(storage);
      await store.save({'session': 'abc'});
      await store.clear();
      expect(await store.load(), isEmpty);
    });
  });

  group('Set-Cookie handling', () {
    test('applies, replaces and expires cookies', () async {
      final storage = _FakeSecureStorage();
      final store = SecureCookieStore(storage);
      await store.applySetCookieHeaders([
        'session=abc; Path=/; HttpOnly',
        'csrf=xyz; Path=/',
      ]);
      expect(await store.cookieHeader(), 'session=abc; csrf=xyz');
      await store.applySetCookieHeaders(['session=; Max-Age=0; Path=/']);
      expect(await store.cookieHeader(), 'csrf=xyz');
      await store.applySetCookieHeaders([
        'csrf=gone; Expires=Thu, 01 Jan 1970 00:00:00 GMT',
      ]);
      expect(await store.cookieHeader(), isNull);
      expect(storage.values, isEmpty);
    });

    test('malformed headers are ignored', () async {
      final store = SecureCookieStore(_FakeSecureStorage());
      await store.applySetCookieHeaders(['no-equals-sign', '=orphan']);
      expect(await store.load(), isEmpty);
    });
  });
}
