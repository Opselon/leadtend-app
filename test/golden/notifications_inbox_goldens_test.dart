@Tags(['golden'])
library;

// Golden screenshot of the wave 54 notification inbox (light
// mobile) with fixture data (tests only): one unread booking
// notification, one read payment notification, All/Unread
// filter and mark-all-read.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/dashboard/dashboard.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/notifications_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FakeNotificationsRepository implements NotificationsRepository {
  @override
  Future<Result<NotificationInbox>> inbox({
    bool unreadOnly = false,
    int limit = 30,
    int offset = 0,
  }) async => Ok(
    NotificationInbox(
      items: [
        AppNotification(
          id: 'n-1',
          kind: 'booking_requested',
          title: 'New booking request',
          body: 'A customer requested a consultation.',
          linkPath: '/app/bookings',
          createdAt: DateTime(2026, 12, 29, 10),
        ),
        AppNotification(
          id: 'n-2',
          kind: 'payment_succeeded',
          title: 'Payment received',
          body: 'Your invoice was paid.',
          linkPath: '/app/invoices',
          readAt: DateTime(2026, 12, 28, 9),
          createdAt: DateTime(2026, 12, 28, 8),
        ),
      ],
      total: 2,
      unreadTotal: 1,
      limit: limit,
      offset: offset,
    ),
  );

  @override
  Future<Result<int>> unreadCount() async => const Ok(1);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('notification inbox light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = LtTheme.light();
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(
            _FakeNotificationsRepository(),
          ),
          customerDashboardProvider.overrideWith(
            (ref) async =>
                Cached.fresh(BuildCustomerDashboard.call(orders: const [])),
          ),
        ],
        child: MaterialApp.router(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const Scaffold(body: NotificationsPage()),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('New booking request'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/notifications-inbox-mobile-light.png'),
    );
  });
}
