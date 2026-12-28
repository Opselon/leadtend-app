@Tags(['golden'])
library;

// Golden screenshots of sender profiles in the honest
// empty state: the fixture repository returns no profiles, exactly
// like a workspace that has created none yet. No fixture rows are invented for goldens.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/repositories/sender_profiles_repository.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/pages/sender_profiles_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyRepository implements SenderProfilesRepository {
  @override
  Future<Result<List<SenderProfile>>> list({String? channel}) async =>
      const Ok(<SenderProfile>[]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/sender-profiles',
    routes: [
      GoRoute(
        path: '/crm/sender-profiles',
        builder: (_, _) => const Scaffold(body: SenderProfilesPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      senderProfilesRepositoryProvider.overrideWithValue(_EmptyRepository()),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.senderProfilesView, scope: 'all'),
            GrantedPermission(key: Perm.senderProfilesManage, scope: 'all'),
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
    expect(find.text('No sender profiles yet'), findsOneWidget);
    expect(find.textContaining('never credentials'), findsWidgets);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('sender profiles dark mobile', (tester) async {
    await shot(
      tester,
      'sender-profiles-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('sender profiles light mobile', (tester) async {
    await shot(
      tester,
      'sender-profiles-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('sender profiles dark desktop', (tester) async {
    await shot(
      tester,
      'sender-profiles-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('sender profiles light desktop', (tester) async {
    await shot(
      tester,
      'sender-profiles-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
