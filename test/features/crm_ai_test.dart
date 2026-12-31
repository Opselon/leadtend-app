//: AI center (14 backend operations: 7 ai-engine + 7 ai,
// of which only ai-engine/status was referenced before, by
// crm_operations; OpenAPI audit denominator 333 operations /
// 253 paths). Payload-contract tests capture the exact
// method/path/query/body the real repository emits against the
// real envelopes (bare typed objects, {items,total,limit,offset}
// lists, data-envelope {data:{...}} only for GET /ai/overview); widget
// tests prove no-view fetches nothing, each tab/section fetches
// only with its own view key, writes render only with the exact
// write keys (batch start also needs scope all), and approval
// states its internal-only, never-sends effect.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_ai/data/datasources/ai_remote_datasource.dart';
import 'package:leadtend_app/features/crm_ai/data/repositories/ai_repository_impl.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/domain/repositories/ai_repository.dart';
import 'package:leadtend_app/features/crm_ai/presentation/pages/ai_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

AiRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return AiRepositoryImpl(
    AiRemoteDataSource(ApiClient(cookieStore: SecureCookieStore(), dio: dio)),
  );
}

const _runJson = <String, Object?>{
  'id': 'r1',
  'workspace_id': 'w1',
  'trigger': 'manual',
  'slot_start': '2026-12-28T00:00:00Z',
  'status': 'succeeded',
  'reason': null,
  'batch_size': 10,
  'leads_selected': 8,
  'leads_succeeded': 7,
  'leads_failed': 1,
  'prompt_version': 'ai-engine-v1',
  'model': 'model-x',
  'prompt_tokens': 100,
  'completion_tokens': 50,
  'total_tokens': 150,
  'cost_usd_micros': 1234,
  'started_at': '2026-12-28T00:00:00Z',
  'finished_at': '2026-12-28T00:01:00Z',
  'created_at': '2026-12-28T00:00:00Z',
};

const _statusJson = <String, Object?>{
  'enabled': true,
  'provider_configured': true,
  'provider': 'nine_router',
  'model': 'model-x',
  'provider_reason': null,
  'interval_minutes': 5,
  'batch_size': 10,
  'daily_token_cap': 100000,
  'stale_hours': 72,
  'prompt_version': 'ai-engine-v1',
  'next_run_at': '2026-12-28T00:05:00Z',
  'last_run': _runJson,
  'running_run': null,
  'leads_total': 100,
  'leads_assessed': 40,
  'leads_pending_assessment': 60,
  'suggestions_pending': 3,
  'suggestions_approved': 5,
  'suggestions_rejected': 2,
  'runs_total': 9,
  'runs_succeeded': 7,
  'runs_partial': 1,
  'runs_failed': 1,
  'runs_skipped': 0,
  'tokens_today_counted': 5000,
  'tokens_today_reported': 4500,
  'cost_today_usd_micros': null,
  'tokens_all_time_reported': 90000,
  'cost_all_time_usd_micros': 250000,
  'sent': false,
};

const _suggestionJson = <String, Object?>{
  'id': 's1',
  'workspace_id': 'w1',
  'run_id': 'r1',
  'lead_id': 'l1',
  'business_name': 'Dental One',
  'selection_reason': 'new',
  'status': 'pending',
  'current_status': 'new',
  'suggested_status': 'qualified',
  'score': 82,
  'confidence': 74,
  'summary': 'Strong fit signals on the lead website.',
  'next_action': 'Call the owner',
  'next_action_due_in_days': 2,
  'service_potential': [
    {
      'slug': 'seo',
      'potential': 80,
      'rationale': 'Weak search presence',
      'confidence': 70,
    },
  ],
  'negotiation_approach': 'Lead with audit findings',
  'risks': ['No budget signal'],
  'evidence': [
    {'field': 'website', 'detail': 'No online booking'},
  ],
  'output': {'score': 82},
  'model': 'model-x',
  'prompt_version': 'ai-engine-v1',
  'prompt_tokens': 100,
  'completion_tokens': 50,
  'total_tokens': 150,
  'cost_usd_micros': null,
  'latency_ms': 900,
  'decided_by': null,
  'decided_at': null,
  'decision_note': null,
  'applied_status': false,
  'created_task_id': null,
  'created_at': '2026-12-28T00:00:00Z',
};

