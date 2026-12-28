@Tags(['golden'])
library;

// Golden screenshots of the outreach planner in its honest empty
// state. Staff planning rows are never invented for screenshots;
// the fake repository returns a real empty page.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';
import 'package:leadtend_app/features/crm_outreach/domain/repositories/outreach_repository.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/pages/outreach_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyOutreachRepository implements OutreachRepository {
  @override
  Future<Result<OutreachQueuePage>> queue({
    String? status,
    String? plannedDate,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(OutreachQueuePage(items: [], total: 0, dailyCap: 3));

  @override
  Future<Result<FirstBatch>> firstBatch() async =>
      const Ok(FirstBatch(items: [], dailyCap: 3));

  @override
  Future<Result<OutreachSettings>> settings() async => const Ok(
    OutreachSettings(
      dailyCap: 3,
      windowStart: '09:00:00',
      windowEnd: '17:00:00',
      persisted: false,
    ),
  );

  @override
  Future<Result<Page<Suppression>>> suppressions({
    String? leadId,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/outreach',
    routes: [
      GoRoute(
        path: '/crm/outreach',
        builder: (_, _) => const Scaffold(body: OutreachPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      outreachRepositoryProvider.overrideWithValue(_EmptyOutreachRepository()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.outreachView, scope: 'all'),
            GrantedPermission(key: Perm.outreachManage, scope: 'all'),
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
    expect(find.text('Nothing planned'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('outreach queue empty dark mobile', (tester) async {
    await shot(
      tester,
      'outreach-queue-empty-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('outreach queue empty light mobile', (tester) async {
    await shot(
      tester,
      'outreach-queue-empty-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('outreach queue empty dark desktop', (tester) async {
    await shot(
      tester,
      'outreach-queue-empty-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('outreach queue empty light desktop', (tester) async {
    await shot(
      tester,
      'outreach-queue-empty-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
