// Wave 45: staff lead bulk actions (3 ops). Payload-contract
// tests capture exact method/path/body (including
// `assigned_to: null` for unassign); widget tests prove
// permission gating with zero picker fetch, assign/tag/purge
// flows, honest notices without team.view/tags.view, the error
// path keeping the selection, and filter changes clearing it.
// The leads list is single-page (no load-more), so selection
// never spans pages.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:leadtend_app/features/crm_operations/crm_operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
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

Lead _lead(String id, String name) =>
    Lead(JsonRecord({'id': id, 'business_name': name, 'status': 'new'}));

final class _FakeLeadsRepo extends Fake implements LeadsRepository {
  int listCalls = 0;
  int allTagsCalls = 0;
  final List<(List<String>, String?)> assigns = [];
  final List<(List<String>, List<String>)> tagsApplied = [];
  int purges = 0;
  Failure? bulkFailure;

  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async {
    listCalls++;
    final items = [
      _lead('lead-1', 'Alpha Bakery'),
      _lead('lead-2', 'Beta Gym'),
    ];
    return Ok(Page(items: items, total: items.length, limit: limit, offset: 0));
  }

  @override
  Future<Result<List<LeadTag>>> allTags() async {
    allTagsCalls++;
    return const Ok([
      LeadTag(JsonRecord({'id': 'tag-1', 'name': 'Hot'})),
      LeadTag(JsonRecord({'id': 'tag-2', 'name': 'Cold'})),
    ]);
  }

  @override
  Future<Result<int>> bulkAssign(
    List<String> leadIds,
    String? assignedTo,
  ) async {
    assigns.add((leadIds, assignedTo));
    final failure = bulkFailure;
    return failure != null ? Err(failure) : Ok(leadIds.length);
  }

  @override
  Future<Result<int>> bulkTag(List<String> leadIds, List<String> tagIds) async {
    tagsApplied.add((leadIds, tagIds));
    final failure = bulkFailure;
    return failure != null ? Err(failure) : Ok(leadIds.length * tagIds.length);
  }

  @override
  Future<Result<int>> purgeExpiredCoordinates() async {
    purges++;
    final failure = bulkFailure;
    return failure != null ? Err(failure) : const Ok(7);
  }
}

final class _FakeOperationsRepo extends Fake implements OperationsRepository {
  @override
  Future<Result<ObservabilitySummary>> observabilitySummary() =>
      throw UnimplementedError();

  int teamCalls = 0;

  @override
  Future<Result<List<JsonRecord>>> team() async {
    teamCalls++;
    return const Ok([
      JsonRecord({
        'user_id': 'user-9',
        'display_name': 'Sara Staff',
        'email': 'sara@example.test',
      }),
    ]);
  }
}

Capabilities _caps(List<String> keys, {String role = 'staff'}) => Capabilities(
  roleKey: role,
  roleName: role,
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _host(
  _FakeLeadsRepo leads,
  _FakeOperationsRepo operations,
  Capabilities caps,
) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    leadsRepositoryProvider.overrideWithValue(leads),
    operationsRepositoryProvider.overrideWithValue(operations),
    capabilitiesProvider.overrideWithValue(caps),
  ],
  child: MaterialApp.router(
    routerConfig: GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: LeadsPage()),
        ),
        GoRoute(
          path: '/crm/leads/:id',
          builder: (_, _) => const Scaffold(body: Text('Lead detail')),
        ),
      ],
    ),
  ),
);

Future<void> _selectTwoLeads(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('leads-select-toggle')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('lead-select-lead-1')));
  await tester.tap(find.byKey(const Key('lead-select-lead-2')));
  await tester.pumpAndSettle();
  expect(find.text('2 selected'), findsOneWidget);
}

