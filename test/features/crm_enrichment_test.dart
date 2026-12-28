// Wave 26: enrichment (7 backend operations, previously 0/7 in
// the OpenAPI audit of 333 operations / 253 paths; the separate
// enrichment-jobs 0/3 is deliberately not wired).
// Payload-contract tests capture the exact method/path/query/body
// the real repository emits against the Wave6 envelopes
// ({data:{...}} objects, {items,total} lists); widget tests prove
// the page fetches nothing without enrichment.view, write actions
// render only with enrichment.run, tabs fetch lazily, and the
// run/generate flows report server state honestly (async drain,
// never a completed-audit claim).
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
import 'package:leadtend_app/features/crm_enrichment/data/datasources/enrichment_remote_datasource.dart';
import 'package:leadtend_app/features/crm_enrichment/data/repositories/enrichment_repository_impl.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/repositories/enrichment_repository.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/pages/enrichment_page.dart';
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

EnrichmentRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return EnrichmentRepositoryImpl(
    EnrichmentRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _runJson = <String, Object?>{
  'id': 'r1',
  'workspace_id': 'w1',
  'kind': 'website_audit',
  'status': 'queued',
  'requested_by': 'u1',
  'leads_considered': 10,
  'jobs_enqueued': 7,
  'skipped_no_website': 2,
  'skipped_already_in_flight': 1,
  'competitor_edges_inserted': 3,
  'created_at': '2026-12-28T00:00:00Z',
  'started_at': null,
  'finished_at': null,
  'jobs': {
    'queued': 7,
    'running': 0,
    'succeeded': 0,
    'failed': 0,
    'skipped': 2,
    'cancelled': 0,
  },
};

const _decisionMakerJson = <String, Object?>{
  'id': 'dm1',
  'workspace_id': 'w1',
  'lead_id': 'l1',
  'contact_id': null,
  'full_name': 'Ada Owner',
  'role': 'Founder',
  'source_url': 'https://dental.example/about',
  'source': 'public_website',
  'evidence': 'Ada Owner, Founder',
  'confidence': 90,
  'collected_at': '2026-12-28T00:00:00Z',
  'created_at': '2026-12-28T00:00:00Z',
  'updated_at': '2026-12-28T00:00:00Z',
  'business_name': 'Dental One',
};

void main() {
  group('payload contract (7 operations)', () {
    test('coverage + decision makers + edges lists', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'leads_total': 10,
            'leads_with_website': 8,
            'leads_without_website': 2,
            'leads_audited_successfully': 5,
            'leads_with_failed_attempt': 1,
            'leads_with_skipped_attempt': 2,
            'leads_never_attempted': 3,
            'jobs': {
              'queued': 1,
              'running': 1,
              'succeeded': 5,
              'failed': 1,
              'skipped': 2,
              'cancelled': 0,
            },
            'decision_makers_total': 4,
            'leads_with_decision_maker': 3,
            'competitor_edges': 6,
            'latest_run': _runJson,
            'basis': 'counts from stored records',
          },
        };
      final repo = _repo(adapter);
      final coverage = await repo.coverage();
      expect(adapter.calls.last.$1, 'GET');
      expect(adapter.calls.last.$2, endsWith('/api/v1/enrichment/coverage'));
      expect(coverage.valueOrNull!.leadsTotal, 10);
      expect(coverage.valueOrNull!.jobs.total, 10);
      expect(coverage.valueOrNull!.latestRun!.jobsEnqueued, 7);
      expect(coverage.valueOrNull!.basis, 'counts from stored records');

      adapter.responseBody = {
        'items': [_decisionMakerJson],
        'total': 1,
      };
      final makers = await repo.decisionMakers(leadId: 'l1', limit: 25);
      expect(adapter.calls.last.$2, contains('/enrichment/decision-makers'));
      expect(adapter.calls.last.$2, contains('lead_id=l1'));
      expect(adapter.calls.last.$2, contains('limit=25'));
      expect(adapter.calls.last.$2, contains('offset=0'));
      expect(makers.valueOrNull!.items.single.businessName, 'Dental One');
      expect(makers.valueOrNull!.total, 1);

      adapter.responseBody = {
        'items': [
          {
            'id': 'e1',
            'type': 'competitor',
            'source': {'type': 'lead', 'id': 'l1', 'label': 'Dental One'},
            'target': {'type': 'lead', 'id': 'l2', 'label': 'Dental Two'},
            'label': 'competitor',
            'evidence': 'same city and industry',
            'confidence': 80,
            'source_record': 'manual',
          },
        ],
        'total': 1,
      };
      final edges = await repo.edges(type: 'competitor');
      expect(adapter.calls.last.$2, contains('/enrichment/edges'));
      expect(adapter.calls.last.$2, contains('type=competitor'));
      expect(edges.valueOrNull!.items.single.source.label, 'Dental One');
      expect(edges.valueOrNull!.items.single.target.label, 'Dental Two');
    });

    test('generate + lead audit + create/get run', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'candidates': 12,
            'inserted': 4,
            'competitor_edges_total': 10,
            'basis': 'same city and same industry_group',
          },
        };
      final repo = _repo(adapter);
      final generated = await repo.generateEdges(maxEdges: 250);
      expect(adapter.calls.last.$1, 'POST');
      expect(
        adapter.calls.last.$2,
        endsWith('/api/v1/enrichment/edges/generate'),
      );
      expect(adapter.calls.last.$3, {'max_edges': 250});
      expect(generated.valueOrNull!.inserted, 4);

      // Omitted max_edges stays omitted (server default).
      await repo.generateEdges();
      expect(adapter.calls.last.$3, <String, Object?>{});

      adapter.responseBody = {
        'data': {
          'lead_id': 'l1',
          'latest_successful_audit': {
            'id': 'a1',
            'workspace_id': 'w1',
            'lead_id': 'l1',
            'job_id': 'j1',
            'run_id': 'r1',
            'requested_url': 'https://dental.example',
            'final_url': 'https://dental.example/',
            'http_status': 200,
            'outcome': 'succeeded',
            'failure_reason': null,
            'failure_detail': null,
            'robots_status': 'allowed',
            'signals': {'has_email': true},
            'response_bytes': 1234,
            'duration_ms': 56,
            'fetched_at': '2026-12-28T00:00:00Z',
            'created_at': '2026-12-28T00:00:00Z',
          },
          'latest_attempt': null,
          'attempts': {'succeeded': 1, 'failed': 0, 'skipped': 0},
          'decision_makers': [_decisionMakerJson],
        },
      };
      final audit = await repo.leadAudit('l1');
      expect(adapter.calls.last.$2, endsWith('/enrichment/leads/l1/audit'));
      expect(audit.valueOrNull!.latestSuccessfulAudit!.httpStatus, 200);
      expect(audit.valueOrNull!.latestAttempt, isNull);
      expect(audit.valueOrNull!.decisionMakers.single.fullName, 'Ada Owner');

      adapter
        ..statusCode = 202
        ..responseBody = {'data': _runJson};
      final run = await repo.createRun(limit: 500);
      expect(adapter.calls.last.$1, 'POST');
      expect(adapter.calls.last.$2, endsWith('/api/v1/enrichment/runs'));
      // Whole-workspace run: lead_ids omitted, never sent empty.
      expect(adapter.calls.last.$3, {'limit': 500});
      expect(run.valueOrNull!.status, 'queued');
      expect(run.valueOrNull!.jobs!.queued, 7);

      await repo.createRun(leadIds: ['l1', 'l2']);
      expect(adapter.calls.last.$3, {
        'lead_ids': ['l1', 'l2'],
      });

      adapter
        ..statusCode = 200
        ..responseBody = {'data': _runJson};
      final fetched = await repo.run('r1');
      expect(adapter.calls.last.$1, 'GET');
      expect(adapter.calls.last.$2, endsWith('/enrichment/runs/r1'));
      expect(fetched.valueOrNull!.competitorEdgesInserted, 3);
    });
  });

  group('permission gating', () {
    testWidgets('no enrichment.view: honest no-access, zero fetches', (
      tester,
    ) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(_harness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(fake.calls, isEmpty);
    });

    testWidgets('view only: coverage renders, no write actions, lazy tabs', (
      tester,
    ) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.enrichmentView, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Start run'), findsNothing);
      expect(find.text('How this is counted'), findsOneWidget);
      // Only the coverage tab fetched; other tabs are lazy.
      expect(fake.calls, ['coverage']);
      await tester.tap(find.text('Edges'));
      await tester.pumpAndSettle();
      expect(find.text('Generate competitor edges'), findsNothing);
      expect(fake.calls, ['coverage', 'edges']);
    });

    testWidgets('run: confirm explains scope/async, refresh by id', (
      tester,
    ) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.enrichmentView, scope: 'all'),
          GrantedPermission(key: Perm.enrichmentRun, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start run'));
      await tester.pumpAndSettle();
      expect(find.textContaining('whole workspace'), findsOneWidget);
      expect(find.textContaining('asynchronously'), findsWidgets);
      expect(
        find.textContaining('Competitor edges are also generated'),
        findsOneWidget,
      );
      await tester.tap(find.text('Start run').last);
      await tester.pumpAndSettle();
      expect(fake.createdLimit, 500);
      // Server-reported queued state, never a completed claim.
      expect(find.textContaining('audit job(s) queued'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.ensureVisible(find.text('Refresh run'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refresh run'));
      await tester.pumpAndSettle();
      expect(fake.calls, contains('run:r1'));
      expect(find.textContaining('Run is running'), findsOneWidget);
    });

    testWidgets('generate: result shown verbatim from response', (
      tester,
    ) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.enrichmentView, scope: 'all'),
          GrantedPermission(key: Perm.enrichmentRun, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edges'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate competitor edges'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '250');
      await tester.tap(find.text('Generate'));
      await tester.pumpAndSettle();
      expect(fake.generatedMaxEdges, 250);
      expect(find.text('Last generation'), findsOneWidget);
      expect(find.text('same city and same industry_group'), findsOneWidget);
    });

    testWidgets('decision maker tap opens that lead audit', (tester) async {
      final fake = _FakeRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.enrichmentView, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      // Tab label first; the coverage KPI shares the text.
      await tester.tap(find.text('Decision makers').first);
      await tester.pumpAndSettle();
      expect(find.text('Ada Owner'), findsOneWidget);
      await tester.tap(find.text('View lead audit'));
      await tester.pumpAndSettle();
      expect(fake.calls, contains('leadAudit:l1'));
      expect(find.text('Latest successful audit'), findsOneWidget);
      // Latest success and latest attempt are the same audit here.
      expect(find.text('https://dental.example'), findsWidgets);
    });
  });
}

