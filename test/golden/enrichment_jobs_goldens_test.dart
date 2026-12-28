@Tags(['golden'])
library;

// Golden screenshots of enrichment jobs with clearly-fixture
// test data (test only, never in app code): one queued job and
// one failed job with a last error.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/repositories/enrichment_jobs_repository.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/pages/enrichment_jobs_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FixtureEnrichmentJobsRepository
    implements EnrichmentJobsRepository {
  @override
  Future<Result<EnrichmentJobPage>> list({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async => Ok(
    EnrichmentJobPage(
      total: 2,
      jobs: [
        EnrichmentJob(
          id: 'fixture-job-1',
          workspaceId: 'fixture-workspace',
          leadId: '11111111-1111-1111-1111-111111111111',
          businessName: 'Acme Dental',
          kind: 'website_audit',
          status: 'queued',
          priority: 10,
          attempts: 0,
          createdAt: DateTime.utc(2026, 12, 28, 10),
          updatedAt: DateTime.utc(2026, 12, 28, 10),
        ),
        EnrichmentJob(
          id: 'fixture-job-2',
          workspaceId: 'fixture-workspace',
          leadId: '22222222-2222-2222-2222-222222222222',
          businessName: 'Beta Clinic',
          kind: 'contact_verification',
          status: 'failed',
          priority: 0,
          attempts: 2,
          lastError: 'Website did not respond within the timeout.',
          createdAt: DateTime.utc(2026, 12, 27, 10),
          updatedAt: DateTime.utc(2026, 12, 28, 9),
        ),
      ],
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/enrichment-jobs',
    routes: [
      GoRoute(
        path: '/crm/enrichment-jobs',
        builder: (_, _) => const Scaffold(body: EnrichmentJobsPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      enrichmentJobsRepositoryProvider.overrideWithValue(
        _FixtureEnrichmentJobsRepository(),
      ),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.enrichmentJobsView, scope: 'all'),
            GrantedPermission(key: Perm.enrichmentJobsManage, scope: 'all'),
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
    expect(find.text('Acme Dental'), findsOneWidget);
    expect(find.text('Beta Clinic'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('enrichment jobs dark mobile', (tester) async {
    await shot(
      tester,
      'enrichment-jobs-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('enrichment jobs light mobile', (tester) async {
    await shot(
      tester,
      'enrichment-jobs-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('enrichment jobs dark desktop', (tester) async {
    await shot(
      tester,
      'enrichment-jobs-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('enrichment jobs light desktop', (tester) async {
    await shot(
      tester,
      'enrichment-jobs-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
