// Wave 44: lead intelligence & sharing (8 ops). Payload-contract
// tests capture exact method/path/body; widget tests prove
// permission gating with zero fetch, share create/regenerate/
// revoke flows, coverage requeue gating, and honest empty/error
// states. Creating a link sends nothing.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/models/lead_models.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_intelligence_sections.dart';
import 'package:material_ui/material_ui.dart' hide Page;

const _leadId = '11111111-1111-4111-8111-111111111111';

const _nbaJson = <String, Object?>{
  'lead_id': _leadId,
  'stage': 'ready_to_contact',
  'code': 'call_owner',
  'title': 'Call the owner',
  'detail': 'No contact in 7 days',
  'priority': 'high',
  'due_at': '2026-12-30T09:00:00Z',
};

const _linkJson = <String, Object?>{
  'id': 'link-1',
  'lead_id': _leadId,
  'status': 'active',
  'url_path': null,
  'generated_at': '2026-12-29T08:00:00Z',
  'expires_at': null,
  'version': 2,
  'ai_status': 'generated',
  'generating': false,
  'view_count': 3,
  'last_viewed_at': '2026-12-29T08:30:00Z',
};

const _coverageJson = <String, Object?>{
  'lead_id': _leadId,
  'status': 'complete',
  'analysis_version': 'v3',
  'priority': 5,
  'attempts': 1,
  'max_attempts': 3,
  'completeness': {'complete': true, 'sections_ok': 6, 'sections_total': 6},
  'ai_status': 'generated',
  'ai_model': 'fixture-model',
  'has_report': true,
  'last_error': null,
  'next_retry_at': null,
  'completed_at': '2026-12-29T08:00:00Z',
  'updated_at': '2026-12-29T08:00:00Z',
  'trace': <Object?>[],
};

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.path, options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

LeadsRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return LeadsRepositoryImpl(
    LeadsRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

final class _FakeRepo extends Fake implements LeadsRepository {
  int calls = 0;
  final List<String> writes = [];
  bool failNextBest = false;
  ShareableAnalysisLink? link;
  LeadAnalysisCoverage? coverage = LeadModels.analysisCoverage({
    'item': _coverageJson,
  });

  @override
  Future<Result<NextBestAction>> nextBestAction(String id) async {
    calls++;
    if (failNextBest) return const Err(ServerFailure('Action unavailable'));
    return Ok(LeadModels.nextBestAction(_nbaJson));
  }

  @override
  Future<Result<LeadContextExport>> contextExport(String id) async {
    calls++;
    return Ok(
      LeadModels.contextExport({
        'export_version': '1',
        'exported_at': '2026-12-29T08:00:00Z',
        'workspace_id': 'workspace-1',
        'service_slugs': ['website-design-development'],
        'brief': {
          'awaiting_approval_drafts': 1,
          'competitors': <Object?>[],
          'analysis_points': <Object?>[],
          'open_tasks': <Object?>[],
          'recent_activities': <Object?>[],
          'next_best_action': _nbaJson,
        },
      }),
    );
  }

  @override
  Future<Result<ShareableAnalysisLink?>> shareableAnalysis(String id) async {
    calls++;
    return Ok(link);
  }

  @override
  Future<Result<ShareableAnalysisLink?>> createShareableAnalysis(
    String id, {
    int? expiresInDays,
  }) async {
    writes.add('create:$expiresInDays');
    link = LeadModels.shareableAnalysis({
      'item': {..._linkJson, 'url_path': '/analysis/fixture-token'},
    });
    return Ok(link);
  }

  @override
  Future<Result<ShareableAnalysisLink?>> regenerateShareableAnalysis(
    String id,
  ) async {
    writes.add('regenerate');
    return Ok(link);
  }

  @override
  Future<Result<ShareableAnalysisLink?>> revokeShareableAnalysis(
    String id,
  ) async {
    writes.add('revoke');
    link = LeadModels.shareableAnalysis({
      'item': {..._linkJson, 'status': 'revoked'},
    });
    return Ok(link);
  }

  @override
  Future<Result<LeadAnalysisCoverage?>> analysisCoverage(String id) async {
    calls++;
    return Ok(coverage);
  }

  @override
  Future<Result<LeadAnalysisCoverage?>> requeueAnalysisCoverage(
    String id,
  ) async {
    writes.add('requeue');
    return Ok(coverage);
  }
}

Capabilities _caps(List<String> keys, {String role = 'staff'}) => Capabilities(
  roleKey: role,
  roleName: role,
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _host(_FakeRepo repo, Capabilities caps) => ProviderScope(
  retry: noProviderRetry,
  overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    home: Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          LeadIntelligenceSections(leadId: _leadId, capabilities: caps),
        ],
      ),
    ),
  ),
);

