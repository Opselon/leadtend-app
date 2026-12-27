@Tags(['golden'])
library;

// Golden screenshots of the BI & Market hub in its honest empty
// state (real empty funnel, no invented metrics).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';
import 'package:leadtend_app/features/crm_analytics/domain/repositories/analytics_repository.dart';
import 'package:leadtend_app/features/intelligence/presentation/pages/intelligence_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/golden_fonts.dart';

final class _EmptyAnalytics implements AnalyticsRepository {
  @override
  Future<Result<List<FunnelRow>>> funnel({String dimension = 'status'}) async =>
      const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/intelligence',
    routes: [
      GoRoute(
        path: '/crm/intelligence',
        builder: (_, _) => const Scaffold(body: IntelligencePage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      analyticsRepositoryProvider.overrideWithValue(_EmptyAnalytics()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.analyticsView, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      routerConfig: router,
    ),
  );
}

void main() {
  setUpAll(() {
    loadGoldenFonts();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> shot(
    WidgetTester tester,
    String name, {
    required Size size,
    required bool light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(light: light));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('Dashboard builder'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('intelligence empty dark mobile', (tester) async {
    await shot(
      tester,
      'intelligence-empty-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('intelligence empty light mobile', (tester) async {
    await shot(
      tester,
      'intelligence-empty-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('intelligence empty dark desktop', (tester) async {
    await shot(
      tester,
      'intelligence-empty-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('intelligence empty light desktop', (tester) async {
    await shot(
      tester,
      'intelligence-empty-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