const _batchJson = <String, Object?>{
  'id': 'b1',
  'workspace_id': 'w1',
  'status': 'in_progress',
  'force': false,
  'batch_limit': 50,
  'concurrency_cap': 2,
  'prompt_version': 'lead-analysis-v1',
  'total_leads': 100,
  'enqueued_count': 40,
  'skipped_already_analyzed': 55,
  'skipped_in_flight': 5,
  'queued': 30,
  'running': 2,
  'succeeded': 8,
  'failed': 0,
  'usage_calls': 8,
  'usage_total_tokens': null,
  'usage_cost_usd_micros': null,
  'requested_by': 'u1',
  'created_at': '2026-12-28T00:00:00Z',
  'updated_at': '2026-12-28T00:01:00Z',
};

void main() {
  group('payload contract (14 operations)', () {
    test('engine status/overview/runs/suggestions reads', () async {
      final adapter = _CaptureAdapter()..responseBody = _statusJson;
      final repo = _repo(adapter);
      final status = await repo.engineStatus();
      expect(adapter.calls.last.$1, 'GET');
      expect(adapter.calls.last.$2, endsWith('/api/v1/ai-engine/status'));
      expect(status.valueOrNull!.suggestionsPending, 3);
      expect(status.valueOrNull!.lastRun!.leadsSucceeded, 7);
      // Unreported cost stays null, never zero.
      expect(status.valueOrNull!.costTodayUsdMicros, isNull);
      expect(status.valueOrNull!.sent, isFalse);

      adapter.responseBody = {
        'status': _statusJson,
        'runs': [_runJson],
        'suggestions': [_suggestionJson],
        'sent': false,
      };
      final overview = await repo.engineOverview();
      expect(adapter.calls.last.$2, endsWith('/api/v1/ai-engine/overview'));
      expect(overview.valueOrNull!.runs.single.trigger, 'manual');
      expect(overview.valueOrNull!.suggestions.single.score, 82);

      adapter.responseBody = {
        'items': [_runJson],
        'total': 1,
        'limit': 25,
        'offset': 0,
      };
      final runs = await repo.engineRuns(limit: 25);
      expect(adapter.calls.last.$2, contains('/ai-engine/runs'));
      expect(adapter.calls.last.$2, contains('limit=25'));
      expect(runs.valueOrNull!.total, 1);

      adapter.responseBody = {
        'items': [_suggestionJson],
        'total': 1,
        'limit': 50,
        'offset': 0,
      };
      final suggestions = await repo.suggestions(status: 'pending');
      expect(adapter.calls.last.$2, contains('/ai-engine/suggestions'));
      expect(adapter.calls.last.$2, contains('status=pending'));
      expect(
        suggestions.valueOrNull!.items.single.servicePotential.single.slug,
        'seo',
      );
      expect(
        suggestions.valueOrNull!.items.single.evidence.single.field,
        'website',
      );
      expect(suggestions.valueOrNull!.items.single.costUsdMicros, isNull);
    });

    test('engine approve/reject/run writes', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'suggestion': {
            ..._suggestionJson,
            'status': 'approved',
            'applied_status': true,
            'created_task_id': 't1',
          },
          'lead_status': 'qualified',
          'sent': false,
        };
      final repo = _repo(adapter);
      final decision = await repo.approveSuggestion('s1', note: 'looks right');
      expect(adapter.calls.last.$1, 'POST');
      expect(
        adapter.calls.last.$2,
        endsWith('/api/v1/ai-engine/suggestions/s1/approve'),
      );
      expect(adapter.calls.last.$3, {'note': 'looks right'});
      expect(decision.valueOrNull!.leadStatus, 'qualified');
      expect(decision.valueOrNull!.suggestion.appliedStatus, isTrue);
      expect(decision.valueOrNull!.sent, isFalse);

      // Omitted note stays omitted.
      await repo.rejectSuggestion('s1');
      expect(
        adapter.calls.last.$2,
        endsWith('/api/v1/ai-engine/suggestions/s1/reject'),
      );
      expect(adapter.calls.last.$3, <String, Object?>{});

      adapter
        ..statusCode = 202
        ..responseBody = {
          'accepted': true,
          'trigger': 'manual',
          'message': 'AI Engine cycle started',
        };
      final trigger = await repo.triggerRun();
      expect(adapter.calls.last.$1, 'POST');
      expect(adapter.calls.last.$2, endsWith('/api/v1/ai-engine/run'));
      expect(trigger.valueOrNull!.accepted, isTrue);
    });

    test('ai status/usage/overview reads', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'provider': 'nine_router',
          'configured': true,
          'base_url': 'https://router.example',
          'model': 'model-x',
          'reason': null,
          'prompt_version': 'lead-analysis-v1',
          'usage': {
            'calls': 10,
            'succeeded': 9,
            'failed': 1,
            'prompt_tokens': 1000,
            'completion_tokens': 500,
            'total_tokens': 1500,
            'cost_usd_micros': null,
            'cost_reported_calls': 0,
          },
        };
      final repo = _repo(adapter);
      final status = await repo.providerStatus();
      expect(adapter.calls.last.$2, endsWith('/api/v1/ai/status'));
      expect(status.valueOrNull!.usage.calls, 10);
      expect(status.valueOrNull!.usage.costUsdMicros, isNull);

      adapter.responseBody = {
        'items': [
          {
            'id': 'e1',
            'provider': 'nine_router',
            'operation': 'lead_analysis',
            'status': 'succeeded',
            'lead_id': 'l1',
            'job_id': 'j1',
            'model': 'model-x',
            'prompt_version': 'lead-analysis-v1',
            'prompt_tokens': 100,
            'completion_tokens': 50,
            'total_tokens': 150,
            'cost_usd_micros': 999,
            'latency_ms': 800,
            'error_code': null,
            'created_at': '2026-12-28T00:00:00Z',
          },
        ],
        'total': 1,
        'limit': 50,
        'offset': 0,
      };
      final usage = await repo.usage();
      expect(adapter.calls.last.$2, contains('/api/v1/ai/usage'));
      expect(usage.valueOrNull!.items.single.operation, 'lead_analysis');

      // data envelope, exact backend ai_overview_data shape.
      adapter.responseBody = {
        'data': {
          'approval_queue': {
            'awaiting_approval_count': 2,
            'recent': [
              {
                'id': 'd1',
                'lead_id': 'l1',
                'business_name': 'Dental One',
                'channel': 'email',
                'status': 'awaiting_approval',
                'generation_source': 'ai',
                'created_at': '2026-12-28T00:00:00Z',
              },
            ],
          },
          'analysis_jobs': {
            'queued': 3,
            'running': 1,
            'succeeded': 20,
            'failed': 2,
          },
          'prompt_versions_in_use': ['lead-analysis-v1', 'ai-engine-v1'],
        },
      };
      final center = await repo.centerOverview();
      expect(adapter.calls.last.$2, endsWith('/api/v1/ai/overview'));
      expect(center.valueOrNull!.awaitingApprovalCount, 2);
      expect(
        center.valueOrNull!.recentDrafts.single.businessName,
        'Dental One',
      );
      expect(center.valueOrNull!.jobsSucceeded, 20);
      expect(center.valueOrNull!.promptVersionsInUse, hasLength(2));
    });

    test('analysis coverage/batches reads + start batch', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'total_leads': 100,
          'analyzed_leads': 40,
          'remaining_leads': 55,
          'in_flight_leads': 5,
          'failed_leads': 3,
          'jobs_queued': 30,
          'jobs_running': 2,
          'jobs_succeeded': 40,
          'jobs_failed': 3,
        };
      final repo = _repo(adapter);
      final coverage = await repo.analysisCoverage();
      expect(adapter.calls.last.$2, endsWith('/api/v1/ai/analysis/coverage'));
      expect(coverage.valueOrNull!.analyzedLeads, 40);

      adapter.responseBody = {
        'items': [_batchJson],
        'total': 1,
        'limit': 50,
        'offset': 0,
      };
      final batches = await repo.analysisBatches();
      expect(adapter.calls.last.$2, contains('/api/v1/ai/analysis/batches'));
      expect(batches.valueOrNull!.items.single.enqueuedCount, 40);
      expect(batches.valueOrNull!.items.single.usageTotalTokens, isNull);

      adapter.responseBody = _batchJson;
      final batch = await repo.analysisBatch('b1');
      expect(adapter.calls.last.$2, endsWith('/api/v1/ai/analysis/batches/b1'));
      expect(batch.valueOrNull!.status, 'in_progress');

      adapter.statusCode = 202;
      final started = await repo.startAnalysisBatch(
        batchLimit: 100,
        concurrencyCap: 4,
        force: true,
      );
      expect(adapter.calls.last.$1, 'POST');
      expect(adapter.calls.last.$2, endsWith('/api/v1/ai/analysis/batches'));
      expect(adapter.calls.last.$3, {
        'batch_limit': 100,
        'concurrency_cap': 4,
        'force': true,
      });
      expect(started.valueOrNull!.id, 'b1');

      // Omitted fields stay omitted (server defaults 50/2/false).
      await repo.startAnalysisBatch();
      expect(adapter.calls.last.$3, <String, Object?>{});
    });
  });

  group('permission gating', () {
    testWidgets('no AI view key: honest no-access, zero fetches', (
      tester,
    ) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(_harness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(fake.calls, isEmpty);
    });

    testWidgets('engine view only: sections lazy, no write actions', (
      tester,
    ) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.aiEngineView, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Run now'), findsNothing);
      expect(find.text('AI Engine status'), findsOneWidget);
      // Only the engine sections fetched; provider/center need
      // their own keys, other tabs are lazy.
      expect(fake.calls, ['engineStatus', 'engineOverview']);
      await tester.tap(find.text('Suggestions'));
      await tester.pumpAndSettle();
      expect(find.text('Approve'), findsNothing);
      expect(find.text('Reject'), findsNothing);
      expect(fake.calls, ['engineStatus', 'engineOverview', 'suggestions']);
      // No coverage view and no analysis run: tab is not offered.
      expect(find.text('Analysis'), findsNothing);
    });

    testWidgets('decide + run: approve states internal-only effect', (
      tester,
    ) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.aiEngineView, scope: 'all'),
          GrantedPermission(key: Perm.aiEngineDecide, scope: 'all'),
          GrantedPermission(key: Perm.aiEngineRun, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Run now'), findsOneWidget);
      await tester.tap(find.text('Suggestions'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(find.textContaining('internal follow-up task'), findsOneWidget);
      expect(find.textContaining('Nothing is sent'), findsOneWidget);
      await tester.tap(find.text('Approve').last);
      await tester.pumpAndSettle();
      expect(fake.calls, contains('approve:s1'));
      expect(find.textContaining('Nothing was sent'), findsWidgets);
    });

    testWidgets('analysis: coverage view reads, batch start needs '
        'run scope all', (tester) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.analysisCoverageView, scope: 'all'),
          GrantedPermission(key: Perm.aiAnalysisRun, scope: 'assigned'),
        ]),
      );
      await tester.pumpAndSettle();
      // Overview has no section for these keys: nothing fetched.
      expect(fake.calls, isEmpty);
      await tester.tap(find.text('Analysis'));
      await tester.pumpAndSettle();
      expect(find.text('Start batch'), findsNothing);
      expect(find.textContaining('assigned-scope'), findsOneWidget);
      expect(fake.calls, [
        'coverageSummary',
        'analysisCoverage',
        'analysisBatches',
      ]);
    });

    testWidgets('analysis run scope all: start batch flow', (tester) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.analysisCoverageView, scope: 'all'),
          GrantedPermission(key: Perm.aiAnalysisRun, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analysis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start batch'));
      await tester.pumpAndSettle();
      expect(find.textContaining('asynchronously'), findsOneWidget);
      await tester.tap(find.text('Start batch').last);
      await tester.pumpAndSettle();
      expect(fake.startedBatch, (50, 2, false));
      expect(find.textContaining('job(s) enqueued'), findsOneWidget);
    });

    testWidgets('usage view only: usage tab fetches, overview center', (
      tester,
    ) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.aiUsageView, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('AI center'), findsOneWidget);
      expect(fake.calls, ['centerOverview']);
      await tester.tap(find.text('Usage'));
      await tester.pumpAndSettle();
      expect(fake.calls, ['centerOverview', 'usage']);
      expect(find.textContaining('Lead analysis'), findsOneWidget);
    });
  });
}

