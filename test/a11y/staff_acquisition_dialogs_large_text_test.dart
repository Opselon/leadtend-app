// Large-text layout on the staff acquisition dialogs — the
// directory, growth, enrichment, enrichment-jobs, outreach, AI,
// prospecting and pipeline list-page dialogs, sheets and menus
// that no earlier dialog probe opened. Denominator by grep for
// showDialog / showModalBottomSheet / PopupMenuButton /
// showMenu / showDatePicker / showTimePicker over lib/: 225
// opener call sites. Already probed (evidence: the named
// test/a11y files): account/settings and sign-in dialogs,
// customer billing/booking/order dialogs, customer profile and
// identity-proof dialogs, public/guest dialogs and menus, My
// Business (customer_workspace + b2b_commerce) dialogs,
// registered-business/content-admin/BI dialogs, staff
// detail-page dialogs (edit contact/account/opportunity/
// segment/task, move opportunity, convert submission, draft/
// proposal/approval decisions, lead subresource pickers) and
// staff operations list dialogs (team/roles, pricing, admin
// invoices/payments/bookings, lead bulk actions). The shared
// confirmDialog and step-up proof surfaces were probed with
// those classes and are not repeated here.
//
// This file probes the remaining acquisition class: new
// contact, new account, add contact point and its actions
// menu; new segment, new/edit sender profile and its actions
// menu; start enrichment run, generate competitor edges;
// queue/view/update enrichment job; plan outreach, suppress
// lead, outreach settings, remove-suppression confirm;
// approve/reject AI suggestion, run AI engine, start analysis
// batch, edit AI budget; prospect place details and save as
// lead; new opportunity, new/edit pipeline stage and stage
// detail. 28 surfaces x 6 checks = 168 checks (360dp at
// 1.3x/2.0x light and dark, 1280dp at 2.0x dark, tap-target
// and labeled-target guidelines at 360dp 1.3x). Each surface
// is opened through its real production control on its real
// page and proven by a content marker inside the dialog.
//
// Fixture rows are test-only (example.com people, long
// business and record names so wrapping is exercised); no
// real customer data and no network — every repository and
// provider is overridden. Staff surfaces render only under
// the granted permission keys, mirroring /permissions/me.
// Dependencies: the directory, growth, enrichment,
// enrichment-jobs, outreach, AI, prospecting and pipeline
// pages plus their repositories/controllers.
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
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_directory/presentation/controllers/directory_controller.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_detail_pages.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_page.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/controllers/enrichment_controller.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/pages/enrichment_page.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/repositories/enrichment_jobs_repository.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/pages/enrichment_jobs_page.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/presentation/controllers/growth_controller.dart';
import 'package:leadtend_app/features/crm_growth/presentation/pages/growth_page.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/controllers/outreach_controller.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/pages/outreach_page.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/repositories/pipeline_repository.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/controllers/pipeline_controller.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/pipeline_page.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/repositories/prospecting_repository.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/pages/prospecting_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/golden_fonts.dart';

const _business = 'Example International Business Services Limited';

const _contact = DirectoryContact(
  id: 'contact-1',
  fullName: 'Alexandra Example-Wellington',
  accountId: 'account-1',
  accountName: _business,
  jobTitle: 'Head of operations and customer success',
  isDecisionMaker: true,
  decisionRole: 'operations_director',
  contactPoints: [
    DirectoryContactPoint(
      id: 'point-1',
      channel: 'email',
      value: 'alexandra.example-wellington@example.com',
      isPrimary: true,
      isVerified: true,
    ),
  ],
);

const _account = DirectoryAccount(
  id: 'account-1',
  name: _business,
  domain: 'example-international-business-services.example.com',
  industry: 'Business consulting and managed services',
  city: 'Berlin',
  countryCode: 'DE',
  contactCount: 12,
  opportunityCount: 3,
  relationshipType: 'customer',
);

const _submission = ContactSubmission(
  id: 'submission-1',
  name: 'Alexandra Example-Wellington',
  email: 'alexandra.example-wellington@example.com',
  message:
      'We would like a managed website, CRM onboarding and a booking '
      'system for our Berlin office before the next quarter starts.',
  status: 'new',
  company: _business,
  serviceInterest: 'website_and_crm',
  sourcePage: '/services/website-design-and-development',
);

const _segment = SavedSegment(
  id: 'segment-1',
  name: 'Berlin professional services without a website',
  definition: SegmentDefinition(
    category: 'Business consulting and managed services',
    city: 'Berlin',
    countryCode: 'DE',
    status: 'qualified',
    segment: 'no_website',
    hasChannel: 'email',
    minRating: 4.5,
    minReviewCount: 100,
  ),
);

