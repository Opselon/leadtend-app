@Tags(['golden'])
library;

// Golden screenshots of the growth hub in its honest empty states.
// Triage rows are pre-tenant PII, so screenshots must never invent
// them; the fake repository returns real empty pages.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/domain/repositories/growth_repository.dart';
import 'package:leadtend_app/features/crm_growth/presentation/pages/growth_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyGrowthRepository implements GrowthRepository {
  @override
  Future<Result<Page<ContactSubmission>>> submissions({
    String? status,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<Page<SavedSegment>>> segments({
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<List<SenderProfile>>> senderProfiles({String? channel}) async =>
      const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/growth',
    routes: [
      GoRoute(
        path: '/crm/growth',
        builder: (_, _) => const Scaffold(body: GrowthPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      growthRepositoryProvider.overrideWithValue(_EmptyGrowthRepository()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.contactSubmissionsView, scope: 'all'),
            GrantedPermission(key: Perm.contactSubmissionsManage, scope: 'all'),
            GrantedPermission(key: Perm.segmentsView, scope: 'all'),
            GrantedPermission(key: Perm.segmentsManage, scope: 'all'),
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
    expect(find.text('No submissions'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('growth inbox empty dark mobile', (tester) async {
    await shot(
      tester,
      'growth-inbox-empty-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('growth inbox empty light mobile', (tester) async {
    await shot(
      tester,
      'growth-inbox-empty-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('growth inbox empty dark desktop', (tester) async {
    await shot(
      tester,
      'growth-inbox-empty-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('growth inbox empty light desktop', (tester) async {
    await shot(
      tester,
      'growth-inbox-empty-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
