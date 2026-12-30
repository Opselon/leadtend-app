// Wave 63 Android navigation: the unread badge must render on the
// phone bottom bar (it was missing in the >4-destination branch,
// which is always the signed-in phone case), staff primary slots go
// to CRM/Operations, and the More sheet is sectioned.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/design_system/motion.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/notifications_controller.dart';
import 'package:material_ui/material_ui.dart';

Session _session(List<String> permissions, {String roleKey = 'customer'}) {
  return Session(
    user: const AppUser(
      id: 'u1',
      email: 'user@example.com',
      displayName: 'Test User',
    ),
    workspace: const Workspace(id: 'w1', name: 'WS', slug: 'ws'),
    role: roleKey,
    roleKey: roleKey,
    roleName: roleKey,
    capabilities: Capabilities(
      roleKey: roleKey,
      roleName: roleKey,
      permissions: [
        for (final key in permissions)
          GrantedPermission(key: key, scope: 'own'),
      ],
    ),
  );
}

Future<void> _pumpPhone(WidgetTester tester, Session session) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const Scaffold(body: Text('home')),
          ),
          GoRoute(
            path: '/:rest(.*)',
            builder: (context, state) => const Scaffold(body: Text('page')),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWithValue(session),
        unreadNotificationCountProvider.overrideWith((ref) async => 7),
      ],
      child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('multiplied scaler preserves the platform nonlinear curve', () {
    const scaler = LtMultipliedTextScaler(_NonlinearScaler(), 1.15);
    // Small text keeps the platform 2x curve, large text 1.2x;
    // a flattened linear scaler would apply one factor to both.
    expect(scaler.scale(10), closeTo(23, 0.001));
    expect(scaler.scale(30), closeTo(41.4, 0.001));
  });

  testWidgets('customer phone bar shows the unread badge', (tester) async {
    await _pumpPhone(
      tester,
      _session([
        Perm.ordersView,
        Perm.customerProfileView,
        Perm.customerBillingView,
      ]),
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    // The badge count renders on the phone bar, not only sidebar/rail.
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('staff primary slots are Home, CRM, Operations, Activity', (
    tester,
  ) async {
    await _pumpPhone(
      tester,
      _session([
        Perm.dashboardView,
        Perm.approvalsView,
        Perm.customerProfileView,
      ], roleKey: 'admin'),
    );
    final bar = find.byType(NavigationBar);
    for (final label in ['Home', 'CRM', 'Operations', 'Activity', 'More']) {
      expect(
        find.descendant(of: bar, matching: find.text(label)),
        findsOneWidget,
        reason: '$label is a primary phone destination for staff',
      );
    }
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('More sheet is sectioned with badge and selection', (
    tester,
  ) async {
    await _pumpPhone(
      tester,
      _session([
        Perm.dashboardView,
        Perm.approvalsView,
        Perm.customerProfileView,
      ], roleKey: 'admin'),
    );
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('All sections'), findsOneWidget);
    expect(find.text('CRM'), findsWidgets);
    expect(find.text('ACCOUNT'), findsOneWidget);
    // Badge also inside the sheet (bar badge + sheet badge).
    expect(find.text('7'), findsNWidgets(2));
  });
}

class _NonlinearScaler extends TextScaler {
  const _NonlinearScaler();
  @override
  double scale(double fontSize) =>
      fontSize <= 14 ? fontSize * 2 : fontSize * 1.2;
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => 2;
}
