// Wave 46: account relationships + coverage enqueue.
// Payload-contract tests capture exact method/path/query/body;
// widget tests prove permission gating (zero fetch without the
// key), filter + load-more, stale-response guard, relationship
// edit, and the manage-only enqueue action.
import 'dart:async';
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
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_ai/data/datasources/ai_remote_datasource.dart';
import 'package:leadtend_app/features/crm_ai/data/repositories/ai_repository_impl.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/domain/repositories/ai_repository.dart';
import 'package:leadtend_app/features/crm_ai/presentation/pages/ai_page.dart';
import 'package:leadtend_app/features/crm_directory/data/datasources/directory_remote_datasource.dart';
import 'package:leadtend_app/features/crm_directory/data/repositories/directory_repository_impl.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_detail_pages.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_page.dart';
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

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'https://leadtend.tech'));
  dio.httpClientAdapter = adapter;
  return ApiClient(dio: dio, cookieStore: SecureCookieStore());
}

const _partnerJson = <String, Object?>{
  'id': 'a1',
  'workspace_id': 'w1',
  'name': 'Acme',
  'relationship_type': 'partner',
  'contact_count': 3,
  'opportunity_count': 1,
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

final class _FakeDirectory implements DirectoryRepository {
  int accountCalls = 0;
  final List<(String, int)> byRelationshipCalls = [];
  String? patchedType;
  Completer<Result<Page<DirectoryAccount>>>? pendingFilter;

  @override
  Future<Result<Page<DirectoryAccount>>> accounts({
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    accountCalls++;
    return const Ok(
      Page(
        items: [DirectoryAccount(id: 'a1', name: 'Acme')],
        total: 1,
        limit: 50,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<Page<DirectoryAccount>>> accountsByRelationship({
    required String relationshipType,
    int limit = 50,
    int offset = 0,
  }) {
    byRelationshipCalls.add((relationshipType, offset));
    final pending = pendingFilter;
    if (pending != null) {
      pendingFilter = null;
      return pending.future;
    }
    // Partner page: 51 total so load-more is exercised.
    if (offset == 0) {
      return Future.value(
        Ok(
          Page(
            items: [
              for (var i = 0; i < 50; i++)
                DirectoryAccount(
                  id: 'p$i',
                  name: 'Partner $i',
                  relationshipType: relationshipType,
                ),
            ],
            total: 51,
            limit: limit,
            offset: offset,
          ),
        ),
      );
    }
    return Future.value(
      Ok(
        Page(
          items: [
            DirectoryAccount(
              id: 'p50',
              name: 'Partner 50',
              relationshipType: relationshipType,
            ),
          ],
          total: 51,
          limit: limit,
          offset: offset,
        ),
      ),
    );
  }

  @override
  Future<Result<DirectoryAccount>> account(String id) async =>
      const Ok(DirectoryAccount(id: 'a1', name: 'Acme'));

  @override
  Future<Result<DirectoryAccount>> setAccountRelationship(
    String id,
    String relationshipType,
  ) async {
    patchedType = relationshipType;
    return Ok(
      DirectoryAccount(
        id: id,
        name: 'Acme',
        relationshipType: relationshipType,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakeAi implements AiRepository {
  int enqueueCalls = 0;
  int coverageCalls = 0;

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

  @override
  Future<Result<CoverageEnqueueResult>> enqueueCoverage() async {
    enqueueCalls++;
    return const Ok(CoverageEnqueueResult(inserted: 7, requeued: 3));
  }

  @override
  Future<Result<AnalysisCoverage>> analysisCoverage() async {
    coverageCalls++;
    return const Ok(
      AnalysisCoverage(
        totalLeads: 10,
        analyzedLeads: 4,
        remainingLeads: 6,
        inFlightLeads: 0,
        failedLeads: 0,
        jobsQueued: 0,
        jobsRunning: 0,
        jobsSucceeded: 4,
        jobsFailed: 0,
      ),
    );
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

Widget _directoryHarness(_FakeDirectory repo, List<String> keys) {
  final router = GoRouter(
    initialLocation: '/crm/directory',
    routes: [
      GoRoute(
        path: '/crm/directory',
        builder: (_, _) => const Scaffold(body: DirectoryPage()),
      ),
      GoRoute(
        path: '/crm/directory/accounts/:id',
        builder: (_, state) => Scaffold(
          body: AccountDetailPage(accountId: state.pathParameters['id']!),
        ),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      directoryRepositoryProvider.overrideWithValue(repo),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
    ],
    child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
  );
}

void main() {
  group('payload contracts', () {
    test('by-relationship sends exact path and query', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_partnerJson],
          'total': 1,
        };
      final repo = DirectoryRepositoryImpl(
        DirectoryRemoteDataSource(_api(adapter)),
      );
      final result = await repo.accountsByRelationship(
        relationshipType: 'partner',
        limit: 25,
        offset: 100,
      );
      final page = result.fold((p) => p, (f) => throw f);
      expect(page.total, 1);
      expect(page.items.single.relationshipType, 'partner');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/accounts/by-relationship'
        '?relationship_type=partner&limit=25&offset=100',
      );
    });

    test('relationship patch sends exact body and parses reply', () async {
      final adapter = _CaptureAdapter()..responseBody = _partnerJson;
      final repo = DirectoryRepositoryImpl(
        DirectoryRemoteDataSource(_api(adapter)),
      );
      final result = await repo.setAccountRelationship('a1', 'partner');
      expect(result.fold((a) => a.relationshipType, (f) => throw f), 'partner');
      expect(adapter.calls.single.$1, 'PATCH');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/accounts/a1/relationship',
      );
      expect(adapter.calls.single.$3, {'relationship_type': 'partner'});
    });

    test('enqueue sends exact path and parses counts', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {'inserted': 7, 'requeued': 3};
      final repo = AiRepositoryImpl(AiRemoteDataSource(_api(adapter)));
      final result = await repo.enqueueCoverage();
      final sweep = result.fold((s) => s, (f) => throw f);
      expect(sweep.inserted, 7);
      expect(sweep.requeued, 3);
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/analysis-coverage/enqueue',
      );
    });
  });

  group('accounts relationship filter', () {
    testWidgets('filter, load-more and back to all', (tester) async {
      final repo = _FakeDirectory();
      await tester.pumpWidget(
        _directoryHarness(repo, [Perm.accountsView, Perm.accountsUpdate]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Acme'), findsOneWidget);
      expect(find.text('Partner'), findsOneWidget); // chip

      await tester.tap(find.widgetWithText(ChoiceChip, 'Partner'));
      await tester.pumpAndSettle();
      expect(repo.byRelationshipCalls, [('partner', 0)]);
      expect(find.text('Partner 0'), findsOneWidget);
      expect(find.text('Showing 50 of 51'), findsOneWidget);
      // Search hidden while filtered (endpoint has no search).
      expect(find.text('Search accounts…'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Load more accounts'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Load more accounts'));
      await tester.pumpAndSettle();
      expect(repo.byRelationshipCalls, [('partner', 0), ('partner', 50)]);
      await tester.scrollUntilVisible(
        find.text('Partner 50'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Partner 50'), findsOneWidget);
    });

    testWidgets('stale filter response is dropped', (tester) async {
      final repo = _FakeDirectory();
      await tester.pumpWidget(_directoryHarness(repo, [Perm.accountsView]));
      await tester.pumpAndSettle();
      final pending = Completer<Result<Page<DirectoryAccount>>>();
      repo.pendingFilter = pending;
      await tester.tap(find.widgetWithText(ChoiceChip, 'Vendor'));
      await tester.pump();
      // Switch away before the vendor response lands.
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();
      pending.complete(
        const Ok(
          Page(
            items: [
              DirectoryAccount(
                id: 'v1',
                name: 'Stale Vendor',
                relationshipType: 'vendor',
              ),
            ],
            total: 1,
            limit: 50,
            offset: 0,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stale Vendor'), findsNothing);
      expect(find.text('Acme'), findsOneWidget);
    });

    testWidgets('customer without accounts.view fetches nothing', (
      tester,
    ) async {
      final repo = _FakeDirectory();
      await tester.pumpWidget(_directoryHarness(repo, const []));
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(repo.accountCalls, 0);
      expect(repo.byRelationshipCalls, isEmpty);
    });
  });

  group('account detail relationship', () {
    testWidgets('honest not-reported, edit patches and shows result', (
      tester,
    ) async {
      final repo = _FakeDirectory();
      await tester.pumpWidget(
        _directoryHarness(repo, [Perm.accountsView, Perm.accountsUpdate]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Acme'));
      await tester.pumpAndSettle();
      expect(find.text('Relationship'), findsOneWidget);
      expect(
        find.text('Not reported by the server for this account yet.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Partner').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(repo.patchedType, 'partner');
      expect(find.text('Partner'), findsOneWidget);
    });

    testWidgets('no edit action without accounts.update', (tester) async {
      final repo = _FakeDirectory();
      await tester.pumpWidget(_directoryHarness(repo, [Perm.accountsView]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Acme'));
      await tester.pumpAndSettle();
      expect(find.text('Relationship'), findsOneWidget);
      expect(find.text('Change'), findsNothing);
    });
  });

  group('coverage enqueue', () {
    Widget aiHarness(_FakeAi repo, List<String> keys) => ProviderScope(
      retry: noProviderRetry,
      overrides: [
        aiRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.dark(),
        home: const Scaffold(body: AiPage()),
      ),
    );

    testWidgets('manage-only reaches tab, enqueues, fetches no coverage', (
      tester,
    ) async {
      final repo = _FakeAi();
      await tester.pumpWidget(aiHarness(repo, [Perm.analysisCoverageManage]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analysis'));
      await tester.pumpAndSettle();
      expect(find.text('Enqueue missing/stale'), findsOneWidget);
      expect(repo.coverageCalls, 0);
      await tester.tap(find.text('Enqueue missing/stale'));
      await tester.pumpAndSettle();
      expect(repo.enqueueCalls, 1);
      expect(
        find.text('Enqueue sweep done: 7 inserted, 3 requeued.'),
        findsOneWidget,
      );
      expect(repo.coverageCalls, 0);
    });

    testWidgets('no enqueue action without manage', (tester) async {
      final repo = _FakeAi();
      await tester.pumpWidget(aiHarness(repo, [Perm.analysisCoverageView]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analysis'));
      await tester.pumpAndSettle();
      expect(find.text('Enqueue missing/stale'), findsNothing);
      expect(repo.enqueueCalls, 0);
    });
  });
}