Widget _harness(
  EnrichmentRepository repository,
  List<GrantedPermission> permissions,
) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      enrichmentRepositoryProvider.overrideWithValue(repository),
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
      home: const Scaffold(body: EnrichmentPage()),
    ),
  );
}

final class _FakeRepository implements EnrichmentRepository {
  final List<String> calls = [];
  int? createdLimit;
  int? generatedMaxEdges;

  static const _jobs = EnrichmentJobCounts(
    queued: 7,
    running: 0,
    succeeded: 0,
    failed: 0,
    skipped: 2,
    cancelled: 0,
  );

  static const _run = EnrichmentRun(
    id: 'r1',
    kind: 'website_audit',
    status: 'queued',
    leadsConsidered: 10,
    jobsEnqueued: 7,
    skippedNoWebsite: 2,
    skippedAlreadyInFlight: 1,
    competitorEdgesInserted: 3,
    jobs: _jobs,
  );

  @override
  Future<Result<EnrichmentCoverage>> coverage() async {
    calls.add('coverage');
    return const Ok(
      EnrichmentCoverage(
        leadsTotal: 10,
        leadsWithWebsite: 8,
        leadsWithoutWebsite: 2,
        leadsAuditedSuccessfully: 5,
        leadsWithFailedAttempt: 1,
        leadsWithSkippedAttempt: 2,
        leadsNeverAttempted: 3,
        jobs: _jobs,
        decisionMakersTotal: 1,
        leadsWithDecisionMaker: 1,
        competitorEdges: 6,
        basis: 'counts from stored records',
      ),
    );
  }

