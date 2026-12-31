@Tags(['golden'])
library;

// Golden screenshots of the wave 49 staff insights page with
// fixture data (tests only).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';
import 'package:leadtend_app/features/crm_insights/domain/repositories/insights_repository.dart';
import 'package:leadtend_app/features/crm_insights/presentation/pages/insights_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FakeRepo implements InsightsRepository {
  @override
  Future<Result<GlobalSearchResult>> globalSearch({
    required String query,
    int limit = 20,
  }) async => const Ok(GlobalSearchResult({'query': '', 'items': []}));

  @override
  Future<Result<RevenueSummary>> revenueSummary() async => const Ok(
    RevenueSummary({
      'currency': 'USD',
      'potential': {
        'amount_usd': 48200,
        'lead_count': 31,
        'leads_without_estimate': 9,
        'basis': 'Open leads, one estimate per lead.',
      },
      'forecast': {
        'amount_usd': 12400,
        'opportunity_count': 6,
        'excluded_missing_amount_or_probability': 2,
      },
      'contracted': {
        'amount_usd': 19800,
        'contract_count': 4,
        'won_opportunities_without_contract': 1,
      },
      'collected': {
        'amount_usd': 7300,
        'payment_count': 5,
        'pending_usd': 900,
        'refunded_usd': 0,
      },
    }),
  );

  @override
  Future<Result<UpcomingTasks>> upcomingTasks({int limit = 20}) async =>
      const Ok(
        UpcomingTasks({
          'items': [
            {
              'id': 't1',
              'title': 'Call Alpha Bakery about proposal',
              'due_at': '2026-12-30T09:00:00Z',
              'lead_id': 'l1',
            },
            {
              'id': 't2',
              'title': 'Send revised quote to Beta Gym',
              'due_at': '2026-12-30T13:00:00Z',
            },
          ],
          'total': 2,
          'limit': 20,
          'offset': 0,
        }),
      );

  @override
  Future<Result<GeoSummary>> geoSummary({int limit = 50}) async => const Ok(
    GeoSummary({
      'by_country': [
        {'country_code': 'US', 'lead_count': 120},
        {'country_code': 'DE', 'lead_count': 34},
      ],
      'by_city': [
        {'city': 'Austin', 'country_code': 'US', 'lead_count': 41},
        {'city': 'Denver', 'country_code': 'US', 'lead_count': 22},
      ],
      'industry_density': [
        {'country_code': 'US', 'industry': 'Bakery', 'lead_count': 18},
      ],
      'coordinates_in_retention': 96,
      'basis': 'Counts from stored leads.',
    }),
  );

  @override
  Future<Result<RelationshipGraph>> relationshipGraph({
    int limit = 100,
  }) async => const Ok(
    RelationshipGraph({
      'nodes': [
        {'id': 'c1', 'type': 'contact', 'label': 'Ada Lovelace'},
        {'id': 'a1', 'type': 'account', 'label': 'Alpha LLC'},
        {'id': 'l1', 'type': 'lead', 'label': 'Alpha Bakery'},
      ],
      'edges': [
        {
          'source': 'c1',
          'target': 'a1',
          'type': 'works_at',
          'label': 'works at',
        },
      ],
    }),
  );

  @override
  Future<Result<DiscoveryStatus>> discoveryStatus() async => const Ok(
    DiscoveryStatus({
      'configured': true,
      'running': false,
      'interval_hours': 6,
      'next_run_at': '2026-12-30T00:00:00Z',
      'latest_run': {
        'status': 'succeeded',
        'slice_label': 'Austin bakeries',
        'candidates_seen': 40,
        'qualified': 12,
        'leads_added': 5,
        'started_at': '2026-12-29T00:00:00Z',
      },
      'recent_runs': [
        {
          'status': 'succeeded',
          'slice_label': 'Austin bakeries',
          'city': 'Austin',
          'leads_added': 5,
          'started_at': '2026-12-29T00:00:00Z',
        },
      ],
      'slices_covered': [
        {'slice_label': 'Austin bakeries'},
      ],
      'totals': {
        'runs': 12,
        'succeeded_runs': 10,
        'partial_runs': 1,
        'failed_runs': 1,
        'candidates_seen': 480,
        'qualified': 140,
        'leads_added': 61,
      },
      'coverage': {
        'leads_total': 154,
        'leads_with_media': 80,
        'leads_enriched': 110,
        'leads_analyzed': 92,
        'leads_with_intelligence': 88,
      },
      'errors': [],
      'basis': 'Recorded discovery runs plus live coverage.',
    }),
  );

  @override
  Future<Result<DiscoveryBudgetOverview>> discoveryBudget() async => const Ok(
    DiscoveryBudgetOverview(
      providers: [
        DiscoveryProviderBudget(
          provider: 'google_places',
          configured: true,
          enabled: true,
          dailyUnitCap: 500,
          monthlyUnitCap: 10000,
          effectiveDailyUnitCap: 500,
          effectiveMonthlyUnitCap: 10000,
          unitCostMicros: 17000,
          dailyUnitsUsed: 42,
          monthlyUnitsUsed: 900,
          dailyUnitsRemaining: 458,
          monthlyUnitsRemaining: 9100,
          dailyEstimatedCostMicros: 714000,
          monthlyEstimatedCostMicros: 15300000,
          unpricedEntriesThisMonth: 0,
          blockedAttemptsToday: 1,
          blockedAttemptsThisMonth: 3,
          budgetFieldsKnown: true,
        ),
        DiscoveryProviderBudget(
          provider: 'geoapify',
          configured: false,
          enabled: true,
          budgetFieldsKnown: true,
        ),
      ],
      basis: 'Units are provider calls reserved in the cost ledger.',
    ),
  );

  @override
  Future<Result<DiscoveryBudgetOverview>> updateDiscoveryBudget(
    String provider,
    DiscoveryBudgetInput input,
  ) async => discoveryBudget();

  @override
  Future<Result<DiscoveryCostLedger>> discoveryCostLedger({
    int limit = 50,
  }) async => const Ok(
    DiscoveryCostLedger(
      entries: [
        DiscoveryCostLedgerEntry(
          provider: 'google_places',
          operation: 'text_search',
          units: 1,
          estimatedCostMicros: 17000,
          status: 'succeeded',
          sliceLabel: 'Austin bakeries',
        ),
      ],
      perRun: [
        DiscoveryRunCost(
          sliceLabel: 'Austin bakeries',
          provider: 'google_places',
          units: 40,
          estimatedCostMicros: 680000,
          blockedAttempts: 0,
        ),
      ],
      basis: 'Append-only cost ledger.',
    ),
  );

  @override
  Future<Result<IntegrationsStatus>> integrationsStatus() async => const Ok(
    IntegrationsStatus({
      'database': {'status': 'ok'},
      'redis': {'status': 'configured'},
      'places_provider': {
        'provider': 'geoapify',
        'configured': true,
        'attribution': 'Geoapify',
      },
      'ai_provider': {
        'provider': '9router',
        'configured': true,
        'model': 'coding',
      },
      'public_contact_form': {'status': 'enabled'},
    }),
  );
}

Widget _harness({required bool light}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      insightsRepositoryProvider.overrideWithValue(_FakeRepo()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.searchView, scope: 'all'),
            GrantedPermission(key: Perm.revenueView, scope: 'all'),
            GrantedPermission(key: Perm.tasksView, scope: 'all'),
            GrantedPermission(key: Perm.geoView, scope: 'all'),
            GrantedPermission(key: Perm.graphView, scope: 'all'),
            GrantedPermission(key: Perm.discoveryView, scope: 'all'),
            GrantedPermission(key: Perm.integrationsView, scope: 'all'),
            GrantedPermission(key: Perm.leadsView, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: InsightsPage()),
          ),
        ],
      ),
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
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Revenue summary'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('insights light mobile', (tester) async {
    await shot(
      tester,
      'insights-mobile-light',
      size: const Size(430, 1000),
      light: true,
    );
  });
  testWidgets('insights dark desktop', (tester) async {
    await shot(
      tester,
      'insights-desktop',
      size: const Size(1280, 900),
      light: false,
    );
  });
}