void main() {
  group('payload contract', () {
    test('all 3 ops hit exact method/path/body and parse counts', () async {
      final adapter = _CaptureAdapter();
      final repo = _repo(adapter);

      adapter.responseBody = {'updated': 2};
      expect(
        (await repo.bulkAssign(['lead-1', 'lead-2'], 'user-9')).valueOrNull,
        2,
      );
      adapter.responseBody = {'updated': 1};
      expect((await repo.bulkAssign(['lead-1'], null)).valueOrNull, 1);
      adapter.responseBody = {'updated': 4};
      expect(
        (await repo.bulkTag(
          ['lead-1', 'lead-2'],
          ['tag-1', 'tag-2'],
        )).valueOrNull,
        4,
      );
      adapter.responseBody = {'purged': 7};
      expect((await repo.purgeExpiredCoordinates()).valueOrNull, 7);

      expect(adapter.calls.map((c) => '${c.$1} ${c.$2} ${jsonEncode(c.$3)}'), [
        'POST /api/v1/leads/bulk-assign '
            '{"lead_ids":["lead-1","lead-2"],"assigned_to":"user-9"}',
        'POST /api/v1/leads/bulk-assign '
            '{"lead_ids":["lead-1"],"assigned_to":null}',
        'POST /api/v1/leads/bulk-tag '
            '{"lead_ids":["lead-1","lead-2"],"tag_ids":["tag-1","tag-2"]}',
        'POST /api/v1/leads/purge-expired-coordinates null',
      ]);
    });
  });

  group('widget gating and flows', () {
    setUp(() {
      // Wide surface so the header actions and selection bar fit.
    });

    Future<void> pumpHost(
      WidgetTester tester,
      _FakeLeadsRepo leads,
      _FakeOperationsRepo operations,
      Capabilities caps,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(leads, operations, caps));
      await tester.pumpAndSettle();
    }

    testWidgets('customer sees no bulk UI and fetches zero extra', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo();
      final operations = _FakeOperationsRepo();
      await pumpHost(tester, leads, operations, _caps([], role: 'customer'));

      expect(find.byKey(const Key('leads-select-toggle')), findsNothing);
      expect(find.byKey(const Key('leads-purge-button')), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      // Long-press must not enter a selection mode either.
      await tester.longPress(find.byKey(const Key('lead-lead-1')));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNothing);
      expect(leads.allTagsCalls, 0);
      expect(operations.teamCalls, 0);
      expect(leads.assigns, isEmpty);
      expect(leads.purges, 0);
    });

    testWidgets('bulk_assign without team.view: notice, zero team fetch, '
        'unassign works', (tester) async {
      final leads = _FakeLeadsRepo();
      final operations = _FakeOperationsRepo();
      await pumpHost(tester, leads, operations, _caps([Perm.leadsBulkAssign]));
      await _selectTwoLeads(tester);

      await tester.tap(find.byKey(const Key('bulk-assign-button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('team.view'), findsOneWidget);
      expect(operations.teamCalls, 0);

      await tester.tap(find.byKey(const Key('bulk-assign-unassign')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-assign-confirm')));
      await tester.pumpAndSettle();

      expect(leads.assigns, hasLength(1));
      expect(leads.assigns.single.$1, ['lead-1', 'lead-2']);
      expect(leads.assigns.single.$2, isNull);
      expect(find.text('Assigned 2 leads.'), findsOneWidget);
      // Selection cleared after success.
      expect(find.text('2 selected'), findsNothing);
    });

    testWidgets('bulk_assign with team.view lists members and assigns', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo();
      final operations = _FakeOperationsRepo();
      await pumpHost(
        tester,
        leads,
        operations,
        _caps([Perm.leadsBulkAssign, Perm.teamView]),
      );
      await _selectTwoLeads(tester);

      await tester.tap(find.byKey(const Key('bulk-assign-button')));
      await tester.pumpAndSettle();
      expect(operations.teamCalls, 1);
      expect(find.text('Sara Staff'), findsOneWidget);

      await tester.tap(find.byKey(const Key('bulk-assign-member-user-9')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-assign-confirm')));
      await tester.pumpAndSettle();

      expect(leads.assigns, hasLength(1));
      expect(leads.assigns.single.$1, ['lead-1', 'lead-2']);
      expect(leads.assigns.single.$2, 'user-9');
      expect(find.text('Assigned 2 leads.'), findsOneWidget);
    });

    testWidgets('bulk_tag without tags.view: notice, zero tag fetch', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo();
      final operations = _FakeOperationsRepo();
      await pumpHost(tester, leads, operations, _caps([Perm.leadsBulkTag]));
      await _selectTwoLeads(tester);

      await tester.tap(find.byKey(const Key('bulk-tag-button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('tags.view'), findsOneWidget);
      expect(leads.allTagsCalls, 0);
      expect(find.byKey(const Key('bulk-tag-confirm')), findsOneWidget);
      final confirm = tester.widget<FilledButton>(
        find.byKey(const Key('bulk-tag-confirm')),
      );
      expect(confirm.onPressed, isNull);
    });

    testWidgets('bulk_tag with tags.view applies chosen tags', (tester) async {
      final leads = _FakeLeadsRepo();
      final operations = _FakeOperationsRepo();
      await pumpHost(
        tester,
        leads,
        operations,
        _caps([Perm.leadsBulkTag, Perm.tagsView]),
      );
      await _selectTwoLeads(tester);

      await tester.tap(find.byKey(const Key('bulk-tag-button')));
      await tester.pumpAndSettle();
      expect(leads.allTagsCalls, 1);
      await tester.tap(find.byKey(const Key('bulk-tag-tag-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-tag-confirm')));
      await tester.pumpAndSettle();

      expect(leads.tagsApplied, hasLength(1));
      expect(leads.tagsApplied.single.$1, ['lead-1', 'lead-2']);
      expect(leads.tagsApplied.single.$2, ['tag-1']);
      expect(find.text('Tagged 2 lead/tag pairs.'), findsOneWidget);
      expect(find.text('2 selected'), findsNothing);
    });

    testWidgets('purge-only session: purge button, no select toggle, '
        'exact count reported', (tester) async {
      final leads = _FakeLeadsRepo();
      final operations = _FakeOperationsRepo();
      await pumpHost(
        tester,
        leads,
        operations,
        _caps([Perm.leadsPurgeCoordinates]),
      );

      expect(find.byKey(const Key('leads-select-toggle')), findsNothing);
      await tester.tap(find.byKey(const Key('leads-purge-button')));
      await tester.pumpAndSettle();
      expect(find.text('Purge expired coordinates?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('purge-coordinates-confirm')));
      await tester.pumpAndSettle();

      expect(leads.purges, 1);
      expect(find.text('Purged 7 expired coordinates.'), findsOneWidget);
    });

    testWidgets('bulk error shows server message and keeps selection', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo()
        ..bulkFailure = const ServerFailure('Unknown lead in bulk request');
      final operations = _FakeOperationsRepo();
      await pumpHost(tester, leads, operations, _caps([Perm.leadsBulkAssign]));
      await _selectTwoLeads(tester);

      await tester.tap(find.byKey(const Key('bulk-assign-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-assign-unassign')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-assign-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('Unknown lead in bulk request'), findsOneWidget);
      expect(find.text('2 selected'), findsOneWidget);
    });

    testWidgets('changing the status filter clears the selection', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo();
      final operations = _FakeOperationsRepo();
      await pumpHost(tester, leads, operations, _caps([Perm.leadsBulkAssign]));
      await _selectTwoLeads(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Qualified'));
      await tester.pumpAndSettle();
      expect(find.text('0 selected'), findsOneWidget);
    });
  });
}
