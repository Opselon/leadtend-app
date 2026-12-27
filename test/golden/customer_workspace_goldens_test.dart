@Tags(['golden'])
library;

// Golden screenshots of the My Business hub in its honest
// not-yet-available state (KPI endpoint undeployed): sections are
// discoverable, nothing is faked.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:material_ui/material_ui.dart';

import '../support/golden_fonts.dart';

final class _UnavailableWorkspace implements CustomerWorkspaceRepository {
  @override
  Future<Result<CustomerKpis>> kpis() async =>
      const Err(NotFoundFailure('not deployed yet'));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/my-business',
    routes: [
      GoRoute(
        path: '/my-business',
        builder: (_, _) => const Scaffold(body: MyBusinessPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      customerWorkspaceRepositoryProvider.overrideWithValue(
        _UnavailableWorkspace(),
      ),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'customer',
          roleName: 'Customer',
          permissions: [],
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
  setUpAll(loadGoldenFonts);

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
    expect(find.text('My Business'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('my business hub light mobile', (tester) async {
    await shot(
      tester,
      'my-business-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('my business hub dark desktop', (tester) async {
    await shot(
      tester,
      'my-business-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
}
