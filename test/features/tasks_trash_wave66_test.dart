// Wave 66: task detail/edit/trash + restore. Contract tests capture
// the exact method/path/query/body the real repository emits for
// the eight wired operations; widget tests prove permission gating
// (no fetch without the gating permission, view-only gets no
// mutation controls, restore only with the entity's delete key).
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
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/usecases/operations_usecases.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/task_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/trash_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?, Map<String, Object?>)> calls = [];
  final List<(int, String)> responses = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((
      options.method,
      options.path,
      options.data,
      options.queryParameters,
    ));
    final (status, body) = responses.isEmpty
        ? (200, '{}')
        : responses.removeAt(0);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

OperationsRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = adapter;
  return OperationsRepositoryImpl(
    OperationsRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

CrmTask _task({
  String id = 'task-1',
  String title = 'Call the bakery',
  String? notes = 'Ask about catering',
  bool completed = false,
}) => CrmTask(
  JsonRecord({
    'id': id,
    'workspace_id': 'ws-1',
    'lead_id': 'lead-1',
    'assignee_user_id': 'user-1',
    'title': title,
    'notes': notes,
    'due_at': DateTime.now()
        .add(const Duration(days: 2))
        .toUtc()
        .toIso8601String(),
    'completed_at': completed ? DateTime.now().toUtc().toIso8601String() : null,
    'created_at': '2026-12-28T00:00:00Z',
    'updated_at': '2026-12-29T00:00:00Z',
    'version': 3,
    'deleted_at': null,
  }),
);

TrashItem _trashItem(
  String type,
  String id,
  String label, {
  bool expired = false,
}) => TrashItem(
  JsonRecord({
    'entity_type': type,
    'id': id,
    'workspace_id': 'ws-1',
    'label': label,
    'deleted_at': DateTime.now()
        .subtract(const Duration(days: 1))
        .toUtc()
        .toIso8601String(),
    'deleted_by': 'user-1',
    'restore_until': DateTime.now()
        .add(Duration(days: expired ? -1 : 29))
        .toUtc()
        .toIso8601String(),
    'version': 2,
  }),
);

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'Staff',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _harness(
  FakeOperationsRepository fake,
  List<String> permissions, {
  String initial = '/crm/operations',
}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: '/crm/operations',
        builder: (_, _) => const Scaffold(body: OperationsPage()),
      ),
      GoRoute(
        path: '/crm/operations/tasks/:id',
        builder: (_, state) => Scaffold(
          body: TaskDetailPage(id: state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/crm/leads/:id',
        builder: (_, _) => const Scaffold(body: Text('Lead detail stub')),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(permissions)),
    ],
    child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
  );
}