  @override
  Future<Result<Page<DecisionMaker>>> decisionMakers({
    String? leadId,
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('decisionMakers');
    return const Ok(
      Page(
        items: [
          DecisionMaker(
            id: 'dm1',
            leadId: 'l1',
            fullName: 'Ada Owner',
            role: 'Founder',
            sourceUrl: 'https://dental.example/about',
            source: 'public_website',
            evidence: 'Ada Owner, Founder',
            confidence: 90,
            businessName: 'Dental One',
          ),
        ],
        total: 1,
        limit: 50,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<Page<RelationshipEdge>>> edges({
    String? type,
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('edges');
    return const Ok(Page(items: [], total: 0, limit: 50, offset: 0));
  }

  @override
  Future<Result<GenerateEdgesResult>> generateEdges({int? maxEdges}) async {
    calls.add('generateEdges');
    generatedMaxEdges = maxEdges;
    return const Ok(
      GenerateEdgesResult(
        candidates: 12,
        inserted: 4,
        competitorEdgesTotal: 10,
        basis: 'same city and same industry_group',
      ),
    );
  }

  @override
  Future<Result<LeadAudit>> leadAudit(String leadId) async {
    calls.add('leadAudit:$leadId');
    return Ok(
      LeadAudit(
        leadId: leadId,
        attemptsSucceeded: 1,
        attemptsFailed: 0,
        attemptsSkipped: 0,
        decisionMakers: const [],
        latestSuccessfulAudit: const WebsiteAudit(
          id: 'a1',
          leadId: 'l1',
          requestedUrl: 'https://dental.example',
          outcome: 'succeeded',
          robotsStatus: 'allowed',
          signals: {},
          httpStatus: 200,
        ),
        latestAttempt: const WebsiteAudit(
          id: 'a1',
          leadId: 'l1',
          requestedUrl: 'https://dental.example',
          outcome: 'succeeded',
          robotsStatus: 'allowed',
          signals: {},
          httpStatus: 200,
        ),
      ),
    );
  }

  @override
  Future<Result<EnrichmentRun>> createRun({
    List<String>? leadIds,
    int? limit,
  }) async {
    calls.add('createRun');
    createdLimit = limit;
    return const Ok(_run);
  }

  @override
  Future<Result<EnrichmentRun>> run(String id) async {
    calls.add('run:$id');
    return const Ok(
      EnrichmentRun(
        id: 'r1',
        kind: 'website_audit',
        status: 'running',
        leadsConsidered: 10,
        jobsEnqueued: 7,
        skippedNoWebsite: 2,
        skippedAlreadyInFlight: 1,
        competitorEdgesInserted: 3,
        jobs: EnrichmentJobCounts(
          queued: 6,
          running: 1,
          succeeded: 0,
          failed: 0,
          skipped: 2,
          cancelled: 0,
        ),
      ),
    );
  }
}
