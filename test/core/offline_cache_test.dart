// Offline read cache (issue #14): store behavior, repository
// read-through semantics, sanitization and the staleness banner.
// All data here is synthetic test fixture data, never shown in the app.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/cache/cache.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/billing/data/datasources/billing_remote_datasource.dart';
import 'package:leadtend_app/features/billing/data/repositories/billing_repository_impl.dart';
import 'package:leadtend_app/features/orders/data/datasources/orders_remote_datasource.dart';
import 'package:leadtend_app/features/orders/data/repositories/orders_repository_impl.dart';
import 'package:leadtend_app/features/services/data/datasources/services_remote_datasource.dart';
import 'package:leadtend_app/features/services/data/repositories/services_repository_impl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dio adapter stub behind the real ApiClient: [online] toggles a
/// connection error (mapped to NetworkFailure by ApiClient), [status]
/// and [body] shape the response envelope.
final class _FakeAdapter implements HttpClientAdapter {
  bool online = true;
  int status = 200;
  Object? body = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!online) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _api(_FakeAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example.invalid',
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late SharedPrefsOfflineCache cache;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime.utc(2026, 12, 27, 12);
    cache = SharedPrefsOfflineCache(clock: () => now);
  });

  group('SharedPrefsOfflineCache', () {
    test('round-trip returns stale-labelled payload with fetch time', () async {
      await cache.write(const CacheScope.guest(), 'k', {'a': 1});
      final hit = await cache.read(
        const CacheScope.guest(),
        'k',
        maxAge: const Duration(days: 1),
      );
      expect(hit, isNotNull);
      expect(hit!.isStale, isTrue);
      expect(hit.value['a'], 1);
      expect(hit.fetchedAt.toUtc(), now);
    });

    test('TTL expiry discards the entry', () async {
      await cache.write(const CacheScope.guest(), 'k', {'a': 1});
      now = now.add(const Duration(hours: 49));
      final hit = await cache.read(
        const CacheScope.guest(),
        'k',
        maxAge: CacheTtl.accountData,
      );
      expect(hit, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys().where((k) => k.contains('offline_cache')),
        isEmpty,
      );
    });

    test('corrupt and wrong-schema entries are discarded safely', () async {
      final prefs = await SharedPreferences.getInstance();
      await cache.write(const CacheScope.guest(), 'good', {'a': 1});
      final key = prefs.getKeys().single;
      await prefs.setString(key, 'not json{{{');
      expect(
        await cache.read(
          const CacheScope.guest(),
          'good',
          maxAge: const Duration(days: 1),
        ),
        isNull,
      );
      await prefs.setString(
        key,
        jsonEncode({
          'v': 99,
          'fetched_at': now.toIso8601String(),
          'payload': <String, Object?>{},
        }),
      );
      expect(
        await cache.read(
          const CacheScope.guest(),
          'good',
          maxAge: const Duration(days: 1),
        ),
        isNull,
      );
      expect(prefs.getString(key), isNull);
    });

    test('per-account isolation and guest separation', () async {
      const alice = CacheScope.account('alice-id');
      const bob = CacheScope.account('bob-id');
      await cache.write(alice, 'orders', {'who': 'alice'});
      await cache.write(const CacheScope.guest(), 'catalog', {'who': 'guest'});
      expect(
        await cache.read(bob, 'orders', maxAge: const Duration(days: 1)),
        isNull,
      );
      expect(
        (await cache.read(
          alice,
          'orders',
          maxAge: const Duration(days: 1),
        ))!.value['who'],
        'alice',
      );
      // Raw account id never appears in a storage key.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().any((k) => k.contains('alice-id')), isFalse);
    });

    test('logout wipe removes account entries, keeps guest', () async {
      await cache.write(const CacheScope.account('a'), 'orders', {'x': 1});
      await cache.write(const CacheScope.account('b'), 'orders', {'x': 2});
      await cache.write(const CacheScope.guest(), 'catalog', {'x': 3});
      await cache.clearAccountScopes();
      expect(
        await cache.read(
          const CacheScope.account('a'),
          'orders',
          maxAge: const Duration(days: 1),
        ),
        isNull,
      );
      expect(
        await cache.read(
          const CacheScope.guest(),
          'catalog',
          maxAge: const Duration(days: 1),
        ),
        isNotNull,
      );
    });

    test('sign-in wipe keeps own entries, removes other accounts', () async {
      await cache.write(const CacheScope.account('a'), 'orders', {'x': 1});
      await cache.write(const CacheScope.account('b'), 'orders', {'x': 2});
      await cache.clearOtherAccountScopes(const CacheScope.account('a'));
      expect(
        await cache.read(
          const CacheScope.account('a'),
          'orders',
          maxAge: const Duration(days: 1),
        ),
        isNotNull,
      );
      expect(
        await cache.read(
          const CacheScope.account('b'),
          'orders',
          maxAge: const Duration(days: 1),
        ),
        isNull,
      );
    });

    test('oversized payloads are not stored', () async {
      await cache.write(const CacheScope.guest(), 'big', {
        'blob': 'x' * (SharedPrefsOfflineCache.maxEntryBytes + 1),
      });
      expect(
        await cache.read(
          const CacheScope.guest(),
          'big',
          maxAge: const Duration(days: 1),
        ),
        isNull,
      );
    });
  });

  group('readThroughCache via repositories', () {
    test(
      'online success writes cache; offline serves stale labelled',
      () async {
        final adapter = _FakeAdapter()
          ..body = {
            'items': [
              {'service_code': 'seo', 'service_name': 'SEO'},
            ],
            'total': 1,
            'limit': 200,
            'offset': 0,
          };
        final repo = ServicesRepositoryImpl(
          ServicesRemoteDataSource(_api(adapter)),
          cache: cache,
        );
        final fresh = await repo.catalog();
        expect(fresh.valueOrNull!.isStale, isFalse);
        adapter.online = false;
        final stale = await repo.catalog();
        expect(stale.valueOrNull!.isStale, isTrue);
        expect(stale.valueOrNull!.value.items.single.code, 'seo');
        expect(stale.valueOrNull!.fetchedAt.toUtc(), now);
      },
    );

    test(
      'offline with empty cache is an honest error, never invented',
      () async {
        final adapter = _FakeAdapter()..online = false;
        final repo = ServicesRepositoryImpl(
          ServicesRemoteDataSource(_api(adapter)),
          cache: cache,
        );
        final result = await repo.catalog();
        expect(result.isOk, isFalse);
        expect(result.failureOrNull, isA<NetworkFailure>());
      },
    );

    test('401 never serves cache and wipes the account scope', () async {
      final adapter = _FakeAdapter()
        ..body = {'items': <Object?>[], 'total': 0, 'limit': 200, 'offset': 0};
      final repo = OrdersRepositoryImpl(
        OrdersRemoteDataSource(_api(adapter)),
        cache: cache,
        accountId: () => 'user-1',
      );
      expect((await repo.list()).isOk, isTrue);
      adapter
        ..status = 401
        ..body = {
          'error': {'code': 'unauthorized', 'message': 'session expired'},
        };
      final result = await repo.list();
      expect(result.failureOrNull, isA<UnauthorizedFailure>());
      expect(
        await cache.read(
          const CacheScope.account('user-1'),
          'orders.list.100.0',
          maxAge: const Duration(days: 1),
        ),
        isNull,
      );
    });

    test('unknown account never reads or writes account cache', () async {
      final adapter = _FakeAdapter()
        ..body = {'items': <Object?>[], 'total': 0, 'limit': 200, 'offset': 0};
      final repo = OrdersRepositoryImpl(
        OrdersRemoteDataSource(_api(adapter)),
        cache: cache,
        accountId: () => null,
      );
      expect((await repo.list()).isOk, isTrue);
      adapter.online = false;
      expect((await repo.list()).isOk, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().where((k) => k.contains('account.')), isEmpty);
    });

    test('orders cache excludes free-text and contract hash', () async {
      final adapter = _FakeAdapter()
        ..body = {
          'items': [
            {
              'id': 'o1',
              'service_code': 'seo',
              'status': 'paid',
              'requirements': 'secret brief',
              'refund_reason': 'private',
              'contract_hash': 'abc123',
              'customization': {'note': 'private'},
            },
          ],
          'total': 1,
          'limit': 200,
          'offset': 0,
        };
      final repo = OrdersRepositoryImpl(
        OrdersRemoteDataSource(_api(adapter)),
        cache: cache,
        accountId: () => 'user-1',
      );
      await repo.list(limit: 200);
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getKeys().map(prefs.getString).join();
      expect(raw.contains('secret brief'), isFalse);
      expect(raw.contains('abc123'), isFalse);
      expect(raw.contains('private'), isFalse);
      expect(raw.contains('seo'), isTrue);
    });

    test('billing cache never stores the customer portal URL', () async {
      final adapter = _FakeAdapter()
        ..body = {
          'invoices': [
            {'id': 'i1', 'status': 'paid', 'total_minor': 5000},
          ],
          'payments': <Object?>[],
          'subscriptions': <Object?>[],
          'customer_portal_url': 'https://portal.example/secret-token',
        };
      final repo = BillingRepositoryImpl(
        BillingRemoteDataSource(_api(adapter)),
        cache: cache,
        accountId: () => 'user-1',
      );
      final fresh = await repo.billing();
      expect(fresh.valueOrNull!.value.customerPortalUrl, isNotNull);
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getKeys().map(prefs.getString).join();
      expect(raw.contains('secret-token'), isFalse);
      expect(raw.contains('customer_portal_url'), isFalse);
    });
  });

  group('StaleDataBanner', () {
    test('message names the fetch time and age, never claims live', () {
      final fetched = DateTime(2026, 12, 27, 9, 30);
      final message = StaleDataBanner.messageFor(
        fetched,
        now: DateTime(2026, 12, 27, 12, 30),
      );
      expect(message, contains('Offline — showing data from'));
      expect(message, contains('3 hours ago'));
      expect(message, contains('may be out of date'));
    });

    testWidgets('renders offline label and retry action', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StaleDataBanner(
              fetchedAt: DateTime.now().subtract(const Duration(hours: 2)),
              onRetry: () => retried = true,
            ),
          ),
        ),
      );
      expect(
        find.textContaining('Offline — showing data from'),
        findsOneWidget,
      );
      expect(find.textContaining('2 hours ago'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);
    });
  });
}