const _senderProfile = SenderProfile(
  id: 'sender-1',
  channel: 'email',
  displayName: 'display identities',
  handleOrAddress: 'customer-success@example.com',
  signature: 'LeadTend customer success, Berlin office',
  isDefault: true,
);

const _coverage = EnrichmentCoverage(
  leadsTotal: 20600,
  leadsWithWebsite: 14900,
  leadsWithoutWebsite: 5700,
  leadsAuditedSuccessfully: 12100,
  leadsWithFailedAttempt: 1800,
  leadsWithSkippedAttempt: 640,
  leadsNeverAttempted: 360,
  jobs: EnrichmentJobCounts(
    queued: 42,
    running: 6,
    succeeded: 12100,
    failed: 1800,
    skipped: 640,
    cancelled: 25,
  ),
  decisionMakersTotal: 6900,
  leadsWithDecisionMaker: 5400,
  competitorEdges: 3200,
  basis:
      'Counts cover every lead in this workspace; audited means a '
      'website audit finished successfully at least once.',
  latestRun: EnrichmentRun(
    id: 'run-1',
    kind: 'website_audit',
    status: 'completed',
    leadsConsidered: 20600,
    jobsEnqueued: 14900,
    skippedNoWebsite: 5700,
    skippedAlreadyInFlight: 120,
    competitorEdgesInserted: 3200,
  ),
);

const _decisionMaker = DecisionMaker(
  id: 'decision-maker-1',
  leadId: 'lead-1',
  fullName: 'Alexandra Example-Wellington',
  role: 'Head of operations and customer success',
  sourceUrl: 'https://example.com/about/leadership-team',
  source: 'public_website',
  evidence: 'Listed on the leadership page of the business website.',
  confidence: 92,
  businessName: _business,
);

const _edge = RelationshipEdge(
  id: 'edge-1',
  type: 'competitor',
  source: EdgeNode(type: 'lead', id: 'lead-1', label: _business),
  target: EdgeNode(
    type: 'lead',
    id: 'lead-2',
    label: 'Example Regional Consulting Group Limited',
  ),
  label: 'Same category and city',
  evidence: 'Both businesses offer consulting services in Berlin.',
  confidence: 78,
);

const _queueItem = OutreachQueueItem(
  id: 'queue-1',
  leadId: 'lead-1',
  businessName: _business,
  channel: 'email',
  status: 'planned',
  priority: 80,
  countryCode: 'DE',
  plannedDate: '2027-01-05',
  timezone: 'Europe/Berlin',
  windowStart: '09:00',
  windowEnd: '17:00',
  reason: 'Qualified lead without a website and a verified email.',
);

const _candidate = FirstBatchCandidate(
  leadId: 'lead-1',
  businessName: _business,
  segment: 'no_website',
  status: 'qualified',
  hasApprovedDraft: true,
  timezone: 'Europe/Berlin',
  timezoneKnown: true,
  reasons: [
    'Qualified and contactable by verified email',
    'No website, so the offer matches the recorded need',
  ],
  city: 'Berlin',
  countryCode: 'DE',
  industryGroup: 'Professional services',
  contactability: 88,
  priorityRank: 1,
  successProbability: 65,
);

const _suppression = Suppression(
  id: 'suppression-1',
  leadId: 'lead-1',
  reason: 'Asked not to be contacted about marketing offers again.',
  source: 'manual',
  channel: 'email',
);

const _job = EnrichmentJob(
  id: 'job-1',
  workspaceId: 'workspace-1',
  leadId: 'lead-1',
  businessName: _business,
  kind: 'provenance_verification',
  status: 'queued',
  priority: 80,
  attempts: 2,
  lastError: 'The business website did not answer within the timeout.',
);

