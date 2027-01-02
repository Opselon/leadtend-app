// Large-text layout on the staff negotiation, AI, prospecting,
// intelligence, BI, insights and library surfaces, plus the
// enrichment lead-audit and outreach settings tabs: each surface
// must render without overflow at accessibility text sizes on a
// narrow phone and on desktop, in both themes, and pass the
// tap-target and labeled-target guidelines.
//
// Fixture rows are test-only (example.com businesses with long names
// so wrapping is exercised); no real customer data. Dependencies:
// the pages under test plus their repositories, overridden here so
// no network is touched. Staff modules render only under the
// granted permission keys, mirroring /permissions/me.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/domain/repositories/ai_repository.dart';
import 'package:leadtend_app/features/crm_ai/presentation/pages/ai_page.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';
import 'package:leadtend_app/features/crm_analytics/domain/repositories/analytics_repository.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';
import 'package:leadtend_app/features/crm_bi/domain/repositories/bi_repository.dart';
import 'package:leadtend_app/features/crm_bi/presentation/pages/bi_page.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/controllers/enrichment_controller.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/pages/enrichment_page.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';
import 'package:leadtend_app/features/crm_insights/domain/repositories/insights_repository.dart';
import 'package:leadtend_app/features/crm_insights/presentation/pages/insights_page.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/negotiation_board_page.dart';
import 'package:leadtend_app/features/crm_library/domain/entities/library.dart';
import 'package:leadtend_app/features/crm_library/domain/repositories/library_repository.dart';
import 'package:leadtend_app/features/crm_library/presentation/pages/library_page.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/controllers/outreach_controller.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/pages/outreach_page.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/repositories/prospecting_repository.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/pages/prospecting_page.dart';
import 'package:leadtend_app/features/intelligence/presentation/pages/intelligence_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/golden_fonts.dart';
import '../support/phone_height_reveal.dart';

const _business = 'Example International Business Services Limited';