Widget _harness(AiRepository repository, List<GrantedPermission> permissions) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      aiRepositoryProvider.overrideWithValue(repository),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: permissions.isEmpty ? 'customer' : 'staff',
          roleName: 'Test',
          permissions: permissions,
        ),
      ),
    ],
    child: MaterialApp(
      theme: LtTheme.dark(),
      home: const Scaffold(body: AiPage()),
    ),
  );
}

final class _FakeRepository implements AiRepository {
  final List<String> calls = [];
  (int, int, bool)? startedBatch;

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

  static const _run = AiEngineRun(
    id: 'r1',
    trigger: 'manual',
    status: 'succeeded',
    batchSize: 10,
    leadsSelected: 8,
    leadsSucceeded: 7,
    leadsFailed: 1,
    promptVersion: 'ai-engine-v1',
  );

  static const _status = AiEngineStatus(
    enabled: true,
    providerConfigured: true,
    provider: 'nine_router',
    model: 'model-x',
    intervalMinutes: 5,
    batchSize: 10,
    dailyTokenCap: 100000,
    staleHours: 72,
    promptVersion: 'ai-engine-v1',
    leadsTotal: 100,
    leadsAssessed: 40,
    leadsPendingAssessment: 60,
    suggestionsPending: 1,
    suggestionsApproved: 5,
    suggestionsRejected: 2,
    runsTotal: 9,
    runsSucceeded: 7,
    runsPartial: 1,
    runsFailed: 1,
    runsSkipped: 0,
    tokensTodayCounted: 5000,
    sent: false,
  );