final class _FixtureJobsRepository implements EnrichmentJobsRepository {
  @override
  Future<Result<EnrichmentJobPage>> list({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(EnrichmentJobPage(jobs: [_job], total: 1));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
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

const _stage = PipelineStage(
  id: 'stage-1',
  name: 'Qualified and awaiting proposal review',
  position: 1,
);

const _opportunity = Opportunity(
  id: 'opp-1',
  stageId: 'stage-1',
  name: 'Managed website and CRM onboarding for example business',
  status: 'open',
  accountName: _business,
  leadBusinessName: _business,
  amountUsd: 790,
  probabilityPercent: 65,
);

const _place = PlaceSummary(
  placeId: 'place-1',
  name: _business,
  category: 'Business consulting and managed services',
  city: 'Berlin',
  countryCode: 'DE',
  address: 'Example Street 123, 10115 Berlin, Germany',
  phone: '+49 30 0000000',
  websiteUrl: 'https://example.com/business-services',
  rating: 4.6,
  reviewCount: 128,
  hasWebsite: false,
);

final class _FixtureDirectoryRepository extends Fake
    implements DirectoryRepository {
  @override
  Future<Result<DirectoryContact>> contact(String id) async =>
      const Ok(_contact);

  @override
  Future<Result<DirectoryAccount>> account(String id) async =>
      const Ok(_account);

  @override
  Future<Result<Page<DirectoryAccount>>> accounts({
    String? search,
    int limit = 50,
    int offset = 0,
  }) async =>
      Ok(Page(items: [_account], total: 1, limit: limit, offset: offset));

  @override
  Future<Result<Page<DirectoryContact>>> contacts({
    String? search,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async =>
      Ok(Page(items: [_contact], total: 1, limit: limit, offset: offset));

  @override
  Future<Result<List<DirectoryContactPoint>>> contactPoints(
    DirectoryTarget target,
    String ownerId,
  ) async => const Ok([
    DirectoryContactPoint(
      id: 'point-phone',
      channel: 'phone',
      value: '+49 30 555 0102',
      isPrimary: true,
      isVerified: true,
      source: 'qualification_call',
    ),
    DirectoryContactPoint(
      id: 'point-email',
      channel: 'email',
      value: 'operations@example.com',
      source: 'directory_listing',
    ),
  ]);
}

final class _FixturePipelineRepository extends Fake
    implements PipelineRepository {
  @override
  Future<Result<PipelineStage>> stage(String id) async => const Ok(_stage);
}

final class _FixtureLeadsRepository extends Fake implements LeadsRepository {
  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async => Ok(
    Page(
      items: [
        const Lead(JsonRecord({'id': 'lead-1', 'business_name': _business})),
      ],
      total: 1,
      limit: limit,
      offset: offset,
    ),
  );
}

final class _FixtureProspectingRepository implements ProspectingRepository {
  @override
  Future<Result<ProviderStatus>> providerStatus() async => const Ok(
    ProviderStatus(provider: 'geoapify', attribution: 'Powered by Geoapify'),
  );

  @override
  Future<Result<ProspectingSearchPage>> search(
    ProspectingSearchInput input,
  ) async => const Ok(
    ProspectingSearchPage(
      results: [_place],
      provider: 'geoapify',
      attribution: 'Powered by Geoapify',
    ),
  );

  @override
  Future<Result<PlaceSummary>> placeDetails(String placeId) async =>
      const Ok(_place);

  @override
  Future<Result<List<SearchHistoryEntry>>> history({int limit = 50}) async =>
      const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

const _permissions = <String>[
  Perm.contactsView,
  Perm.contactsCreate,
  Perm.contactsUpdate,
  Perm.contactsDelete,
  Perm.accountsView,
  Perm.accountsCreate,
  Perm.accountsUpdate,
  Perm.accountsDelete,
  Perm.accountsBulkUpdate,
  Perm.contactSubmissionsView,
  Perm.contactSubmissionsManage,
  Perm.segmentsView,
  Perm.segmentsManage,
  Perm.segmentsExecute,
  Perm.senderProfilesView,
  Perm.senderProfilesManage,
  Perm.enrichmentView,
  Perm.enrichmentRun,
  Perm.outreachView,
  Perm.outreachManage,
  Perm.enrichmentJobsView,
  Perm.enrichmentJobsManage,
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
  Perm.opportunitiesView,
  Perm.opportunitiesCreate,
  Perm.pipelineStagesView,
  Perm.pipelineStagesManage,
  Perm.leadsView,
  Perm.leadContactView,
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
      contactsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_contact], total: 1, limit: 50, offset: 0),
      ),
      accountsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_account], total: 1, limit: 50, offset: 0),
      ),
      submissionsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_submission], total: 1, limit: 50, offset: 0),
      ),
      segmentsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_segment], total: 1, limit: 50, offset: 0),
      ),
      senderProfilesProvider.overrideWith(
        (ref) async => const [_senderProfile],
      ),
      coverageProvider.overrideWith((ref) async => _coverage),
      decisionMakersProvider.overrideWith(
        (ref) async =>
            const Page(items: [_decisionMaker], total: 1, limit: 50, offset: 0),
      ),
      edgesProvider.overrideWith(
        (ref) async =>
            const Page(items: [_edge], total: 1, limit: 50, offset: 0),
      ),
      outreachQueueProvider.overrideWith(
        (ref) async => const OutreachQueuePage(
          items: [_queueItem],
          total: 1,
          dailyCap: 25,
        ),
      ),
      firstBatchProvider.overrideWith(
        (ref) async => const FirstBatch(items: [_candidate], dailyCap: 25),
      ),
      suppressionsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_suppression], total: 1, limit: 50, offset: 0),
      ),
      outreachSettingsProvider.overrideWith(
        (ref) async => const OutreachSettings(
          dailyCap: 25,
          windowStart: '09:00',
          windowEnd: '17:00',
          persisted: true,
        ),
      ),
      enrichmentJobsRepositoryProvider.overrideWithValue(
        _FixtureJobsRepository(),
      ),
      directoryRepositoryProvider.overrideWithValue(
        _FixtureDirectoryRepository(),
      ),
      pipelineRepositoryProvider.overrideWithValue(
        _FixturePipelineRepository(),
      ),
      leadsRepositoryProvider.overrideWithValue(_FixtureLeadsRepository()),
      aiRepositoryProvider.overrideWithValue(_FixtureAiRepository()),
      prospectingRepositoryProvider.overrideWithValue(
        _FixtureProspectingRepository(),
      ),
      opportunitiesProvider.overrideWith(
        (ref) async => const Page<Opportunity>(
          items: [_opportunity],
          total: 1,
          limit: 50,
          offset: 0,
        ),
      ),
      pipelineStagesProvider.overrideWith((ref) async => const [_stage]),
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

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 250)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(360, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 8 && finder.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 400));
  }
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder.first, warnIfMissed: false);
  await _settle(tester);
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