void main() {
  group('permission keys', () {
    test('exact backend rbac_guard keys', () {
      expect(Perm.tasksUpdate, 'tasks.update');
      expect(Perm.tasksDelete, 'tasks.delete');
      expect(Perm.trashView, 'trash.view');
      expect(Perm.leadsDelete, 'leads.delete');
    });

    test('restore permission per entity type, unknown is null', () {
      expect(restorePermissionFor('lead'), 'leads.delete');
      expect(restorePermissionFor('account'), 'accounts.delete');
      expect(restorePermissionFor('contact'), 'contacts.delete');
      expect(restorePermissionFor('task'), 'tasks.delete');
      expect(restorePermissionFor('invoice'), isNull);
    });
  });

  group('buildTaskPatch', () {
    test('unchanged fields send nothing', () {
      final task = _task();
      final patch = buildTaskPatch(
        original: task,
        title: task.title,
        notes: task.notes!,
        dueAt: task.dueAt,
        completed: false,
      );
      expect(patch.body, isNull);
      expect(patch.error, 'Nothing to change.');
    });

    test('only changed fields are sent; cleared notes are explicit', () {
      final task = _task();
      final patch = buildTaskPatch(
        original: task,
        title: '  Call the cafe  ',
        notes: '',
        dueAt: task.dueAt,
        completed: true,
      );
      expect(patch.error, isNull);
      expect(patch.body, {
        'title': 'Call the cafe',
        'notes': '',
        'completed': true,
      });
    });

    test('reopening a completed task sends completed false', () {
      final task = _task(completed: true);
      final patch = buildTaskPatch(
        original: task,
        title: task.title,
        notes: task.notes!,
        dueAt: task.dueAt,
        completed: false,
      );
      expect(patch.body, {'completed': false});
    });

    test('empty title and missing due date are rejected', () {
      final task = _task();
      expect(
        buildTaskPatch(
          original: task,
          title: ' ',
          notes: '',
          dueAt: task.dueAt,
          completed: false,
        ).error,
        'Title is required.',
      );
      expect(
        buildTaskPatch(
          original: task,
          title: task.title,
          notes: '',
          dueAt: null,
          completed: false,
        ).error,
        'A due date is required.',
      );
    });
  });

  group('repository contract', () {
    test('task detail, patch and delete hit exact paths', () async {
      final adapter = _CaptureAdapter()
        ..responses.addAll([
          (200, jsonEncode(_task().fields)),
          (200, jsonEncode(_task(title: 'Renamed').fields)),
          (
            200,
            jsonEncode({
              'entity_type': 'task',
              'id': 'task-1',
              'workspace_id': 'ws-1',
              'label': 'Call the bakery',
              'deleted_at': '2026-12-30T00:00:00Z',
              'deleted_by': 'user-1',
              'restore_until': '2027-01-29T00:00:00Z',
              'version': 4,
            }),
          ),
        ]);
      final repo = _repo(adapter);

      final detail = await repo.taskDetail('task-1');
      expect(detail.valueOrNull?.title, 'Call the bakery');
      expect(detail.valueOrNull?.version, 3);

      final updated = await repo.updateTask('task-1', {'title': 'Renamed'});
      expect(updated.valueOrNull?.title, 'Renamed');

      final deleted = await repo.deleteTask('task-1');
      expect(deleted.valueOrNull?.entityType, 'task');
      expect(deleted.valueOrNull?.restoreUntil, isNotNull);

      expect(adapter.calls.map((c) => (c.$1, c.$2)).toList(), [
        ('GET', '/api/v1/tasks/task-1'),
        ('PATCH', '/api/v1/tasks/task-1'),
        ('DELETE', '/api/v1/tasks/task-1'),
      ]);
      expect(adapter.calls[1].$3, {'title': 'Renamed'});
    });

    test('trash list sends filter and parses restore window', () async {
      final adapter = _CaptureAdapter()
        ..responses.add((
          200,
          jsonEncode({
            'items': [
              {
                'entity_type': 'lead',
                'id': 'lead-9',
                'workspace_id': 'ws-1',
                'label': 'Bakery One',
                'deleted_at': '2026-12-29T00:00:00Z',
                'deleted_by': null,
                'restore_until': '2027-01-28T00:00:00Z',
                'version': 2,
              },
            ],
            'total': 1,
            'limit': 50,
            'offset': 0,
            'restore_window_days': 30,
          }),
        ));
      final page = await _repo(adapter)
          .trash(entityType: 'lead', limit: 25, offset: 5);
      expect(page.valueOrNull?.restoreWindowDays, 30);
      expect(page.valueOrNull?.items.single.label, 'Bakery One');
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/trash');
      expect(adapter.calls.single.$4, {
        'entity_type': 'lead',
        'limit': 25,
        'offset': 5,
      });
    });

    test('restore dispatches per entity type to exact paths', () async {
      final adapter = _CaptureAdapter();
      final repo = _repo(adapter);
      for (final type in TrashEntityType.known) {
        final result = await repo.restoreTrashItem(
          _trashItem(type, '$type-1', 'Label'),
        );
        expect(result.isOk, isTrue, reason: type);
      }
      expect(adapter.calls.map((c) => (c.$1, c.$2)).toList(), [
        ('POST', '/api/v1/leads/lead-1/restore'),
        ('POST', '/api/v1/accounts/account-1/restore'),
        ('POST', '/api/v1/contacts/contact-1/restore'),
        ('POST', '/api/v1/tasks/task-1/restore'),
      ]);
    });

    test('unknown trash type never guesses an endpoint', () async {
      final adapter = _CaptureAdapter();
      final result = await _repo(adapter)
          .restoreTrashItem(_trashItem('invoice', 'inv-1', 'Invoice'));
      expect(result.isOk, isFalse);
      expect(adapter.calls, isEmpty);
    });

    test('expired restore window surfaces the server error verbatim', () async {
      final adapter = _CaptureAdapter()
        ..responses.add((
          409,
          jsonEncode({
            'error': {
              'code': 'restore_window_expired',
              'message': 'The restore window for this record has expired.',
            },
          }),
        ));
      final result = await _repo(adapter)
          .restoreTrashItem(_trashItem('lead', 'lead-1', 'Bakery'));
      expect(
        result.failureOrNull?.message,
        'The restore window for this record has expired.',
      );
    });
  });

  group('widget gating', () {
    testWidgets('no operations permissions: no tab, no fetch', (tester) async {
      final fake = FakeOperationsRepository()
        ..taskItems = [_task()]
        ..trashItems = [_trashItem('lead', 'lead-1', 'Bakery One')];
      await tester.pumpWidget(_harness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('No operations access'), findsOneWidget);
      expect(find.text('Trash'), findsNothing);
      expect(fake.trashCalls, 0);
      expect(fake.taskDetailCalls, 0);
    });

    testWidgets('TrashTab without trash.view fetches nothing', (tester) async {
      final fake = FakeOperationsRepository()
        ..trashItems = [_trashItem('lead', 'lead-1', 'Bakery One')];
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            operationsRepositoryProvider.overrideWithValue(fake),
            capabilitiesProvider.overrideWithValue(
              _caps(const ['leads.delete']),
            ),
          ],
          child: MaterialApp(
            theme: LtTheme.dark(),
            home: const Scaffold(body: TrashTab()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No trash access'), findsOneWidget);
      expect(fake.trashCalls, 0);
    });

    testWidgets('task detail without tasks.view fetches nothing', (
      tester,
    ) async {
      final fake = FakeOperationsRepository()..taskItems = [_task()];
      await tester.pumpWidget(
        _harness(fake, const [], initial: '/crm/operations/tasks/task-1'),
      );
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(fake.taskDetailCalls, 0);
    });

    testWidgets('view-only task session: detail, no mutation controls', (
      tester,
    ) async {
      final fake = FakeOperationsRepository()..taskItems = [_task()];
      await tester.pumpWidget(
        _harness(fake, const [
          'tasks.view',
        ], initial: '/crm/operations/tasks/task-1'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Call the bakery'), findsWidgets);
      expect(find.text('Ask about catering'), findsOneWidget);
      expect(find.text('Edit task'), findsNothing);
      expect(find.text('Move to trash'), findsNothing);
      expect(fake.taskDetailCalls, 1);
    });
  });

  group('widget flows', () {
    testWidgets('edit sends only the changed title', (tester) async {
      final fake = FakeOperationsRepository()..taskItems = [_task()];
      await tester.pumpWidget(
        _harness(fake, const [
          'tasks.view',
          'tasks.update',
        ], initial: '/crm/operations/tasks/task-1'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit task'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Call the bakery'),
        'Call the cafe',
      );
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(fake.taskUpdates, hasLength(1));
      expect(fake.taskUpdates.single.$1, 'task-1');
      expect(fake.taskUpdates.single.$2, {'title': 'Call the cafe'});
      expect(find.text('Task updated.'), findsOneWidget);
    });

    testWidgets('move to trash confirms and shows restore deadline', (
      tester,
    ) async {
      final fake = FakeOperationsRepository()..taskItems = [_task()];
      await tester.pumpWidget(
        _harness(fake, const ['tasks.view', 'tasks.delete', 'trash.view']),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Call the bakery'));
      await tester.pumpAndSettle();
      expect(find.text('Task details'), findsOneWidget);
      await tester.tap(find.text('Move to trash'));
      await tester.pumpAndSettle();
      // Confirm dialog (second 'Move to trash' is the confirm button).
      await tester.tap(find.text('Move to trash').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(fake.taskDeletes, ['task-1']);
      expect(find.textContaining('Restore until'), findsOneWidget);
    });

    testWidgets('deep-linked delete navigates to Operations', (tester) async {
      final fake = FakeOperationsRepository()..taskItems = [_task()];
      await tester.pumpWidget(
        _harness(fake, const [
          'tasks.view',
          'tasks.delete',
          'trash.view',
        ], initial: '/crm/operations/tasks/task-1'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to trash'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to trash').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(fake.taskDeletes, ['task-1']);
      expect(find.text('Task details'), findsNothing);
      expect(find.text('Operations'), findsWidgets);
    });

    testWidgets('trash: restore only with entity delete perm, filter works', (
      tester,
    ) async {
      final fake = FakeOperationsRepository()
        ..trashItems = [
          _trashItem('lead', 'lead-1', 'Bakery One'),
          _trashItem('account', 'acc-1', 'Bakery Group'),
          _trashItem('task', 'task-9', 'Old follow-up'),
        ];
      await tester.pumpWidget(
        _harness(fake, const ['trash.view', 'leads.delete']),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bakery One'), findsOneWidget);
      expect(find.text('Bakery Group'), findsOneWidget);
      expect(find.textContaining('30 day(s)'), findsOneWidget);
      // Only the lead can be restored by this session.
      expect(find.text('Restore'), findsOneWidget);

      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      expect(find.text('Old follow-up'), findsOneWidget);
      expect(find.text('Bakery One'), findsNothing);
      expect(find.text('Restore'), findsNothing);

      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(fake.trashRestores.map((i) => i.id), ['lead-1']);
      expect(find.text('Bakery One'), findsNothing);
      expect(find.textContaining('restored'), findsOneWidget);
    });

    testWidgets('trash: expired item offers no restore', (tester) async {
      final fake = FakeOperationsRepository()
        ..trashItems = [
          _trashItem('lead', 'lead-1', 'Bakery One', expired: true),
        ];
      await tester.pumpWidget(
        _harness(fake, const ['trash.view', 'leads.delete']),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Restore window expired'), findsOneWidget);
      expect(find.text('Restore'), findsNothing);
    });

    testWidgets('trash: load more pages through the server list', (
      tester,
    ) async {
      final fake = FakeOperationsRepository()
        ..fakePageSize = 2
        ..trashItems = [
          _trashItem('lead', 'lead-1', 'Bakery One'),
          _trashItem('lead', 'lead-2', 'Bakery Two'),
          _trashItem('lead', 'lead-3', 'Bakery Three'),
        ];
      await tester.pumpWidget(_harness(fake, const ['trash.view']));
      await tester.pumpAndSettle();
      expect(find.text('Bakery Three'), findsNothing);
      await tester.tap(find.textContaining('Load more'));
      await tester.pumpAndSettle();
      expect(find.text('Bakery Three'), findsOneWidget);
    });

    testWidgets('trash: empty state is honest', (tester) async {
      final fake = FakeOperationsRepository();
      await tester.pumpWidget(_harness(fake, const ['trash.view']));
      await tester.pumpAndSettle();
      expect(find.text('Trash is empty'), findsOneWidget);
    });

    testWidgets('trash: error state surfaces the failure', (tester) async {
      final failing = FakeOperationsRepository()
        ..trashFailure = const ServerFailure('Trash is unavailable.');
      await tester.pumpWidget(_harness(failing, const ['trash.view']));
      await tester.pumpAndSettle();
      expect(find.textContaining('Trash is unavailable.'), findsOneWidget);
    });

    testWidgets('restore failure surfaces verbatim', (tester) async {
      final fake = FakeOperationsRepository()
        ..trashItems = [_trashItem('lead', 'lead-1', 'Bakery One')]
        ..restoreFailure = const ValidationFailure(
          'The restore window for this record has expired.',
        );
      await tester.pumpWidget(
        _harness(fake, const ['trash.view', 'leads.delete']),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.text('The restore window for this record has expired.'),
        findsOneWidget,
      );
      expect(find.text('Bakery One'), findsOneWidget);
    });
  });
}
