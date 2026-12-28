@Tags(['golden'])
library;

// Golden screenshots of prospecting in its honest initial state:
// provider unavailable (no server key configured), no search run,
// no invented businesses. Staff rows are never fabricated for
// screenshots.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/repositories/prospecting_repository.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/pages/prospecting_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _UnavailableProspectingRepository implements ProspectingRepository {
  @override
  Future<Result<ProviderStatus>> providerStatus() async =>
      const Ok(ProviderStatus(provider: 'unavailable'));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/prospecting',
    routes: [
      GoRoute(
        path: '/crm/prospecting',
        builder: (_, _) => const Scaffold(body: ProspectingPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      prospectingRepositoryProvider.overrideWithValue(
        _UnavailableProspectingRepository(),
      ),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.prospectingSearch, scope: 'all'),
            GrantedPermission(key: Perm.prospectingSave, scope: 'all'),
            GrantedPermission(key: Perm.prospectingHistoryView, scope: 'all'),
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
    expect(
      find.textContaining('No places provider is configured'),
      findsWidgets,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('prospecting unavailable dark mobile', (tester) async {
    await shot(
      tester,
      'prospecting-unavailable-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('prospecting unavailable light mobile', (tester) async {
    await shot(
      tester,
      'prospecting-unavailable-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('prospecting unavailable dark desktop', (tester) async {
    await shot(
      tester,
      'prospecting-unavailable-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('prospecting unavailable light desktop', (tester) async {
    await shot(
      tester,
      'prospecting-unavailable-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
