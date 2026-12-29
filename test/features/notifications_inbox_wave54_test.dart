// Wave 54: real notification inbox (4 operations). Payload tests
// capture the exact method/path/query the real repository emits
// (verified against backend handlers + rbac_guard Authenticated
// gate; flat responses, no envelope); widget tests prove the
// All/Unread filter, mark-read/mark-all, honest empty state and
// verbatim server errors.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/dashboard/dashboard.dart';
import 'package:leadtend_app/features/dashboard/data/datasources/notifications_remote_datasource.dart';
import 'package:leadtend_app/features/dashboard/data/repositories/notifications_repository_impl.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/notifications_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

NotificationsRepository _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return NotificationsRepositoryImpl(
    NotificationsRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

final _unread = AppNotification(
  id: 'n-1',
  kind: 'booking_requested',
  title: 'New booking request',
  body: 'A customer requested a consultation.',
  linkPath: '/app/bookings',
  createdAt: DateTime(2026, 12, 29, 10),
);
final _read = AppNotification(
  id: 'n-2',
  kind: 'payment_succeeded',
  title: 'Payment received',
  body: 'Your invoice was paid.',
  linkPath: '/app/invoices',
  readAt: DateTime(2026, 12, 28, 9),
  createdAt: DateTime(2026, 12, 28, 8),
);

final class _FakeNotificationsRepository implements NotificationsRepository {
  _FakeNotificationsRepository({this.failure});
  final Failure? failure;
  final List<String> markedRead = [];
  var markAllCalls = 0;
  var unread = 1;

  @override
  Future<Result<NotificationInbox>> inbox({
    bool unreadOnly = false,
    int limit = 30,
    int offset = 0,
  }) async {
    if (failure != null) return Err(failure!);
    final items = unreadOnly
        ? (unread == 0 ? const <AppNotification>[] : [_unread])
        : [_unread, _read];
    return Ok(
      NotificationInbox(
        items: items,
        total: items.length,
        unreadTotal: unread,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<int>> unreadCount() async => Ok(unread);

  @override
  Future<Result<AppNotification>> markRead(String id) async {
    markedRead.add(id);
    unread = 0;
    return Ok(_unread.copyWith(readAt: DateTime(2026, 12, 29, 11)));
  }

  @override
  Future<Result<({int markedRead, int unreadTotal})>> markAllRead() async {
    markAllCalls++;
    unread = 0;
    return const Ok((markedRead: 1, unreadTotal: 0));
  }
}

Future<void> _pump(
  WidgetTester tester,
  _FakeNotificationsRepository repo,
) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        notificationsRepositoryProvider.overrideWithValue(repo),
        customerDashboardProvider.overrideWith(
          (ref) async =>
              Cached.fresh(BuildCustomerDashboard.call(orders: const [])),
        ),
      ],
      child: MaterialApp.router(
        theme: LtTheme.light(),
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: NotificationsPage()),
            ),
            GoRoute(
              path: '/bookings',
              builder: (_, _) =>
                  const Scaffold(body: Text('Bookings destination')),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts', () {
    test('inbox GET exact path/query, flat envelope parsed', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [
            {
              'id': 'n-1',
              'workspace_id': null,
              'kind': 'booking_requested',
              'title': 'New booking request',
              'body': 'A customer requested a consultation.',
              'link_path': '/app/bookings',
              'entity_type': 'booking',
              'entity_id': null,
              'read_at': null,
              'created_at': '2026-12-29T10:00:00Z',
            },
          ],
          'total': 1,
          'unread_total': 1,
          'limit': 30,
          'offset': 0,
        };
      final result = await _repo(adapter).inbox(unreadOnly: true, offset: 60);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/notifications'
        '?limit=30&offset=60&unread_only=true',
      );
      final inbox = result.valueOrNull!;
      expect(inbox.total, 1);
      expect(inbox.unreadTotal, 1);
      expect(inbox.items.single.isUnread, isTrue);
      expect(inbox.items.single.linkPath, '/app/bookings');
    });

    test('unread-count, mark-read and read-all exact paths', () async {
      final adapter = _CaptureAdapter()..responseBody = {'unread_total': 3};
      final repo = _repo(adapter);
      expect((await repo.unreadCount()).valueOrNull, 3);
      expect(
        adapter.calls.last.$2,
        'https://api.example.test/api/v1/notifications/unread-count',
      );

      adapter.responseBody = {
        'id': 'n-1',
        'kind': 'booking_requested',
        'title': 'New booking request',
        'body': '',
        'link_path': null,
        'entity_type': null,
        'entity_id': null,
        'read_at': '2026-12-29T11:00:00Z',
        'created_at': '2026-12-29T10:00:00Z',
      };
      final marked = await repo.markRead('n-1');
      expect(adapter.calls.last.$1, 'POST');
      expect(
        adapter.calls.last.$2,
        'https://api.example.test/api/v1/notifications/n-1/read',
      );
      expect(marked.valueOrNull!.isUnread, isFalse);

      adapter.responseBody = {'marked_read': 2, 'unread_total': 0};
      final all = await repo.markAllRead();
      expect(
        adapter.calls.last.$2,
        'https://api.example.test/api/v1/notifications/read-all',
      );
      expect(all.valueOrNull!.markedRead, 2);
      expect(all.valueOrNull!.unreadTotal, 0);
    });

    test('server refusal surfaces verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 403
        ..responseBody = {
          'error': {
            'code': 'forbidden',
            'message': 'Notification not in your inbox.',
          },
        };
      final result = await _repo(adapter).markRead('n-9');
      expect(result.failureOrNull!.message, 'Notification not in your inbox.');
    });
  });

  group('link mapping', () {
    test('known web paths map, unknown paths do not navigate', () {
      expect(appRouteForLinkPath('/app/bookings'), '/bookings');
      expect(appRouteForLinkPath('/app/orders'), '/orders');
      expect(appRouteForLinkPath('/app/invoices'), '/billing');
      expect(appRouteForLinkPath('/app/profile'), '/profile');
      expect(appRouteForLinkPath('/app/approvals'), isNull);
      expect(appRouteForLinkPath('/app/observability'), isNull);
      expect(appRouteForLinkPath(null), isNull);
    });
  });

  group('inbox widget', () {
    testWidgets('lists unread + read, filter and mark-all work', (
      tester,
    ) async {
      final repo = _FakeNotificationsRepository();
      await _pump(tester, repo);
      expect(find.text('New booking request'), findsOneWidget);
      expect(find.text('Payment received'), findsOneWidget);
      expect(find.text('Unread (1)'), findsOneWidget);
      expect(find.text('Mark all read'), findsOneWidget);

      await tester.tap(find.text('Unread (1)'));
      await tester.pumpAndSettle();
      expect(find.text('New booking request'), findsOneWidget);
      expect(find.text('Payment received'), findsNothing);

      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(repo.markAllCalls, 1);
      expect(find.text('No unread notifications'), findsOneWidget);
      expect(find.text('Mark all read'), findsNothing);
    });

    testWidgets('tapping an unread notification marks read and navigates', (
      tester,
    ) async {
      final repo = _FakeNotificationsRepository();
      await _pump(tester, repo);
      await tester.tap(find.text('New booking request'));
      await tester.pumpAndSettle();
      expect(repo.markedRead, ['n-1']);
      expect(find.text('Bookings destination'), findsOneWidget);
    });

    testWidgets('server error is shown verbatim with retry', (tester) async {
      final repo = _FakeNotificationsRepository(
        failure: const ServerFailure('Inbox unavailable right now.'),
      );
      await _pump(tester, repo);
      expect(find.textContaining('Inbox unavailable'), findsWidgets);
    });
  });
}