final class _FixtureLeadsRepository extends Fake implements LeadsRepository {
  @override
  Future<Result<NegotiationBoard>> negotiationBoard({
    String? stage,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(
    NegotiationBoard({
      'items': [
        {
          'lead_id': 'lead-1',
          'business_name': _business,
          'city': 'Berlin',
          'category': 'Business consulting and managed services',
          'stage': 'negotiating',
          'next_action':
              'Reply to the price objection with the revised '
              'managed-services proposal',
          'do_not_contact': false,
        },
        {
          'lead_id': 'lead-2',
          'business_name': 'Example Regional Consulting Group Limited',
          'city': 'Munich',
          'category': 'Professional services',
          'stage': 'proposal',
          'next_action': 'Send the revised proposal and booking link',
          'do_not_contact': true,
        },
      ],
      'total': 2,
      'limit': 50,
      'offset': 0,
      'stage_counts': [
        {'stage': 'contacted', 'count': 4},
        {'stage': 'negotiating', 'count': 1},
        {'stage': 'proposal', 'count': 1},
        {'stage': 'won', 'count': 0},
      ],
    }),
  );
}

final class _FixtureAiRepository implements AiRepository {
  static const _status = AiEngineStatus(
    enabled: true,
    providerConfigured: true,
    provider: 'nine_router',
    model: 'example-model-with-a-long-identifier',
    intervalMinutes: 5,
    batchSize: 10,
    dailyTokenCap: 100000,
    staleHours: 72,
    promptVersion: 'ai-engine-v1',
    leadsTotal: 20600,
    leadsAssessed: 12100,
    leadsPendingAssessment: 8500,
    suggestionsPending: 12,
    suggestionsApproved: 340,
    suggestionsRejected: 95,
    runsTotal: 480,
    runsSucceeded: 430,
    runsPartial: 30,
    runsFailed: 20,
    runsSkipped: 0,
    tokensTodayCounted: 125000,
    sent: false,
  );

  static const _run = AiEngineRun(
    id: 'run-1',
    trigger: 'scheduled',
    status: 'succeeded',
    batchSize: 10,
    leadsSelected: 10,
    leadsSucceeded: 9,
    leadsFailed: 1,
    promptVersion: 'ai-engine-v1',
  );

  static const _suggestion = AiSuggestion(
    id: 'suggestion-1',
    leadId: 'lead-1',
    businessName: _business,
    selectionReason: 'qualified_without_website',
    status: 'pending',
    currentStatus: 'new',
    suggestedStatus: 'qualified',
    score: 82,
    confidence: 74,
    summary:
        'Strong fit signals: no website, verified email and a '
        'decision maker recorded on the public team page.',
    nextAction: 'Call the head of operations about the website offer',
    nextActionDueInDays: 2,
    servicePotential: [],
    negotiationApproach: 'Lead with the audit findings',
    risks: [],
    evidence: [],
    promptVersion: 'ai-engine-v1',
    appliedStatus: false,
  );

  static const _batch = AnalysisBatch(
    id: 'batch-1',
    status: 'in_progress',
    force: false,
    batchLimit: 50,
    concurrencyCap: 2,
    promptVersion: 'lead-analysis-v1',
    totalLeads: 20600,
    enqueuedCount: 4000,
    skippedAlreadyAnalyzed: 12100,
    skippedInFlight: 500,
    queued: 3000,
    running: 2,
    succeeded: 800,
    failed: 12,
    usageCalls: 812,
  );

  @override
  Future<Result<AiBudget>> budget() async => const Ok(
    AiBudget(
      configured: true,
      enabled: true,
      dailyTokenCap: 500000,
      monthlyTokenCap: 10000000,
      effectiveDailyTokenCap: 500000,
      effectiveMonthlyTokenCap: 10000000,
      fallbackModels: ['example-fallback-model'],
      dailyTokensUsed: 125000,
      monthlyTokensUsed: 2400000,
      dailyTokensRemaining: 375000,
      monthlyTokensRemaining: 7600000,
      blockedAttemptsToday: 3,
      byOperationThisMonth: [
        AiBudgetOperationUsage(
          operation: 'lead_analysis_and_scoring',
          calls: 812,
          tokens: 2400000,
          blocked: 3,
        ),
      ],
      recentDecisions: [],
    ),
  );

  @override
  Future<Result<AiEngineStatus>> engineStatus() async => const Ok(_status);

  @override
  Future<Result<AiEngineOverview>> engineOverview() async => const Ok(
    AiEngineOverview(
      status: _status,
      runs: [_run],
      suggestions: [_suggestion],
      sent: false,
    ),
  );

  @override
  Future<Result<Page<AiEngineRun>>> engineRuns({
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [_run], total: 1, limit: 50, offset: 0));

  @override
  Future<Result<Page<AiSuggestion>>> suggestions({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async =>
      const Ok(Page(items: [_suggestion], total: 1, limit: 50, offset: 0));

  @override
  Future<Result<AiProviderStatus>> providerStatus() async => const Ok(
    AiProviderStatus(
      provider: 'nine_router',
      configured: true,
      model: 'example-model-with-a-long-identifier',
      promptVersion: 'lead-analysis-v1',
      usage: AiUsageTotals(
        calls: 812,
        succeeded: 800,
        failed: 12,
        costReportedCalls: 0,
      ),
    ),
  );

  @override
  Future<Result<Page<AiUsageEvent>>> usage({
    int limit = 50,
    int offset = 0,
  }) async => const Ok(
    Page(
      items: [
        AiUsageEvent(
          id: 'event-1',
          provider: 'nine_router',
          operation: 'lead_analysis_and_scoring',
          status: 'succeeded',
          model: 'example-model-with-a-long-identifier',
          totalTokens: 2950,
        ),
      ],
      total: 1,
      limit: 50,
      offset: 0,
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
  Future<Result<AnalysisCoverageSummary>> coverageSummary() async => const Ok(
    AnalysisCoverageSummary(
      analysisVersion: 'v1',
      enabled: true,
      aiConfigured: true,
      concurrency: 2,
      maxAttempts: 3,
      staleDays: 30,
      totalLeads: 20600,
      complete: 12100,
      queued: 3000,
      running: 2,
      incomplete: 500,
      failed: 120,
      missing: 4878,
      coveragePercent: 58.7,
      byCountry: [],
      bySegment: [],
      recentFailures: [],
      tokensTodayCoverage: 1000,
      tokensTodayShared: 2000,
      dailyTokenCapCoverage: 100000,
      dailyTokenCapShared: 200000,
      attemptsLastHour: 10,
      completesLastHour: 9,
      throughputPerMinLastHour: 0.15,
      rateLimitPerMin: 60,
      rabbitmqTransport: false,
    ),
  );

  @override
  Future<Result<AnalysisCoverage>> analysisCoverage() async => const Ok(
    AnalysisCoverage(
      totalLeads: 20600,
      analyzedLeads: 12100,
      remainingLeads: 8000,
      inFlightLeads: 500,
      failedLeads: 120,
      jobsQueued: 3000,
      jobsRunning: 2,
      jobsSucceeded: 12100,
      jobsFailed: 120,
    ),
  );

  @override
  Future<Result<Page<AnalysisBatch>>> analysisBatches({
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [_batch], total: 1, limit: 50, offset: 0));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureProspectingRepository implements ProspectingRepository {
  @override
  Future<Result<ProviderStatus>> providerStatus() async => const Ok(
    ProviderStatus(provider: 'geoapify', attribution: 'Powered by Geoapify'),
  );

  @override
  Future<Result<List<SearchHistoryEntry>>> history({int limit = 50}) async =>
      Ok([
        SearchHistoryEntry(
          id: 'history-1',
          queryText: 'business consulting and managed services',
          city: 'Berlin',
          country: 'DE',
          provider: 'geoapify',
          resultCount: 42,
          createdAt: DateTime.utc(2026, 12, 28),
        ),
      ]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureAnalyticsRepository implements AnalyticsRepository {
  @override
  Future<Result<List<FunnelRow>>> funnel({String dimension = 'status'}) async =>
      const Ok([
        FunnelRow({'key': 'qualified_without_website', 'count': 5700}),
        FunnelRow({'key': 'contacted', 'count': 1200}),
        FunnelRow({'key': 'negotiating', 'count': 85}),
      ]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureBiRepository implements BiRepository {
  @override
  Future<Result<List<BiMetric>>> metrics() async => const Ok([
    BiMetric({
      'key': 'leads_created',
      'label': 'Leads created in the selected period',
      'source': 'public.leads.created_at',
      'kind': 'period',
      'category': 'sales',
      'calculation': 'count in period',
      'dimensions': ['day'],
    }),
  ]);

  @override
  Future<Result<List<KpiValue>>> kpiValues() async => const Ok([
    KpiValue({
      'definition': {
        'id': 'kpi-1',
        'key': 'qualified_lead_conversion_rate',
        'name': 'Qualified lead conversion rate (30 days)',
        'unit': '%',
        'target_value': 25.0,
        'period_days': 30,
        'is_active': true,
        'formula': {'numerator': 'leads_won', 'denominator': 'leads_created'},
      },
      'value': 18.5,
      'previous_value': 15.0,
      'delta_pct': 23.3,
      'data_status': 'ok',
      'target_status': 'below_target',
      'sample_size': 1200,
    }),
  ]);

  @override
  Future<Result<KpiDefinitionList>> kpiDefinitions() async => const Ok(
    KpiDefinitionList({
      'total': 1,
      'items': [
        {
          'id': 'kpi-1',
          'key': 'qualified_lead_conversion_rate',
          'name': 'Qualified lead conversion rate (30 days)',
          'unit': '%',
          'period_days': 30,
          'is_active': true,
          'formula': {'numerator': 'leads_won', 'denominator': 'leads_created'},
        },
      ],
    }),
  );

  @override
  Future<Result<List<KpiLibraryItem>>> library() async => const Ok([
    KpiLibraryItem({
      'key': 'storage_growth',
      'name': 'Storage growth',
      'category': 'usage',
      'description': 'Bytes stored',
      'unit': 'bytes',
      'unavailable_reason': 'storage bytes are not tracked',
    }),
  ]);

  @override
  Future<Result<BiSeries>> series({
    required String metric,
    required int days,
  }) async => Ok(
    BiSeries({
      'metric': metric,
      'window_days': days,
      'total': 3.0,
      'points': [
        {'day': '2026-12-27', 'value': 1.0},
        {'day': '2026-12-28', 'value': 2.0},
      ],
    }),
  );

  @override
  Future<Result<BiForecast>> forecast({
    required String metric,
    required int days,
    required int horizon,
  }) async => Ok(
    BiForecast({
      'metric': metric,
      'available': false,
      'method': 'linear_regression',
      'history_days': 2,
      'points_used': 2,
      'horizon_days': horizon,
      'assumptions': <String>[],
      'forecast': <Object?>[],
    }),
  );

  @override
  Future<Result<List<BiDashboard>>> dashboards() async => const Ok([
    BiDashboard({
      'id': 'dash-1',
      'name': 'Sales overview for qualified leads without a website',
      'visibility': 'workspace',
      'layout': {
        'metric_keys': ['leads_created'],
      },
    }),
  ]);

  @override
  Future<Result<List<BiReport>>> reports() async => const Ok([
    BiReport({
      'id': 'rep-1',
      'name': 'Weekly qualified leads and conversion summary',
      'metric_keys': ['leads_created'],
      'period_days': 7,
      'format': 'xlsx',
      'schedule_cron': '0 6 * * 1',
      'visibility': 'private',
      'is_active': true,
    }),
  ]);

  @override
  Future<Result<UsageSummary>> usageSummary({required int days}) async => Ok(
    UsageSummary({
      'scope': 'own',
      'window_days': days,
      'active_users': 1,
      'total_events': 5,
      'by_event_type': [
        {'key': 'feature_used', 'events': 5, 'quantity': 5},
      ],
      'by_feature': [
        {'key': 'bi', 'events': 5, 'quantity': 5},
      ],
      'leads_created': 3,
      'activities_created': 2,
      'orders': 0,
      'orders_paid': 0,
      'ai_events': 0,
      'ai_tokens': 0,
      'provider_units': 0,
      'media_assets': 4,
      'storage_bytes': null,
      'missing_dimensions': ['storage_bytes'],
    }),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureInsightsRepository implements InsightsRepository {
  @override
  Future<Result<RevenueSummary>> revenueSummary() async => const Ok(
    RevenueSummary({
      'currency': 'USD',
      'potential': {'amount_usd': 125000, 'lead_count': 5700},
      'forecast': {'amount_usd': 42000, 'opportunity_count': 85},
      'contracted': {'amount_usd': 18000, 'contract_count': 12},
      'collected': {'amount_usd': 9500, 'payment_count': 9},
    }),
  );

  @override
  Future<Result<UpcomingTasks>> upcomingTasks({int limit = 20}) async =>
      const Ok(
        UpcomingTasks({
          'items': [
            {
              'id': 'task-1',
              'title':
                  'Call the head of operations about the managed '
                  'website and CRM onboarding proposal',
              'due_at': '2027-01-05T09:00:00Z',
            },
          ],
          'total': 1,
          'limit': 20,
          'offset': 0,
        }),
      );

  @override
  Future<Result<GeoSummary>> geoSummary({int limit = 50}) async => const Ok(
    GeoSummary({
      'by_country': [
        {'country_code': 'DE', 'lead_count': 8200},
      ],
      'by_city': [
        {'city': 'Berlin', 'lead_count': 2400},
      ],
      'industry_density': <Object?>[],
    }),
  );

  @override
  Future<Result<RelationshipGraph>> relationshipGraph({
    int limit = 100,
  }) async => const Ok(RelationshipGraph({'nodes': [], 'edges': []}));

  @override
  Future<Result<DiscoveryStatus>> discoveryStatus() async =>
      const Ok(DiscoveryStatus({'configured': true, 'running': false}));

  @override
  Future<Result<IntegrationsStatus>> integrationsStatus() async => const Ok(
    IntegrationsStatus({
      'database': {'status': 'ok'},
    }),
  );

  @override
  Future<Result<DiscoveryBudgetOverview>> discoveryBudget() async =>
      const Ok(DiscoveryBudgetOverview(providers: []));

  @override
  Future<Result<DiscoveryCostLedger>> discoveryCostLedger({
    int limit = 50,
  }) async => const Ok(DiscoveryCostLedger(entries: [], perRun: []));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

const _tagJson = <String, Object?>{
  'id': 'tag-1',
  'workspace_id': 'ws-1',
  'name': 'Qualified professional services without a website',
  'color': '#2563EB',
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T01:00:00Z',
  'lead_count': 5700,
};

const _mediaJson = <String, Object?>{
  'id': 'media-1',
  'workspace_id': 'ws-1',
  'lead_id': 'lead-1',
  'account_id': null,
  'media_kind': 'photo',
  'url': 'https://example.com/storefront.jpg',
  'title': 'Storefront entrance of the Berlin office building',
  'caption': 'Front entrance photographed from the street',
  'source': 'public_website',
  'source_url': 'https://example.com/about',
  'license_status': 'unknown',
  'license_notes': null,
  'provenance': <String, Object?>{},
  'captured_at': null,
  'created_by': 'user-1',
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T00:00:00Z',
};

final class _FixtureLibraryRepository implements LibraryRepository {
  @override
  Future<Result<TagPage>> listTags({int limit = 50, int offset = 0}) async =>
      const Ok(
        TagPage({
          'items': [_tagJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        }),
      );

  @override
  Future<Result<MediaPage>> listMedia({
    int limit = 50,
    int offset = 0,
    String? status,
    String? leadId,
    String? accountId,
  }) async => Ok(
    MediaPage(
      {
        'items': [_mediaJson],
        'total': 1,
      },
      limit: limit,
      offset: offset,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

const _audit = LeadAudit(
  leadId: 'lead-1',
  attemptsSucceeded: 3,
  attemptsFailed: 1,
  attemptsSkipped: 1,
  decisionMakers: [],
  latestSuccessfulAudit: WebsiteAudit(
    id: 'audit-1',
    leadId: 'lead-1',
    requestedUrl: 'https://example-international-business-services.example.com',
    finalUrl: 'https://example-international-business-services.example.com/',
    httpStatus: 200,
    outcome: 'succeeded',
    robotsStatus: 'allowed',
    signals: {'has_contact_page': true},
    responseBytes: 48210,
    durationMs: 940,
  ),
  latestAttempt: WebsiteAudit(
    id: 'audit-2',
    leadId: 'lead-1',
    requestedUrl: 'https://example-international-business-services.example.com',
    outcome: 'failed',
    failureReason: 'timeout',
    failureDetail: 'The business website did not answer in time.',
    robotsStatus: 'unavailable',
    signals: {},
  ),
);

const _permissions = <String>[
  Perm.negotiationView,
  Perm.leadsView,
  Perm.aiEngineView,
  Perm.aiEngineRun,
  Perm.aiEngineDecide,
  Perm.aiAnalysisView,
  Perm.aiAnalysisRun,
  Perm.aiUsageView,
  Perm.aiBudgetsManage,
  Perm.analysisCoverageView,
  Perm.analysisCoverageManage,
  Perm.prospectingSearch,
  Perm.prospectingSave,
  Perm.prospectingHistoryView,
  Perm.analyticsView,
  Perm.kpiView,
  Perm.kpiManage,
  Perm.usageView,
  Perm.searchView,
  Perm.revenueView,
  Perm.tasksView,
  Perm.geoView,
  Perm.graphView,
  Perm.discoveryView,
  Perm.discoveryManage,
  Perm.integrationsView,
  Perm.tagsView,
  Perm.tagsManage,
  Perm.mediaView,
  Perm.mediaManage,
  Perm.enrichmentView,
  Perm.enrichmentRun,
  Perm.outreachView,
  Perm.outreachManage,
];

Widget _app(Widget page, {required bool light, required double scale}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            for (final key in _permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
      leadsRepositoryProvider.overrideWithValue(_FixtureLeadsRepository()),
      aiRepositoryProvider.overrideWithValue(_FixtureAiRepository()),
      prospectingRepositoryProvider.overrideWithValue(
        _FixtureProspectingRepository(),
      ),
      analyticsRepositoryProvider.overrideWithValue(
        _FixtureAnalyticsRepository(),
      ),
      biRepositoryProvider.overrideWithValue(_FixtureBiRepository()),
      insightsRepositoryProvider.overrideWithValue(
        _FixtureInsightsRepository(),
      ),
      libraryRepositoryProvider.overrideWithValue(_FixtureLibraryRepository()),
      leadAuditProvider.overrideWith((ref, leadId) async => _audit),
      outreachSettingsProvider.overrideWith(
        (ref) async => const OutreachSettings(
          dailyCap: 25,
          windowStart: '09:00',
          windowEnd: '17:00',
          persisted: true,
        ),
      ),
    ],
    child: MaterialApp(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      home: Scaffold(body: page),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  // Realistic phone height: below-fold openers are scrolled
  // to (see phone_height_reveal.dart), never viewport-inflated.
  Size size = const Size(360, 800),
  String? tabLabel,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
  if (tabLabel != null) {
    final tab = find.text(tabLabel).first;
    await revealAtPhoneHeight(tester, tab);
    // Narrow pages render tabs as choice chips; tap the chip itself
    // so the hit lands inside its padded target.
    final chip = find.ancestor(of: tab, matching: find.byType(ChoiceChip));
    await tester.tap(chip.evaluate().isNotEmpty ? chip.first : tab);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    if (tabLabel == 'Lead audit') {
      // No lead is selected until staff enter one; drive the real
      // entry path so the audit body renders.
      await tester.enterText(find.byType(TextField).first, 'lead-1');
      await tapAtPhoneHeight(tester, find.text('Load audit'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
    }
  }
}

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // (page, tab label to tap, content marker proving the tab opened)
  final surfaces = <String, (Widget Function(), String?, String)>{
    'negotiation board': (NegotiationBoardPage.new, null, _business),
    'ai overview': (AiPage.new, null, 'AI Engine status'),
    'ai suggestions': (AiPage.new, 'Suggestions', _business),
    'ai runs': (AiPage.new, 'Runs', 'Scheduled cycle'),
    'ai analysis': (AiPage.new, 'Analysis', 'Coverage engine'),
    'ai usage': (AiPage.new, 'Usage', 'Showing 1 of 1'),
    'ai budget': (AiPage.new, 'Budget', 'Caps (UTC day / month)'),
    'prospecting search': (ProspectingPage.new, null, 'Search businesses'),
    'prospecting history': (
      ProspectingPage.new,
      'History',
      'business consulting and managed services',
    ),
    'intelligence bi': (IntelligencePage.new, null, 'Dashboard builder'),
    'intelligence market': (
      IntelligencePage.new,
      'Market',
      'TAM / SAM / SOM estimator',
    ),
    'intelligence b2b': (
      IntelligencePage.new,
      'B2B',
      'RFQs, quotations, contracts, POs, suppliers',
    ),
    'intelligence comms': (IntelligencePage.new, 'Comms', 'never sent without'),
    'bi kpis': (BiPage.new, null, 'Qualified lead conversion rate'),
    'bi dashboards': (
      BiPage.new,
      'Dashboards',
      'Sales overview for qualified leads',
    ),
    'bi reports': (
      BiPage.new,
      'Reports',
      'Weekly qualified leads and conversion summary',
    ),
    'bi usage': (BiPage.new, 'Usage', 'Usage summary'),
    'insights': (InsightsPage.new, null, 'Revenue summary'),
    'library tags and media': (
      LibraryPage.new,
      null,
      'Qualified professional services without a website',
    ),
    'enrichment lead audit': (
      EnrichmentPage.new,
      'Lead audit',
      'Latest successful audit',
    ),
    'outreach settings': (OutreachPage.new, 'Settings', 'Daily cap'),
  };

  for (final entry in surfaces.entries) {
    group('${entry.key} at large text', () {
      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await _pump(
                tester,
                _app(entry.value.$1(), light: light, scale: scale),
                tabLabel: entry.value.$2,
              );
              await scrollUntilBuiltAtPhoneHeight(
                tester,
                find.textContaining(entry.value.$3),
              );
              expect(
                find.textContaining(entry.value.$3),
                findsWidgets,
                reason: '${entry.key} tab content did not render',
              );
              await expectNoOverflowScrollingThroughPage(
                tester,
                reason: '${entry.key} overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await _pump(
          tester,
          _app(entry.value.$1(), light: false, scale: 2),
          size: const Size(1280, 800),
          tabLabel: entry.value.$2,
        );
        await scrollUntilBuiltAtPhoneHeight(
          tester,
          find.textContaining(entry.value.$3),
        );
        expect(
          find.textContaining(entry.value.$3),
          findsWidgets,
          reason: '${entry.key} tab content did not render',
        );
        await expectNoOverflowScrollingThroughPage(
          tester,
          reason: '${entry.key} overflow at desktop 2.0x',
        );
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(
          tester,
          _app(entry.value.$1(), light: true, scale: 1.3),
          tabLabel: entry.value.$2,
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
