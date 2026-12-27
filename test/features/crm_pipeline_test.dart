// Wave 16: sales pipeline (opportunities + pipeline stages).
// Payload-contract tests capture the exact method/path/body the real
// repository emits (verified OpenAPI schemas + backend rbac_guard
// keys); widget tests prove segments/actions render and fetch only
// with their permission, and customers fetch nothing.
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
import 'package:leadtend_app/features/crm_pipeline/data/datasources/pipeline_remote_datasource.dart';
import 'package:leadtend_app/features/crm_pipeline/data/repositories/pipeline_repository_impl.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/repositories/pipeline_repository.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/usecases/pipeline_usecases.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/opportunity_detail_page.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/pipeline_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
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

const _opportunityJson = <String, Object?>{
  'id': 'o1',
  'workspace_id': 'w1',
  'stage_id': 's1',
  'account_id': 'a1',
  'account_name': 'Acme',
  'lead_id': null,
  'lead_business_name': null,
  'owner_user_id': 'u1',
  'name': 'Acme rollout',
  'amount_usd': 12000,
  'expected_close_date': '2027-01-15',
  'status': 'open',
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

const _stageJson = <String, Object?>{
  'id': 's1',
  'workspace_id': 'w1',
  'name': 'Qualified',
  'position': 1,
  'is_won': false,
  'is_lost': false,
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

final class _FakePipelineRepository implements PipelineRepository {
  int opportunityListCalls = 0;
  int stageListCalls = 0;
  int historyCalls = 0;

  @override
  Future<Result<Page<Opportunity>>> opportunities({
    String? search,
    String? stageId,
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    opportunityListCalls++;
    return const Ok(
      Page(
        items: [
          Opportunity(
            id: 'o1',
            stageId: 's1',
            name: 'Acme rollout',
            status: 'open',
            accountName: 'Acme',
            amountUsd: 12000,
          ),
        ],
        total: 1,
        limit: 50,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<Opportunity>> opportunity(String id) async => const Ok(
    Opportunity(
      id: 'o1',
      stageId: 's1',
      name: 'Acme rollout',
      status: 'open',
      accountName: 'Acme',
      amountUsd: 12000,
    ),
  );

  @override
  Future<Result<List<OpportunityHistoryEntry>>> opportunityHistory(
    String id,
  ) async {
    historyCalls++;
    return const Ok([
      OpportunityHistoryEntry(id: 'h1', toStageId: 's1', reason: 'Qualified'),
    ]);
  }

  @override
  Future<Result<List<PipelineStage>>> stages() async {
    stageListCalls++;
    return const Ok([PipelineStage(id: 's1', name: 'Qualified', position: 1)]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'Staff',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  _FakePipelineRepository repo,
  List<String> keys,
  Widget home,
) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        pipelineRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts', () {
    late _CaptureAdapter adapter;
    late PipelineRepositoryImpl repo;

    setUp(() {
      adapter = _CaptureAdapter();
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://example.invalid',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;
      repo = PipelineRepositoryImpl(
        PipelineRemoteDataSource(
          ApiClient(cookieStore: SecureCookieStore(), dio: dio),
        ),
      );
    });

    test('opportunities list sends search/status, parses page', () async {
      adapter.responseBody = {
        'items': [_opportunityJson],
        'total': 1,
        'limit': 50,
        'offset': 0,
      };
      final result = await repo.opportunities(search: 'acme', status: 'open');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://example.invalid/api/v1/opportunities'
        '?limit=50&offset=0&search=acme&status=open',
      );
      final page = result.valueOrNull!;
      expect(page.items.single.name, 'Acme rollout');
      expect(page.items.single.amountUsd, 12000);
      expect(page.items.single.accountName, 'Acme');
    });

    test('create posts exact CreateOpportunityRequest fields', () async {
      adapter.responseBody = _opportunityJson;
      await repo.createOpportunity(
        OpportunityDraft(
          name: ' Acme rollout ',
          stageId: 's1',
          accountId: 'a1',
          amountUsd: 12000,
          expectedCloseDate: DateTime(2027, 1, 15),
        ),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://example.invalid/api/v1/opportunities',
      );
      expect(adapter.calls.single.$3, {
        'name': 'Acme rollout',
        'stage_id': 's1',
        'account_id': 'a1',
        'amount_usd': 12000,
        'expected_close_date': '2027-01-15',
      });
    });

    test(
      'patch never sends stage_id; move + history + delete routes',
      () async {
        adapter.responseBody = _opportunityJson;
        await repo.updateOpportunity(
          'o1',
          const OpportunityDraft(name: 'Acme rollout', stageId: 's9'),
        );
        await repo.moveOpportunity('o1', stageId: 's2', reason: ' Demo done ');
        adapter.responseBody = {
          'items': [
            {
              'id': 'h1',
              'workspace_id': 'w1',
              'opportunity_id': 'o1',
              'from_stage_id': 's1',
              'to_stage_id': 's2',
              'actor_user_id': 'u1',
              'reason': 'Demo done',
              'created_at': '2026-12-27T00:00:00Z',
            },
          ],
        };
        final history = await repo.opportunityHistory('o1');
        await repo.deleteOpportunity('o1');
        expect(adapter.calls[0].$1, 'PATCH');
        expect(adapter.calls[0].$3, {'name': 'Acme rollout'});
        expect(adapter.calls[1].$1, 'POST');
        expect(
          adapter.calls[1].$2,
          'https://example.invalid/api/v1/opportunities/o1/move',
        );
        expect(adapter.calls[1].$3, {'stage_id': 's2', 'reason': 'Demo done'});
        expect(
          adapter.calls[2].$2,
          'https://example.invalid/api/v1/opportunities/o1/history',
        );
        expect(history.valueOrNull!.single.toStageId, 's2');
        expect(adapter.calls[3].$1, 'DELETE');
      },
    );

    test(
      'stage list/get/create/patch/delete exact routes and bodies',
      () async {
        adapter.responseBody = {
          'items': [_stageJson],
        };
        final stages = await repo.stages();
        adapter.responseBody = _stageJson;
        await repo.stage('s1');
        await repo.createStage(const StageDraft(name: 'Proposal'));
        await repo.updateStage(
          's1',
          const StageDraft(name: 'Qualified', position: 2, isWon: true),
        );
        await repo.deleteStage('s1');
        expect(stages.valueOrNull!.single.position, 1);
        expect(
          adapter.calls[0].$2,
          'https://example.invalid/api/v1/pipeline-stages',
        );
        expect(
          adapter.calls[1].$2,
          'https://example.invalid/api/v1/pipeline-stages/s1',
        );
        expect(adapter.calls[2].$1, 'POST');
        expect(adapter.calls[2].$3, {
          'name': 'Proposal',
          'is_won': false,
          'is_lost': false,
        });
        expect(adapter.calls[3].$1, 'PATCH');
        expect(adapter.calls[3].$3, {
          'name': 'Qualified',
          'position': 2,
          'is_won': true,
          'is_lost': false,
        });
        expect(adapter.calls[4].$1, 'DELETE');
      },
    );

    test('draft validation mirrors backend rules', () {
      expect(
        validateOpportunityDraft(
          const OpportunityDraft(name: 'X'),
          isCreate: true,
        ),
        contains('stage'),
      );
      expect(
        validateOpportunityDraft(
          const OpportunityDraft(name: 'X', stageId: 's1'),
          isCreate: true,
        ),
        contains('account or a lead'),
      );
      expect(
        validateStageDraft(
          const StageDraft(name: 'X', isWon: true, isLost: true),
        ),
        contains('both'),
      );
    });
  });

  group('permission gating', () {
    testWidgets('customer sees no access and fetches nothing', (tester) async {
      final repo = _FakePipelineRepository();
      await _pump(tester, repo, const [
        Perm.customerProfileView,
      ], const PipelinePage());
      expect(find.text('No access'), findsOneWidget);
      expect(repo.opportunityListCalls, 0);
      expect(repo.stageListCalls, 0);
    });

    testWidgets(
      'opportunities.view only: list fetched, stages not, no create',
      (tester) async {
        final repo = _FakePipelineRepository();
        await _pump(tester, repo, const [
          Perm.opportunitiesView,
        ], const PipelinePage());
        expect(find.text('Acme rollout'), findsOneWidget);
        expect(repo.opportunityListCalls, 1);
        expect(repo.stageListCalls, 0);
        expect(find.text('New opportunity'), findsNothing);
        expect(find.text('Stages'), findsNothing);
      },
    );

    testWidgets('create + stages segments appear with permissions, '
        'stages fetched for names', (tester) async {
      final repo = _FakePipelineRepository();
      await _pump(tester, repo, const [
        Perm.opportunitiesView,
        Perm.opportunitiesCreate,
        Perm.pipelineStagesView,
      ], const PipelinePage());
      expect(find.text('New opportunity'), findsOneWidget);
      expect(find.text('Stages'), findsOneWidget);
      expect(repo.stageListCalls, 1);
      expect(find.textContaining('Qualified'), findsWidgets);
    });

    testWidgets('detail without stages view fetches no stages, '
        'history still shown', (tester) async {
      final repo = _FakePipelineRepository();
      await _pump(tester, repo, const [
        Perm.opportunitiesView,
      ], const OpportunityDetailPage(opportunityId: 'o1'));
      expect(find.text('Stage history'), findsOneWidget);
      expect(repo.historyCalls, 1);
      expect(repo.stageListCalls, 0);
      expect(find.textContaining('not visible'), findsWidgets);
    });
  });
}