  static const _suggestion = AiSuggestion(
    id: 's1',
    leadId: 'l1',
    businessName: 'Dental One',
    selectionReason: 'new',
    status: 'pending',
    currentStatus: 'new',
    suggestedStatus: 'qualified',
    score: 82,
    confidence: 74,
    summary: 'Strong fit signals.',
    nextAction: 'Call the owner',
    nextActionDueInDays: 2,
    servicePotential: [],
    negotiationApproach: 'Lead with audit findings',
    risks: [],
    evidence: [],
    promptVersion: 'ai-engine-v1',
    appliedStatus: false,
  );

  static const _batch = AnalysisBatch(
    id: 'b1',
    status: 'in_progress',
    force: false,
    batchLimit: 50,
    concurrencyCap: 2,
    promptVersion: 'lead-analysis-v1',
    totalLeads: 100,
    enqueuedCount: 40,
    skippedAlreadyAnalyzed: 55,
    skippedInFlight: 5,
    queued: 30,
    running: 2,
    succeeded: 8,
    failed: 0,
    usageCalls: 8,
  );

  @override
  Future<Result<AiEngineStatus>> engineStatus() async {
    calls.add('engineStatus');
    return const Ok(_status);
  }

  @override
  Future<Result<AiEngineOverview>> engineOverview() async {
    calls.add('engineOverview');
    return const Ok(
      AiEngineOverview(
        status: _status,
        runs: [_run],
        suggestions: [_suggestion],
        sent: false,
      ),
    );
  }

