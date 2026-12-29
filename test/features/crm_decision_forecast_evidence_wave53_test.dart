// Wave 53: contact decision maker, opportunity forecast and
// per-user legal evidence (3 operations). Payload-contract tests
// capture the exact method/path/body the real repositories emit
// (verified against backend handlers, contracts and rbac_guard
// keys, including the Wave6ObjectResponse `data` envelope);
// widget tests prove permission gating (no card / own-scope /
// zero-fetch) and verbatim server errors.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_directory/data/datasources/directory_remote_datasource.dart';
import 'package:leadtend_app/features/crm_directory/data/repositories/directory_repository_impl.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_detail_pages.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/team_admin_tab.dart';
import 'package:leadtend_app/features/crm_pipeline/data/datasources/pipeline_remote_datasource.dart';
import 'package:leadtend_app/features/crm_pipeline/data/repositories/pipeline_repository_impl.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/repositories/pipeline_repository.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/opportunity_detail_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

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

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

void main() {
  group('payload contracts', () {
    test('decision maker PATCH exact body, data envelope unwrapped', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'id': 'contact-1',
            'full_name': 'Ada Lovelace',
            'is_decision_maker': true,
            'decision_role': 'Owner',
          },
        };
      final repo = DirectoryRepositoryImpl(
        DirectoryRemoteDataSource(_api(adapter)),
      );
      final result = await repo.setContactDecisionMaker(
        'contact-1',
        isDecisionMaker: true,
        decisionRole: '  Owner  ',
      );
      expect(adapter.calls.single.$1, 'PATCH');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/contacts/contact-1/decision-maker',
      );
      expect(adapter.calls.single.$3, {
        'is_decision_maker': true,
        'decision_role': 'Owner',
      });
      expect(result.valueOrNull?.id, 'contact-1');
      expect(result.valueOrNull?.isDecisionMaker, isTrue);
      expect(result.valueOrNull?.decisionRole, 'Owner');

      // Blank role is sent as null: the server writes it verbatim,
      // so null clears the stored role.
      await repo.setContactDecisionMaker('contact-1', isDecisionMaker: false);
      expect(adapter.calls.last.$3, {
        'is_decision_maker': false,
        'decision_role': null,
      });
    });

    test('forecast PATCH exact body, blanks omitted, envelope', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'id': 'opp-1',
            'stage_id': 'stage-1',
            'name': 'Website rebuild',
            'status': 'open',
            'probability_percent': 70,
            'service_code': 'website-build',
          },
        };
      final repo = PipelineRepositoryImpl(
        PipelineRemoteDataSource(_api(adapter)),
      );
      final result = await repo.setOpportunityForecast(
        'opp-1',
        probabilityPercent: 70,
        serviceCode: ' website-build ',
      );
      expect(adapter.calls.single.$1, 'PATCH');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/opportunities/opp-1/forecast',
      );
      expect(adapter.calls.single.$3, {
        'probability_percent': 70,
        'service_code': 'website-build',
      });
      expect(result.valueOrNull?.probabilityPercent, 70);
      expect(result.valueOrNull?.serviceCode, 'website-build');

      // Omitted inputs stay unchanged server-side (COALESCE).
      await repo.setOpportunityForecast('opp-1');
      expect(adapter.calls.last.$3, <String, Object?>{});
    });

    test('forecast unknown service code refusal verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 422
        ..responseBody = {
          'error': {
            'code': 'validation',
            'message': 'Unknown service_code: nope',
          },
        };
      final repo = PipelineRepositoryImpl(
        PipelineRemoteDataSource(_api(adapter)),
      );
      final result = await repo.setOpportunityForecast(
        'opp-1',
        serviceCode: 'nope',
      );
      expect(result.failureOrNull?.message, contains('Unknown service_code'));
    });

    test('evidence GET exact path, groups parsed verbatim', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'user_id': 'user-1',
          'acceptances': [
            {
              'document_key': 'terms',
              'document_version': '2026-12-26.3',
              'source': 'signup',
              'accepted_at': '2026-12-29T00:00:00Z',
            },
          ],
          'events': [
            {'event_type': 'login', 'created_at': '2026-12-29T01:00:00Z'},
          ],
          'marketing_events': <Object?>[],
        };
      final repo = OperationsRepositoryImpl(
        OperationsRemoteDataSource(_api(adapter)),
      );
      final result = await repo.userEvidence('user-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/admin/users/user-1/evidence',
      );
      final evidence = result.valueOrNull!;
      expect(evidence.userId, 'user-1');
      expect(evidence.acceptances.single.fields.str('document_key'), 'terms');
      expect(evidence.events, hasLength(1));
      expect(evidence.marketingEvents, isEmpty);
    });

    test('evidence platform-admin refusal verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 403
        ..responseBody = {
          'error': {
            'code': 'forbidden',
            'message': 'Platform admin access required',
          },
        };
      final repo = OperationsRepositoryImpl(
        OperationsRemoteDataSource(_api(adapter)),
      );
      final result = await repo.userEvidence('user-1');
      expect(
        result.failureOrNull?.message,
        contains('Platform admin access required'),
      );
    });
  });

  group('widget gating', () {
    testWidgets('contact without contacts.update: no card, zero calls', (
      tester,
    ) async {
      final fake = _FakeDirectoryRepository();
      await tester.pumpWidget(_contactHarness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('Decision maker'), findsNothing);
      expect(fake.decisionCalls, isEmpty);
    });

    testWidgets('decision maker honest not-reported, then saved value', (
      tester,
    ) async {
      final fake = _FakeDirectoryRepository();
      await tester.pumpWidget(
        _contactHarness(fake, const [(Perm.contactsUpdate, 'all')]),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('decision-maker-edit')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Not reported by the server'), findsOneWidget);
      await tester.tap(find.byKey(const Key('decision-maker-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('decision-maker-switch')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('decision-role-field')),
        'Owner',
      );
      await tester.tap(find.byKey(const Key('decision-maker-save')));
      await tester.pumpAndSettle();
      expect(fake.decisionCalls, [('contact-1', true, 'Owner')]);
      expect(find.text('Decision maker · Owner'), findsOneWidget);
    });

    testWidgets('opportunity without opportunities.update: no forecast', (
      tester,
    ) async {
      final fake = _FakePipelineRepository();
      await tester.pumpWidget(_opportunityHarness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('Forecast'), findsNothing);
      expect(fake.forecastCalls, isEmpty);
    });

    testWidgets('forecast validates 0-100, then saves reported values', (
      tester,
    ) async {
      final fake = _FakePipelineRepository();
      await tester.pumpWidget(
        _opportunityHarness(fake, const [(Perm.opportunitiesUpdate, 'all')]),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('forecast-edit')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Not reported by the server'), findsOneWidget);
      await tester.tap(find.byKey(const Key('forecast-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('forecast-probability-field')),
        '101',
      );
      await tester.tap(find.byKey(const Key('forecast-save')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('whole number between 0 and 100'),
        findsOneWidget,
      );
      expect(fake.forecastCalls, isEmpty);
      await tester.enterText(
        find.byKey(const Key('forecast-probability-field')),
        '70',
      );
      await tester.enterText(
        find.byKey(const Key('forecast-service-field')),
        'website-build',
      );
      await tester.tap(find.byKey(const Key('forecast-save')));
      await tester.pumpAndSettle();
      expect(fake.forecastCalls, [('opp-1', 70, 'website-build')]);
      expect(
        find.text('Win probability 70% · Service website-build'),
        findsOneWidget,
      );
    });

    testWidgets('evidence own-scope: no menu, zero fetch', (tester) async {
      final fake = _teamFake();
      await tester.pumpWidget(
        _teamHarness(fake, const [
          (Perm.teamView, 'all'),
          (Perm.legalConsentView, 'own'),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      expect(fake.userEvidenceCalls, 0);
    });

    testWidgets('evidence all-scope: confirm first, cancel fetches nothing', (
      tester,
    ) async {
      final fake = _teamFake();
      await tester.pumpWidget(
        _teamHarness(fake, const [
          (Perm.teamView, 'all'),
          (Perm.legalConsentView, 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      expect(find.text('Legal evidence'), findsOneWidget);
      expect(find.text('Remove from workspace'), findsNothing);
      await tester.tap(find.text('Legal evidence'));
      await tester.pumpAndSettle();
      expect(find.text('View legal evidence?'), findsOneWidget);
      expect(fake.userEvidenceCalls, 0);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(fake.userEvidenceCalls, 0);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Legal evidence'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View evidence'));
      await tester.pumpAndSettle();
      expect(fake.userEvidenceCalls, 1);
      expect(find.text('Legal acceptances (1)'), findsOneWidget);
      expect(find.text('terms v2026-12-26.3'), findsOneWidget);
      expect(find.text('Marketing consent events (0)'), findsOneWidget);
      expect(find.text('None recorded.'), findsNWidgets(2));
    });
  });
}

Capabilities _caps(List<(String, String)> grants) => Capabilities(
  roleKey: grants.isEmpty ? 'customer' : 'staff',
  roleName: 'Test',
  permissions: [
    for (final (key, scope) in grants)
      GrantedPermission(key: key, scope: scope),
  ],
);

Widget _contactHarness(
  _FakeDirectoryRepository fake,
  List<(String, String)> grants,
) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      directoryRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(grants)),
    ],
    child: MaterialApp.router(
      theme: LtTheme.light(),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(body: ContactDetailPage(contactId: 'contact-1')),
          ),
        ],
      ),
    ),
  );
}

Widget _opportunityHarness(
  _FakePipelineRepository fake,
  List<(String, String)> grants,
) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      pipelineRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(grants)),
    ],
    child: MaterialApp.router(
      theme: LtTheme.light(),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(
              body: OpportunityDetailPage(opportunityId: 'opp-1'),
            ),
          ),
        ],
      ),
    ),
  );
}

