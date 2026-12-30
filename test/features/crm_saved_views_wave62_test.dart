// Wave 62: CRM saved views (6 backend operations) plus the
// export view_id integration. Payload-contract tests capture
// the exact method/path/query/body the real repository emits;
// widget tests prove the section fetches nothing without
// crm.views.view, a manage-only session can still create,
// shared writes render only at manage all-scope, edit/delete
// mirror the backend ownership rules, make-default is
// owner-only, and server errors are verbatim.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_completeness/data/datasources/crm_completeness_remote_datasource.dart';
import 'package:leadtend_app/features/crm_completeness/data/repositories/crm_completeness_repository_impl.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/repositories/crm_completeness_repository.dart';
import 'package:leadtend_app/features/crm_completeness/domain/usecases/crm_completeness_usecases.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/pages/crm_completeness_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:share_plus/share_plus.dart';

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
      statusCode == 204 ? '' : jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

CrmCompletenessRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return CrmCompletenessRepositoryImpl(
    CrmCompletenessRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _viewJson = <String, Object?>{
  'id': 'view-1',
  'workspace_id': 'ws-1',
  'owner_user_id': 'user-1',
  'entity_type': 'lead',
  'name': 'Qualified AE',
  'visibility': 'shared',
  'is_default': true,
  'filters': {'status': 'qualified', 'country': 'AE'},
  'columns': ['business_name', 'custom_band'],
  'sort': {'field': 'priority_rank', 'direction': 'asc'},
  'created_at': '2026-12-30T10:00:00Z',
  'updated_at': '2026-12-30T10:00:00Z',
};

SavedView _view({
  String id = 'view-1',
  String ownerUserId = 'user-1',
  String entityType = 'lead',
  String name = 'Qualified AE',
  String visibility = 'private',
  bool isDefault = false,
  Map<String, Object?> filters = const {'status': 'qualified'},
  List<String> columns = const ['business_name'],
  Map<String, Object?> sort = const {
    'field': 'priority_rank',
    'direction': 'asc',
  },
}) => SavedView(
  id: id,
  workspaceId: 'ws-1',
  ownerUserId: ownerUserId,
  entityType: entityType,
  name: name,
  visibility: visibility,
  isDefault: isDefault,
  filters: filters,
  columns: columns,
  sort: sort,
);

final class _FakeRepository implements CrmCompletenessRepository {
  List<SavedView> views = [_view()];
  int listFetches = 0;
  int getFetches = 0;
  String? lastEntityFilter;
  final List<CreateSavedViewInput> createCalls = [];
  final List<(String, PatchSavedViewInput)> patchCalls = [];
  final List<String> deleteCalls = [];
  final List<String> defaultCalls = [];
  String? lastExportViewId;
  int exportCalls = 0;
  Failure? listFailure;

  @override
  Future<Result<List<SavedView>>> listViews({String? entityType}) async {
    listFetches++;
    lastEntityFilter = entityType;
    if (listFailure != null) return Err(listFailure!);
    return Ok(
      views
          .where((v) => entityType == null || v.entityType == entityType)
          .toList(),
    );
  }

  @override
  Future<Result<SavedView>> createView(CreateSavedViewInput input) async {
    createCalls.add(input);
    final created = _view(
      id: 'view-new',
      entityType: input.entityType,
      name: input.name,
      visibility: input.visibility,
      isDefault: input.isDefault,
      filters: input.filters,
      columns: input.columns,
      sort: input.sort,
    );
    views = [...views, created];
    return Ok(created);
  }

  @override
  Future<Result<SavedView>> getView(String id) async {
    getFetches++;
    return Ok(views.firstWhere((v) => v.id == id));
  }

  @override
  Future<Result<SavedView>> patchView(
    String id,
    PatchSavedViewInput input,
  ) async {
    patchCalls.add((id, input));
    return Ok(_view(id: id, name: input.name));
  }

  @override
  Future<Result<void>> deleteView(String id) async {
    deleteCalls.add(id);
    views = views.where((v) => v.id != id).toList();
    return const Ok(null);
  }

  @override
  Future<Result<SavedView>> setDefaultView(String id) async {
    defaultCalls.add(id);
    return Ok(_view(id: id, isDefault: true));
  }

  @override
  Future<Result<CrmExportFile>> export({
    required String entityType,
    required String format,
    bool includeCustomFields = true,
    String? viewId,
  }) async {
    exportCalls++;
    lastExportViewId = viewId;
    return Ok(
      CrmExportFile(
        bytes: utf8.encode('id\n1\n'),
        filename: 'leadtend-leads-export.csv',
        format: format,
        rows: 1,
        truncated: false,
      ),
    );
  }

  @override
  Future<Result<Page<CrmExportRecord>>> exports({
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness(
  _FakeRepository repo, {
  required List<(String, String)> permissions,
  Future<ShareResult> Function(ShareParams params)? shareOverride,
}) {
  final caps = Capabilities(
    roleKey: 'staff',
    roleName: 'Staff',
    permissions: [
      for (final (key, scope) in permissions)
        GrantedPermission(key: key, scope: scope),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      crmCompletenessRepositoryProvider.overrideWithValue(repo),
      sessionProvider.overrideWithValue(
        Session(
          user: const AppUser(
            id: 'user-1',
            email: 'staff@example.test',
            displayName: 'Staff',
          ),
          workspace: const Workspace(id: 'ws-1', name: 'WS', slug: 'ws'),
          role: 'admin',
          roleKey: 'staff',
          roleName: 'Staff',
          capabilities: caps,
        ),
      ),
      capabilitiesProvider.overrideWithValue(caps),
    ],
    child: MaterialApp(
      home: Scaffold(body: CrmCompletenessPage(shareOverride: shareOverride)),
    ),
  );
}

Future<void> _pump(WidgetTester tester, Widget widget) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(widget);
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('list sends entity filter and parses items', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_viewJson],
        };
      final result = await _repo(adapter).listViews(entityType: 'lead');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/crm/views?entity_type=lead',
      );
      final view = result.valueOrNull!.single;
      expect(view.name, 'Qualified AE');
      expect(view.shared, isTrue);
      expect(view.isDefault, isTrue);
      expect(view.filters, {'status': 'qualified', 'country': 'AE'});
      expect(view.columns, ['business_name', 'custom_band']);
      expect(view.sortField, 'priority_rank');
      expect(view.sortDirection, 'asc');
    });

    test('list without filter sends no query', () async {
      final adapter = _CaptureAdapter()..responseBody = {'items': <Object?>[]};
      await _repo(adapter).listViews();
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/crm/views',
      );
    });

    test('create sends exact keys with trimmed name', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = _viewJson
        ..statusCode = 201;
      await _repo(adapter).createView(
        const CreateSavedViewInput(
          entityType: 'lead',
          name: ' Qualified AE ',
          visibility: 'shared',
          isDefault: true,
          filters: {'status': 'qualified', 'do_not_contact': false},
          columns: ['business_name'],
          sort: {'field': 'priority_rank', 'direction': 'asc'},
        ),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/crm/views',
      );
      expect(adapter.calls.single.$3, {
        'entity_type': 'lead',
        'name': 'Qualified AE',
        'visibility': 'shared',
        'is_default': true,
        'filters': {'status': 'qualified', 'do_not_contact': false},
        'columns': ['business_name'],
        'sort': {'field': 'priority_rank', 'direction': 'asc'},
      });
    });

    test('get/patch/delete/default hit exact paths and bodies', () async {
      final adapter = _CaptureAdapter()..responseBody = _viewJson;
      final repo = _repo(adapter);
      await repo.getView('view-1');
      await repo.patchView(
        'view-1',
        const PatchSavedViewInput(
          name: 'Renamed',
          visibility: 'private',
          isDefault: false,
          filters: {},
          columns: [],
          sort: {},
        ),
      );
      adapter.statusCode = 204;
      final deleted = await repo.deleteView('view-1');
      adapter.statusCode = 200;
      await repo.setDefaultView('view-1');
      expect(deleted.failureOrNull, isNull);
      expect(adapter.calls.map((c) => (c.$1, c.$2)).toList(), [
        ('GET', 'https://api.example.test/api/v1/crm/views/view-1'),
        ('PATCH', 'https://api.example.test/api/v1/crm/views/view-1'),
        ('DELETE', 'https://api.example.test/api/v1/crm/views/view-1'),
        ('POST', 'https://api.example.test/api/v1/crm/views/view-1/default'),
      ]);
      expect(adapter.calls[1].$3, {
        'name': 'Renamed',
        'visibility': 'private',
        'is_default': false,
        'filters': <String, Object?>{},
        'columns': <String>[],
        'sort': <String, Object?>{},
      });
    });

    test('export sends view_id only when a view is picked', () async {
      final adapter = _CaptureAdapter()..responseBody = {'ok': true};
      final repo = _repo(adapter);
      await repo.export(entityType: 'lead', format: 'csv', viewId: 'view-1');
      expect((adapter.calls.single.$3 as Map)['view_id'], 'view-1');
      await repo.export(entityType: 'lead', format: 'csv');
      expect((adapter.calls.last.$3 as Map).containsKey('view_id'), isFalse);
    });

    test('duplicate-name 409 surfaces verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 409
        ..responseBody = {
          'error': {
            'code': 'conflict',
            'message': 'A saved view with this name already exists',
          },
        };
      final result = await _repo(adapter).createView(
        const CreateSavedViewInput(entityType: 'lead', name: 'Qualified AE'),
      );
      expect(result.failureOrNull!.message, contains('already exists'));
    });
  });

  group('canEditSavedView mirrors backend ownership', () {
    test('owner private needs any manage scope', () {
      expect(
        canEditSavedView(_view(), currentUserId: 'user-1', manageScope: 'own'),
        isTrue,
      );
      expect(
        canEditSavedView(_view(), currentUserId: 'user-1', manageScope: null),
        isFalse,
      );
    });

    test('shared needs all scope, owner or not', () {
      final shared = _view(visibility: 'shared', ownerUserId: 'user-2');
      expect(
        canEditSavedView(shared, currentUserId: 'user-1', manageScope: 'own'),
        isFalse,
      );
      expect(
        canEditSavedView(shared, currentUserId: 'user-1', manageScope: 'all'),
        isTrue,
      );
      final ownShared = _view(visibility: 'shared');
      expect(
        canEditSavedView(
          ownShared,
          currentUserId: 'user-1',
          manageScope: 'own',
        ),
        isFalse,
      );
    });
  });

  group('widget gating and actions', () {
    testWidgets('no permission: no access, zero fetches', (tester) async {
      final repo = _FakeRepository();
      await _pump(tester, _harness(repo, permissions: const []));
      expect(find.text('No access'), findsOneWidget);
      expect(repo.listFetches, 0);
    });

    testWidgets('view-only lists, no actions, tap fetches detail', (
      tester,
    ) async {
      final repo = _FakeRepository();
      await _pump(
        tester,
        _harness(repo, permissions: const [(Perm.crmViewsView, 'all')]),
      );
      expect(find.text('Saved views'), findsOneWidget);
      expect(find.text('Qualified AE'), findsOneWidget);
      expect(find.byKey(const Key('view-create')), findsNothing);
      expect(find.byKey(const Key('view-edit-view-1')), findsNothing);
      expect(find.byKey(const Key('view-delete-view-1')), findsNothing);
      expect(find.byKey(const Key('view-default-view-1')), findsNothing);
      await tester.tap(find.byKey(const Key('view-tile-view-1')));
      await tester.pumpAndSettle();
      expect(repo.getFetches, 1);
      expect(find.textContaining('status: qualified'), findsNothing);
      expect(find.textContaining('Status: qualified'), findsOneWidget);
    });

    testWidgets('manage-only fetches nothing but can create private', (
      tester,
    ) async {
      final repo = _FakeRepository();
      await _pump(
        tester,
        _harness(repo, permissions: const [(Perm.crmViewsManage, 'own')]),
      );
      expect(repo.listFetches, 0);
      expect(find.textContaining('cannot list them'), findsOneWidget);
      await tester.tap(find.byKey(const Key('view-create')));
      await tester.pumpAndSettle();
      // Shared needs all scope: chip disabled at own scope.
      final sharedChip = tester.widget<ChoiceChip>(
        find.byKey(const Key('view-visibility-shared')),
      );
      expect(sharedChip.onSelected, isNull);
      await tester.enterText(find.byKey(const Key('view-name')), 'My leads');
      await tester.enterText(
        find.byKey(const Key('view-filter-status')),
        'qualified',
      );
      await tester.ensureVisible(find.byKey(const Key('view-submit')));
      await tester.tap(find.byKey(const Key('view-submit')));
      await tester.pumpAndSettle();
      expect(repo.createCalls, hasLength(1));
      expect(repo.createCalls.single.visibility, 'private');
      expect(repo.createCalls.single.filters, {'status': 'qualified'});
    });

    testWidgets('all-scope can create shared with columns and sort', (
      tester,
    ) async {
      final repo = _FakeRepository();
      await _pump(
        tester,
        _harness(
          repo,
          permissions: const [
            (Perm.crmViewsView, 'all'),
            (Perm.crmViewsManage, 'all'),
          ],
        ),
      );
      await tester.tap(find.byKey(const Key('view-create')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('view-name')), 'Team view');
      await tester.tap(find.byKey(const Key('view-visibility-shared')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('view-column-business_name')),
      );
      await tester.tap(find.byKey(const Key('view-column-business_name')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('view-submit')));
      await tester.tap(find.byKey(const Key('view-submit')));
      await tester.pumpAndSettle();
      expect(repo.createCalls.single.visibility, 'shared');
      expect(repo.createCalls.single.columns, ['business_name']);
    });

    testWidgets('own-scope: other shared view has no edit/delete', (
      tester,
    ) async {
      final repo = _FakeRepository()
        ..views = [
          _view(),
          _view(
            id: 'view-2',
            ownerUserId: 'user-2',
            name: 'Team view',
            visibility: 'shared',
          ),
        ];
      await _pump(
        tester,
        _harness(
          repo,
          permissions: const [
            (Perm.crmViewsView, 'all'),
            (Perm.crmViewsManage, 'own'),
          ],
        ),
      );
      expect(find.byKey(const Key('view-edit-view-1')), findsOneWidget);
      expect(find.byKey(const Key('view-edit-view-2')), findsNothing);
      expect(find.byKey(const Key('view-delete-view-2')), findsNothing);
      // Make-default is owner-only.
      expect(find.byKey(const Key('view-default-view-1')), findsOneWidget);
      expect(find.byKey(const Key('view-default-view-2')), findsNothing);
      await tester.tap(find.byKey(const Key('view-default-view-1')));
      await tester.pumpAndSettle();
      expect(repo.defaultCalls, ['view-1']);
    });

    testWidgets('edit preserves filters/columns/sort, delete confirms', (
      tester,
    ) async {
      final repo = _FakeRepository();
      await _pump(
        tester,
        _harness(
          repo,
          permissions: const [
            (Perm.crmViewsView, 'all'),
            (Perm.crmViewsManage, 'own'),
          ],
        ),
      );
      await tester.tap(find.byKey(const Key('view-edit-view-1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('view-name')), 'Renamed');
      await tester.ensureVisible(find.byKey(const Key('view-submit')));
      await tester.tap(find.byKey(const Key('view-submit')));
      await tester.pumpAndSettle();
      expect(repo.patchCalls.single.$1, 'view-1');
      expect(repo.patchCalls.single.$2.name, 'Renamed');
      expect(repo.patchCalls.single.$2.filters, {'status': 'qualified'});
      expect(repo.patchCalls.single.$2.columns, ['business_name']);
      expect(repo.patchCalls.single.$2.sort, {
        'field': 'priority_rank',
        'direction': 'asc',
      });

      await tester.tap(find.byKey(const Key('view-delete-view-1')));
      await tester.pumpAndSettle();
      expect(find.text('Delete saved view?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, ['view-1']);
    });

    testWidgets("other owner's default is not labelled personal", (
      tester,
    ) async {
      final repo = _FakeRepository()
        ..views = [
          _view(
            id: 'view-9',
            ownerUserId: 'user-2',
            name: 'Team default',
            visibility: 'shared',
            isDefault: true,
          ),
        ];
      await _pump(
        tester,
        _harness(repo, permissions: const [(Perm.crmViewsView, 'all')]),
      );
      expect(find.text('Team default'), findsOneWidget);
      expect(find.textContaining('★'), findsNothing);
      expect(find.textContaining('Default'), findsNothing);
    });

    testWidgets('entity filter refetches with the filter', (tester) async {
      final repo = _FakeRepository()
        ..views = [
          _view(),
          _view(id: 'view-3', entityType: 'account', name: 'Key accounts'),
        ];
      await _pump(
        tester,
        _harness(repo, permissions: const [(Perm.crmViewsView, 'all')]),
      );
      await tester.tap(find.byKey(const Key('view-filter-account')));
      await tester.pumpAndSettle();
      expect(repo.lastEntityFilter, 'account');
      expect(find.text('Key accounts'), findsOneWidget);
      expect(find.text('Qualified AE'), findsNothing);
    });

    testWidgets('honest empty and verbatim error with retry', (tester) async {
      final repo = _FakeRepository()..views = [];
      await _pump(
        tester,
        _harness(repo, permissions: const [(Perm.crmViewsView, 'all')]),
      );
      expect(find.textContaining('No saved views yet'), findsOneWidget);

      final failing = _FakeRepository()
        ..listFailure = const ServerFailure('views unavailable');
      await _pump(
        tester,
        _harness(failing, permissions: const [(Perm.crmViewsView, 'all')]),
      );
      expect(find.textContaining('views unavailable'), findsWidgets);
    });

    testWidgets('export picker sends view_id; absent without view key', (
      tester,
    ) async {
      final repo = _FakeRepository();
      await _pump(
        tester,
        _harness(
          repo,
          permissions: const [
            (Perm.crmViewsView, 'all'),
            (Perm.crmExport, 'all'),
            (Perm.leadsView, 'all'),
          ],
          shareOverride: (_) async =>
              const ShareResult('ok', ShareResultStatus.success),
        ),
      );
      await tester.ensureVisible(find.byKey(const Key('export-view')));
      await tester.tap(find.byKey(const Key('export-view')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Qualified AE').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('crm-export')));
      await tester.tap(find.byKey(const Key('crm-export')));
      await tester.pumpAndSettle();
      expect(repo.exportCalls, 1);
      expect(repo.lastExportViewId, 'view-1');
    });

    testWidgets('export picker absent without views view key', (tester) async {
      final noViewKey = _FakeRepository();
      await _pump(
        tester,
        _harness(
          noViewKey,
          permissions: const [(Perm.crmExport, 'all'), (Perm.leadsView, 'all')],
        ),
      );
      expect(find.byKey(const Key('export-view')), findsNothing);
      expect(noViewKey.listFetches, 0);
    });
  });
}
