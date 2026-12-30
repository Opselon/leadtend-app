@Tags(['golden'])
library;

// Golden screenshots of BI in its honest not-yet-deployed state:
// every endpoint answers 404 until the backend deploy lands
// (issue #58), so the page says so instead of showing numbers.
// Staff rows are never fabricated for screenshots.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';
import 'package:leadtend_app/features/crm_bi/domain/repositories/bi_repository.dart';
import 'package:leadtend_app/features/crm_bi/presentation/pages/bi_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _UndeployedBiRepository implements BiRepository {
  static const _failure = NotFoundFailure('Route not found', code: 'not_found');

  @override
  Future<Result<List<BiMetric>>> metrics() async => const Err(_failure);
  @override
  Future<Result<List<KpiValue>>> kpiValues() async => const Err(_failure);
  @override
  Future<Result<List<KpiLibraryItem>>> library() async => const Err(_failure);
  @override
  Future<Result<BiSeries>> series({
    required String metric,
    required int days,
  }) async => const Err(_failure);
  @override
  Future<Result<BiForecast>> forecast({
    required String metric,
    required int days,
    required int horizon,
  }) async => const Err(_failure);
  @override
  Future<Result<KpiDefinitionList>> kpiDefinitions() async =>
      const Err(_failure);
  @override
  Future<Result<List<BiDashboard>>> dashboards() async => const Err(_failure);
  @override
  Future<Result<BiDashboard>> dashboard(String id) async => const Err(_failure);
  @override
  Future<Result<List<BiReport>>> reports() async => const Err(_failure);
  @override
  Future<Result<List<BiReportRun>>> reportRuns(String id) async =>
      const Err(_failure);
  @override
  Future<Result<UsageSummary>> usageSummary({required int days}) async =>
      const Err(_failure);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/bi',
    routes: [
      GoRoute(
        path: '/crm/bi',
        builder: (_, _) => const Scaffold(body: BiPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      biRepositoryProvider.overrideWithValue(_UndeployedBiRepository()),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.kpiView, scope: 'all'),
            GrantedPermission(key: Perm.usageView, scope: 'own'),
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
      find.textContaining('not deployed on this server yet'),
      findsWidgets,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('bi unavailable dark mobile', (tester) async {
    await shot(
      tester,
      'bi-unavailable-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('bi unavailable light mobile', (tester) async {
    await shot(
      tester,
      'bi-unavailable-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('bi unavailable dark desktop', (tester) async {
    await shot(
      tester,
      'bi-unavailable-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('bi unavailable light desktop', (tester) async {
    await shot(
      tester,
      'bi-unavailable-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
