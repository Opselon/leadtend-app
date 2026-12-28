@Tags(['golden'])
library;

// Golden screenshots of enrichment coverage in its honest empty
// state (a workspace with no leads yet). Staff rows are never
// invented for screenshots; the fake repository returns the real
// zero counts and the server's basis text verbatim.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/repositories/enrichment_repository.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/pages/enrichment_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyEnrichmentRepository implements EnrichmentRepository {
  @override
  Future<Result<EnrichmentCoverage>> coverage() async => const Ok(
    EnrichmentCoverage(
      leadsTotal: 0,
      leadsWithWebsite: 0,
      leadsWithoutWebsite: 0,
      leadsAuditedSuccessfully: 0,
      leadsWithFailedAttempt: 0,
      leadsWithSkippedAttempt: 0,
      leadsNeverAttempted: 0,
      jobs: EnrichmentJobCounts(
        queued: 0,
        running: 0,
        succeeded: 0,
        failed: 0,
        skipped: 0,
        cancelled: 0,
      ),
      decisionMakersTotal: 0,
      leadsWithDecisionMaker: 0,
      competitorEdges: 0,
      basis:
          'counts from stored leads, append-only website_audits, '
          'website_audit jobs, lead_decision_makers and '
          'lead_competitor_links in this workspace; a lead counts '
          'as audited when any successful audit exists, '
          'failed/skipped attempts never erase it',
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/enrichment',
    routes: [
      GoRoute(
        path: '/crm/enrichment',
        builder: (_, _) => const Scaffold(body: EnrichmentPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      enrichmentRepositoryProvider.overrideWithValue(
        _EmptyEnrichmentRepository(),
      ),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.enrichmentView, scope: 'all'),
            GrantedPermission(key: Perm.enrichmentRun, scope: 'all'),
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
      find.textContaining('No leads in this workspace yet'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('enrichment coverage empty dark mobile', (tester) async {
    await shot(
      tester,
      'enrichment-coverage-empty-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('enrichment coverage empty light mobile', (tester) async {
    await shot(
      tester,
      'enrichment-coverage-empty-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('enrichment coverage empty dark desktop', (tester) async {
    await shot(
      tester,
      'enrichment-coverage-empty-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('enrichment coverage empty light desktop', (tester) async {
    await shot(
      tester,
      'enrichment-coverage-empty-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