void main() {
  group('payload contract', () {
    test('all 8 ops hit exact method/path/body', () async {
      final adapter = _CaptureAdapter();
      final repo = _repo(adapter);

      adapter.responseBody = _nbaJson;
      final nba = await repo.nextBestAction(_leadId);
      expect(nba.valueOrNull?.code, 'call_owner');

      adapter.responseBody = {
        'export_version': '1',
        'exported_at': '2026-12-29T08:00:00Z',
        'workspace_id': 'w1',
        'service_slugs': <String>[],
        'brief': <String, Object?>{},
      };
      await repo.contextExport(_leadId);

      adapter.responseBody = {'item': null};
      expect((await repo.shareableAnalysis(_leadId)).valueOrNull, isNull);
      expect((await repo.analysisCoverage(_leadId)).valueOrNull, isNull);

      adapter.responseBody = {
        'item': {..._linkJson, 'url_path': '/analysis/tok'},
      };
      final created = await repo.createShareableAnalysis(
        _leadId,
        expiresInDays: 30,
      );
      expect(created.valueOrNull?.urlPath, '/analysis/tok');
      await repo.createShareableAnalysis(_leadId);
      await repo.regenerateShareableAnalysis(_leadId);
      await repo.revokeShareableAnalysis(_leadId);

      adapter.responseBody = {'item': _coverageJson};
      final coverage = await repo.requeueAnalysisCoverage(_leadId);
      expect(coverage.valueOrNull?.sectionsOk, 6);

      expect(adapter.calls.map((c) => '${c.$1} ${c.$2} ${jsonEncode(c.$3)}'), [
        'GET /api/v1/leads/$_leadId/next-best-action null',
        'GET /api/v1/leads/$_leadId/context-export null',
        'GET /api/v1/leads/$_leadId/shareable-analysis null',
        'GET /api/v1/leads/$_leadId/analysis-coverage null',
        'POST /api/v1/leads/$_leadId/shareable-analysis '
            '{"expires_in_days":30}',
        'POST /api/v1/leads/$_leadId/shareable-analysis {}',
        'POST /api/v1/leads/$_leadId/shareable-analysis/regenerate null',
        'POST /api/v1/leads/$_leadId/shareable-analysis/revoke null',
        'POST /api/v1/leads/$_leadId/analysis-coverage/requeue null',
      ]);
    });
  });

  group('widget gating and flows', () {
    testWidgets('customer sees nothing and fetches zero', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_host(repo, _caps([], role: 'customer')));
      await tester.pumpAndSettle();
      expect(repo.calls, 0);
      expect(find.text('Next best action'), findsNothing);
      expect(find.text('Shareable analysis'), findsNothing);
      expect(find.text('Analysis coverage'), findsNothing);
    });

    testWidgets('intelligence.view: action shown, export loads on tap only', (
      tester,
    ) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_host(repo, _caps([Perm.intelligenceView])));
      await tester.pumpAndSettle();
      expect(find.text('Call the owner'), findsOneWidget);
      expect(find.text('Shareable analysis'), findsNothing);
      // Only next-best-action fetched; export waits for the tap.
      expect(repo.calls, 1);
      await tester.tap(find.text('Load context export'));
      await tester.pumpAndSettle();
      expect(repo.calls, 2);
      expect(find.text('Copy JSON'), findsOneWidget);
      expect(find.text('Service slugs'), findsOneWidget);
    });

    testWidgets('next best action error is honest with retry', (tester) async {
      final repo = _FakeRepo()..failNextBest = true;
      await tester.pumpWidget(_host(repo, _caps([Perm.intelligenceView])));
      await tester.pumpAndSettle();
      expect(find.text('Action unavailable'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('share create shows link once, regenerate + revoke confirm', (
      tester,
    ) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_host(repo, _caps([Perm.leadsShareAnalysis])));
      await tester.pumpAndSettle();
      expect(
        find.text('No share link has been generated for this lead yet.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Create share link'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nothing is sent'), findsOneWidget);
      await tester.tap(find.text('Expires in 30 days'));
      await tester.pumpAndSettle();
      expect(repo.writes, ['create:30']);
      expect(find.text('/analysis/fixture-token'), findsOneWidget);
      expect(find.text('Copy link'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.ensureVisible(find.text('Regenerate report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Regenerate report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Regenerate').last);
      await tester.pumpAndSettle();
      expect(repo.writes, ['create:30', 'regenerate']);

      await tester.pump(const Duration(seconds: 5));
      await tester.ensureVisible(find.text('Revoke link'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revoke link'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revoke').last);
      await tester.pumpAndSettle();
      expect(repo.writes, ['create:30', 'regenerate', 'revoke']);
      expect(find.text('Create new link'), findsOneWidget);
    });

    testWidgets('coverage view-only has no requeue; manage can requeue', (
      tester,
    ) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_host(repo, _caps([Perm.aiAnalysisView])));
      await tester.pumpAndSettle();
      expect(find.text('Complete'), findsOneWidget);
      expect(find.text('Requeue analysis'), findsNothing);

      await tester.pumpWidget(
        _host(repo, _caps([Perm.aiAnalysisView, Perm.analysisCoverageManage])),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Requeue analysis'));
      await tester.tap(find.text('Requeue analysis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Requeue').last);
      await tester.pumpAndSettle();
      expect(repo.writes, ['requeue']);
    });

    testWidgets('manage-without-view fetches nothing but can requeue', (
      tester,
    ) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(
        _host(repo, _caps([Perm.analysisCoverageManage])),
      );
      await tester.pumpAndSettle();
      expect(repo.calls, 0);
      expect(find.textContaining('cannot view its coverage'), findsOneWidget);
      expect(find.text('Requeue analysis'), findsOneWidget);
    });

    testWidgets('coverage null item is honest empty state', (tester) async {
      final repo = _FakeRepo()..coverage = null;
      await tester.pumpWidget(_host(repo, _caps([Perm.aiAnalysisView])));
      await tester.pumpAndSettle();
      expect(find.textContaining('Not enqueued yet'), findsOneWidget);
    });
  });
}