Future<void> _tapTooltip(WidgetTester tester, String tooltip) =>
    _tap(tester, find.byTooltip(tooltip));

Future<void> _tapTab(WidgetTester tester, String label) async {
  final tab = find.text(label).first;
  await tester.ensureVisible(tab);
  await tester.pump(const Duration(milliseconds: 300));
  final chip = find.ancestor(of: tab, matching: find.byType(ChoiceChip));
  await tester.tap(chip.evaluate().isNotEmpty ? chip.first : tab);
  await _settle(tester);
}

Future<void> _searchProspect(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'business consulting');
  // The tab is also labelled Search; tap the submit button itself.
  await _tap(tester, find.widgetWithText(FilledButton, 'Search'));
}

typedef _Surface = ({
  Widget Function() page,
  Future<void> Function(WidgetTester tester) open,
  String marker,
});

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final surfaces = <String, _Surface>{
    'new contact dialog': (
      page: DirectoryPage.new,
      open: (t) => _tapText(t, 'New contact'),
      marker: 'Full name',
    ),
    'new account dialog': (
      page: DirectoryPage.new,
      open: (t) async {
        await _tapTab(t, 'Accounts');
        await _tapText(t, 'New account');
      },
      marker: 'Domain',
    ),
    'add contact point dialog': (
      page: () => const ContactDetailPage(contactId: 'contact-1'),
      open: (t) => _tapTooltip(t, 'Add contact point'),
      marker: 'Value',
    ),
    'contact point actions menu': (
      page: () => const ContactDetailPage(contactId: 'contact-1'),
      open: (t) => _tapTooltip(t, 'Contact point actions'),
      marker: 'Do not contact',
    ),
    'new segment dialog': (
      page: GrowthPage.new,
      open: (t) async {
        await _tapTab(t, 'Segments');
        await _tapText(t, 'New segment');
      },
      marker: 'Segment name',
    ),
    'new sender profile dialog': (
      page: GrowthPage.new,
      open: (t) async {
        await _tapTab(t, 'Sender profiles');
        await _tapText(t, 'New profile');
      },
      marker: 'Handle or address',
    ),
    'sender profile actions menu': (
      page: GrowthPage.new,
      open: (t) async {
        await _tapTab(t, 'Sender profiles');
        await _tapTooltip(t, 'Profile actions');
      },
      marker: 'Delete',
    ),
    'edit sender profile dialog': (
      page: GrowthPage.new,
      open: (t) async {
        await _tapTab(t, 'Sender profiles');
        await _tapTooltip(t, 'Profile actions');
        await _tapText(t, 'Edit');
      },
      marker: 'Handle or address',
    ),
    'start enrichment run dialog': (
      page: EnrichmentPage.new,
      open: (t) => _tapText(t, 'Start run'),
      marker: 'Max leads considered',
    ),
    'generate competitor edges dialog': (
      page: EnrichmentPage.new,
      open: (t) async {
        await _tapTab(t, 'Edges');
        await _tapText(t, 'Generate competitor edges');
      },
      marker: 'Max edges this pass',
    ),
    'queue enrichment job dialog': (
      page: EnrichmentJobsPage.new,
      open: (t) => _tapText(t, 'Queue job'),
      marker: 'Lead ID (UUID)',
    ),
    'enrichment job details dialog': (
      page: EnrichmentJobsPage.new,
      open: (t) => _tapText(t, 'View'),
      marker: 'Job ID',
    ),
    'update enrichment job dialog': (
      page: EnrichmentJobsPage.new,
      open: (t) => _tapText(t, 'Update status'),
      marker: 'Last error (optional)',
    ),
    'plan outreach dialog': (
      page: OutreachPage.new,
      open: (t) async {
        await _tapTab(t, 'First batch');
        await _tapText(t, 'Plan outreach');
      },
      marker: 'Priority (optional)',
    ),
    'suppress lead dialog': (
      page: OutreachPage.new,
      open: (t) async {
        await _tapTab(t, 'First batch');
        await _tapText(t, 'Suppress lead');
      },
      marker: 'All channels (sets do-not-contact)',
    ),
    'outreach settings dialog': (
      page: OutreachPage.new,
      open: (t) async {
        await _tapTab(t, 'Settings');
        await _tapText(t, 'Edit');
      },
      marker: 'Daily cap (owner rule',
    ),
    'remove suppression confirm': (
      page: OutreachPage.new,
      open: (t) async {
        await _tapTab(t, 'Suppressions');
        await _tapText(t, 'Remove suppression');
      },
      marker: 'Remove suppression?',
    ),
    'approve ai suggestion dialog': (
      page: AiPage.new,
      open: (t) async {
        await _tapTab(t, 'Suggestions');
        await _tapText(t, 'Approve');
      },
      marker: 'Decision note (optional)',
    ),
    'reject ai suggestion dialog': (
      page: AiPage.new,
      open: (t) async {
        await _tapTab(t, 'Suggestions');
        await _tapText(t, 'Reject');
      },
      marker: 'Decision note (optional)',
    ),
    'run ai engine dialog': (
      page: AiPage.new,
      open: (t) => _tapText(t, 'Run now'),
      marker: 'manual reassessment cycle',
    ),
    'start analysis batch dialog': (
      page: AiPage.new,
      open: (t) async {
        await _tapTab(t, 'Analysis');
        await _tapText(t, 'Start batch');
      },
      marker: 'Max leads to enqueue',
    ),
    'edit ai budget dialog': (
      page: AiPage.new,
      open: (t) async {
        await _tapTab(t, 'Budget');
        await _tapText(t, 'Edit budget');
      },
      marker: 'Edit AI budget',
    ),
    'prospect place details dialog': (
      page: ProspectingPage.new,
      open: (t) async {
        await _searchProspect(t);
        await _tapText(t, 'Details');
      },
      marker: 'Segment on save',
    ),
    'save prospect as lead dialog': (
      page: ProspectingPage.new,
      open: (t) async {
        await _searchProspect(t);
        await _tapText(t, 'Save as lead');
      },
      marker: 'Notes (optional)',
    ),
    'new opportunity dialog': (
      page: PipelinePage.new,
      open: (t) => _tapText(t, 'New opportunity'),
      marker: 'Pipeline stage',
    ),
    'new pipeline stage dialog': (
      page: PipelinePage.new,
      open: (t) async {
        await _tapTab(t, 'Stages');
        await _tapText(t, 'New stage');
      },
      marker: 'marks it won',
    ),
    'pipeline stage detail dialog': (
      page: PipelinePage.new,
      open: (t) async {
        await _tapTab(t, 'Stages');
        await _tapText(t, 'Qualified and awaiting proposal review');
      },
      marker: 'Lost stage',
    ),
    'edit pipeline stage dialog': (
      page: PipelinePage.new,
      open: (t) async {
        await _tapTab(t, 'Stages');
        await _tapTooltip(t, 'Edit stage');
      },
      marker: 'marks it won',
    ),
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
                _app(entry.value.page(), light: light, scale: scale),
              );
              await entry.value.open(tester);
              expect(
                find.textContaining(entry.value.marker),
                findsWidgets,
                reason: '${entry.key} marker not rendered',
              );
              expect(
                tester.takeException(),
                isNull,
                reason: '${entry.key} overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await _pump(
          tester,
          _app(entry.value.page(), light: false, scale: 2),
          size: const Size(1280, 1000),
        );
        await entry.value.open(tester);
        expect(find.textContaining(entry.value.marker), findsWidgets);
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, _app(entry.value.page(), light: true, scale: 1.3));
        await entry.value.open(tester);
        expect(find.textContaining(entry.value.marker), findsWidgets);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
