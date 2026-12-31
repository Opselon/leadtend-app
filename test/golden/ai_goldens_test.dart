@Tags(['golden'])
library;

// Golden screenshots of the AI center overview in its honest
// empty state (a workspace with no leads, runs or usage yet).
// Staff rows are never invented for screenshots; the fake
// repository returns the real zero counts a fresh workspace
// reports, with unreported token/cost figures kept null.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/domain/repositories/ai_repository.dart';
import 'package:leadtend_app/features/crm_ai/presentation/pages/ai_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyAiRepository implements AiRepository {
  static const _status = AiEngineStatus(
    enabled: true,
    providerConfigured: false,
    provider: 'unavailable',
    providerReason: 'AI provider is not configured',
    intervalMinutes: 5,
    batchSize: 10,
    dailyTokenCap: 100000,
    staleHours: 72,
    promptVersion: 'ai-engine-v1',
    leadsTotal: 0,
    leadsAssessed: 0,
    leadsPendingAssessment: 0,
    suggestionsPending: 0,
    suggestionsApproved: 0,
    suggestionsRejected: 0,
    runsTotal: 0,
    runsSucceeded: 0,
    runsPartial: 0,
    runsFailed: 0,
    runsSkipped: 0,
    tokensTodayCounted: 0,
    sent: false,
  );

  @override
  Future<Result<AiBudget>> budget() async => const Ok(
    AiBudget(
      configured: false,
      enabled: true,
      fallbackModels: [],
      byOperationThisMonth: [],
      recentDecisions: [],
    ),
  );

  @override
  Future<Result<AiBudget>> updateBudget(AiBudgetInput input) async => budget();

  @override
  Future<Result<AiEngineStatus>> engineStatus() async => const Ok(_status);

  @override
  Future<Result<AiEngineOverview>> engineOverview() async => const Ok(
    AiEngineOverview(status: _status, runs: [], suggestions: [], sent: false),
  );

  @override
  Future<Result<AiProviderStatus>> providerStatus() async => const Ok(
    AiProviderStatus(
      provider: 'unavailable',
      configured: false,
      reason: 'AI provider is not configured',
      promptVersion: 'lead-analysis-v1',
      usage: AiUsageTotals(
        calls: 0,
        succeeded: 0,
        failed: 0,
        costReportedCalls: 0,
      ),
    ),
  );

  @override
  Future<Result<AiCenterOverview>> centerOverview() async => const Ok(
    AiCenterOverview(
      awaitingApprovalCount: 0,
      recentDrafts: [],
      jobsQueued: 0,
      jobsRunning: 0,
      jobsSucceeded: 0,
      jobsFailed: 0,
      promptVersionsInUse: [],
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/ai',
    routes: [
      GoRoute(
        path: '/crm/ai',
        builder: (_, _) => const Scaffold(body: AiPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      aiRepositoryProvider.overrideWithValue(_EmptyAiRepository()),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.aiEngineView, scope: 'all'),
            GrantedPermission(key: Perm.aiEngineRun, scope: 'all'),
            GrantedPermission(key: Perm.aiAnalysisView, scope: 'all'),
            GrantedPermission(key: Perm.aiUsageView, scope: 'all'),
            GrantedPermission(key: Perm.analysisCoverageView, scope: 'all'),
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
    expect(find.text('AI Engine status'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('ai overview empty dark mobile', (tester) async {
    await shot(
      tester,
      'ai-overview-empty-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('ai overview empty light mobile', (tester) async {
    await shot(
      tester,
      'ai-overview-empty-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('ai overview empty dark desktop', (tester) async {
    await shot(
      tester,
      'ai-overview-empty-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('ai overview empty light desktop', (tester) async {
    await shot(
      tester,
      'ai-overview-empty-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