FakeOperationsRepository _teamFake() => FakeOperationsRepository()
  ..teamMembers = [
    const JsonRecord({
      'user_id': 'user-1',
      'display_name': 'Ada Lovelace',
      'email': 'ada@example.test',
      'role_name': 'Admin',
    }),
  ]
  ..evidence = const LegalEvidence(
    userId: 'user-1',
    acceptances: [
      JsonRecord({
        'document_key': 'terms',
        'document_version': '2026-12-26.3',
        'source': 'signup',
        'accepted_at': '2026-12-29T00:00:00Z',
      }),
    ],
  );

Widget _teamHarness(
  FakeOperationsRepository fake,
  List<(String, String)> grants,
) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(grants)),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: const Scaffold(body: TeamAdminTab()),
    ),
  );
}

final class _FakeDirectoryRepository implements DirectoryRepository {
  final List<(String, bool, String?)> decisionCalls = [];

  @override
  Future<Result<DirectoryContact>> contact(String id) async =>
      const Ok(DirectoryContact(id: 'contact-1', fullName: 'Ada Lovelace'));

  @override
  Future<Result<DirectoryContact>> setContactDecisionMaker(
    String id, {
    required bool isDecisionMaker,
    String? decisionRole,
  }) async {
    decisionCalls.add((id, isDecisionMaker, decisionRole));
    return Ok(
      DirectoryContact(
        id: id,
        fullName: 'Ada Lovelace',
        isDecisionMaker: isDecisionMaker,
        decisionRole: decisionRole,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakePipelineRepository implements PipelineRepository {
  final List<(String, int?, String?)> forecastCalls = [];

  @override
  Future<Result<Opportunity>> opportunity(String id) async => const Ok(
    Opportunity(
      id: 'opp-1',
      stageId: 'stage-1',
      name: 'Website rebuild',
      status: 'open',
    ),
  );

  @override
  Future<Result<List<OpportunityHistoryEntry>>> opportunityHistory(
    String id,
  ) async => const Ok([]);

  @override
  Future<Result<Opportunity>> setOpportunityForecast(
    String id, {
    int? probabilityPercent,
    String? serviceCode,
  }) async {
    forecastCalls.add((id, probabilityPercent, serviceCode));
    return Ok(
      Opportunity(
        id: id,
        stageId: 'stage-1',
        name: 'Website rebuild',
        status: 'open',
        probabilityPercent: probabilityPercent,
        serviceCode: serviceCode,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