  @override
  Future<Result<Page<AiEngineRun>>> engineRuns({
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('engineRuns');
    return const Ok(Page(items: [_run], total: 1, limit: 50, offset: 0));
  }

  @override
  Future<Result<Page<AiSuggestion>>> suggestions({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('suggestions');
    return const Ok(Page(items: [_suggestion], total: 1, limit: 50, offset: 0));
  }

  @override
  Future<Result<AiDecision>> approveSuggestion(
    String id, {
    String? note,
  }) async {
    calls.add('approve:$id');
    return const Ok(
      AiDecision(
        suggestion: AiSuggestion(
          id: 's1',
          leadId: 'l1',
          businessName: 'Dental One',
          selectionReason: 'new',
          status: 'approved',
          currentStatus: 'new',
          suggestedStatus: 'qualified',
          score: 82,
          confidence: 74,
          summary: 'Strong fit signals.',
          nextAction: 'Call the owner',
          nextActionDueInDays: 2,
          servicePotential: [],
          negotiationApproach: 'Lead with audit findings',
          risks: [],
          evidence: [],
          promptVersion: 'ai-engine-v1',
          appliedStatus: true,
          createdTaskId: 't1',
        ),
        leadStatus: 'qualified',
        sent: false,
      ),
    );
  }

  @override
  Future<Result<AiDecision>> rejectSuggestion(String id, {String? note}) async {
    calls.add('reject:$id');
    return const Ok(
      AiDecision(suggestion: _suggestion, leadStatus: 'new', sent: false),
    );
  }

  @override
  Future<Result<AiTrigger>> triggerRun() async {
    calls.add('triggerRun');
    return const Ok(
      AiTrigger(
        accepted: true,
        trigger: 'manual',
        message: 'AI Engine cycle started',
      ),
    );
  }

  @override
  Future<Result<AiProviderStatus>> providerStatus() async {
    calls.add('providerStatus');
    return const Ok(
      AiProviderStatus(
        provider: 'nine_router',
        configured: true,
        model: 'model-x',
        promptVersion: 'lead-analysis-v1',
        usage: AiUsageTotals(
          calls: 10,
          succeeded: 9,
          failed: 1,
          costReportedCalls: 0,
        ),
      ),
    );
  }

  @override
  Future<Result<Page<AiUsageEvent>>> usage({
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('usage');
    return const Ok(
      Page(
        items: [
          AiUsageEvent(
            id: 'e1',
            provider: 'nine_router',
            operation: 'lead_analysis',
            status: 'succeeded',
            model: 'model-x',
            totalTokens: 150,
          ),
        ],
        total: 1,
        limit: 50,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<AiCenterOverview>> centerOverview() async {
    calls.add('centerOverview');
    return const Ok(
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
  }

  @override
  @override
  Future<Result<CoverageEnqueueResult>> enqueueCoverage() async {
    calls.add('enqueueCoverage');
    return const Ok(CoverageEnqueueResult(inserted: 2, requeued: 1));
  }

  @override
  Future<Result<AnalysisCoverageSummary>> coverageSummary() async {
    calls.add('coverageSummary');
    return const Ok(
      AnalysisCoverageSummary(
        analysisVersion: 'v1',
        enabled: true,
        aiConfigured: true,
        concurrency: 2,
        maxAttempts: 3,
        staleDays: 30,
        totalLeads: 100,
        complete: 40,
        queued: 30,
        running: 2,
        incomplete: 5,
        failed: 3,
        missing: 20,
        coveragePercent: 40,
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
  }

  @override
  Future<Result<AnalysisCoverage>> analysisCoverage() async {
    calls.add('analysisCoverage');
    return const Ok(
      AnalysisCoverage(
        totalLeads: 100,
        analyzedLeads: 40,
        remainingLeads: 55,
        inFlightLeads: 5,
        failedLeads: 3,
        jobsQueued: 30,
        jobsRunning: 2,
        jobsSucceeded: 40,
        jobsFailed: 3,
      ),
    );
  }

  @override
  Future<Result<Page<AnalysisBatch>>> analysisBatches({
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('analysisBatches');
    return const Ok(Page(items: [_batch], total: 1, limit: 50, offset: 0));
  }

  @override
  Future<Result<AnalysisBatch>> analysisBatch(String id) async {
    calls.add('analysisBatch:$id');
    return const Ok(_batch);
  }

  @override
  Future<Result<AnalysisBatch>> startAnalysisBatch({
    int? batchLimit,
    int? concurrencyCap,
    bool? force,
  }) async {
    calls.add('startAnalysisBatch');
    startedBatch = (batchLimit ?? 0, concurrencyCap ?? 0, force ?? false);
    return const Ok(_batch);
  }
}
