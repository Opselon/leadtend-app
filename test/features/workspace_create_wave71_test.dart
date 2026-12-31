// Wave 71: POST /api/v1/workspaces (workspace.create).
// Payload tests prove the slug is omitted when blank (server
// derives it), sent trimmed when given, the membership DTO is
// parsed, and a taken-slug 409 surfaces verbatim. Widget tests
// prove a customer (denied workspace.create server-side) sees no
// create control and triggers no create call, staff with a single
// workspace can create one, the list refreshes only after server
// confirmation, and switching stays an explicit choice.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:leadtend_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';
import 'package:leadtend_app/features/settings/domain/repositories/settings_repository.dart';
import 'package:leadtend_app/features/settings/presentation/pages/settings_page.dart';
import 'package:material_ui/material_ui.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  int statusCode = 201;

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

AuthRepositoryImpl _repo(_CaptureAdapter adapter) =>
    AuthRepositoryImpl(AuthRemoteDataSource(_api(adapter)));

const _membership = {
  'workspace': {'id': 'w2', 'name': 'Acme Dental', 'slug': 'acme-dental'},
  'role': 'owner',
};

final class _FakeAuth implements AuthRepository {
  List<Workspace> items = const [
    Workspace(id: 'w1', name: 'Main', slug: 'main'),
  ];
  int workspacesCalls = 0;
  final List<({String name, String? slug})> createCalls = [];
  final List<String> switchCalls = [];
  Failure? createFailure;
  Completer<void>? createGate;

  @override
  Future<Result<Session>> currentSession() async =>
      Ok(_session(const [Perm.workspaceCreate]));

  @override
  Future<Result<List<Workspace>>> workspaces() async {
    workspacesCalls++;
    return Ok(List.of(items));
  }

  @override
  Future<Result<Workspace>> createWorkspace({
    required String name,
    String? slug,
  }) async {
    createCalls.add((name: name, slug: slug));
    await createGate?.future;
    final failure = createFailure;
    if (failure != null) return Err(failure);
    final created = Workspace(
      id: 'w2',
      name: name,
      slug: slug ?? 'acme-dental',
    );
    items = [...items, created];
    return Ok(created);
  }

  @override
  Future<Result<Session>> switchWorkspace(String workspaceId) async {
    switchCalls.add(workspaceId);
    return Ok(_session(const [Perm.workspaceCreate], workspaceId: workspaceId));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakeSettings implements SettingsRepository {
  AppSettings saved = const AppSettings(loaded: true);
  @override
  Future<AppSettings> load() async => saved;
  @override
  Future<void> save(AppSettings settings) async => saved = settings;
}

final class _NoopCache implements OfflineCache {
  @override
  Future<Cached<JsonMap>?> read(
    CacheScope scope,
    String key, {
    required Duration maxAge,
  }) async => null;
  @override
  Future<void> write(CacheScope scope, String key, JsonMap payload) async {}
  @override
  Future<void> clearScope(CacheScope scope) async {}
  @override
  Future<void> clearAccountScopes() async {}
  @override
  Future<void> clearOtherAccountScopes(CacheScope keep) async {}
}

Session _session(List<String> permissions, {String workspaceId = 'w1'}) {
  final roleKey = permissions.contains(Perm.workspaceCreate)
      ? 'owner'
      : 'customer';
  return Session(
    user: const AppUser(
      id: 'u1',
      email: 'user@example.com',
      displayName: 'Test User',
    ),
    workspace: Workspace(id: workspaceId, name: 'Main', slug: 'main'),
    role: roleKey,
    roleKey: roleKey,
    roleName: roleKey,
    capabilities: Capabilities(
      roleKey: roleKey,
      roleName: roleKey,
      permissions: [
        for (final key in permissions)
          GrantedPermission(key: key, scope: 'all'),
      ],
    ),
  );
}

Future<void> _pumpSettings(
  WidgetTester tester,
  _FakeAuth auth,
  List<String> permissions,
) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        sessionProvider.overrideWithValue(_session(permissions)),
        settingsRepositoryProvider.overrideWithValue(_FakeSettings()),
        offlineCacheProvider.overrideWithValue(_NoopCache()),
      ],
      child: MaterialApp(
        theme: LtTheme.dark(),
        home: const Scaffold(body: SettingsPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contract', () {
    test('blank slug is omitted so the server derives it', () async {
      final adapter = _CaptureAdapter()..responseBody = _membership;
      final result = await _repo(adapter)
          .createWorkspace(name: '  Acme Dental  ', slug: '   ');
      expect(result.valueOrNull?.id, 'w2');
      expect(result.valueOrNull?.slug, 'acme-dental');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/workspaces',
      );
      expect(adapter.calls.single.$3, {'name': 'Acme Dental'});
    });

    test('explicit slug is sent trimmed', () async {
      final adapter = _CaptureAdapter()..responseBody = _membership;
      await _repo(adapter)
          .createWorkspace(name: 'Acme Dental', slug: ' acme-dental ');
      expect(adapter.calls.single.$3, {
        'name': 'Acme Dental',
        'slug': 'acme-dental',
      });
    });

    test('taken slug 409 surfaces verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 409
        ..responseBody = {
          'error': {'code': 'conflict', 'message': 'slug already taken'},
        };
      final result = await _repo(adapter)
          .createWorkspace(name: 'Acme', slug: 'acme');
      expect(result.failureOrNull?.message, 'slug already taken');
    });
  });

  group('settings UI gating', () {
    testWidgets('customer sees no create control, no create call', (
      tester,
    ) async {
      final auth = _FakeAuth();
      await _pumpSettings(tester, auth, const [Perm.ordersView]);
      expect(find.text('Create workspace'), findsNothing);
      expect(auth.createCalls, isEmpty);
      // Only the pre-existing workspace-list fetch ran.
      expect(auth.workspacesCalls, 1);
    });

    testWidgets('staff creates with derived slug, stays, list refreshes', (
      tester,
    ) async {
      final auth = _FakeAuth();
      await _pumpSettings(tester, auth, const [Perm.workspaceCreate]);
      final createButton = find.widgetWithText(
        OutlinedButton,
        'Create workspace',
      );
      expect(createButton, findsOneWidget);
      await tester.ensureVisible(createButton);
      await tester.tap(createButton);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Acme Dental');
      await tester.tap(find.widgetWithText(FilledButton, 'Create workspace'));
      await tester.pumpAndSettle();
      expect(auth.createCalls, [(name: 'Acme Dental', slug: null)]);
      expect(find.text('Workspace created'), findsOneWidget);
      expect(auth.switchCalls, isEmpty);
      await tester.tap(find.widgetWithText(TextButton, 'Stay'));
      await tester.pumpAndSettle();
      expect(auth.switchCalls, isEmpty);
      // Refreshed after server confirmation: now two workspaces,
      // so the switcher dropdown is present.
      expect(auth.workspacesCalls, greaterThanOrEqualTo(2));
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    });

    testWidgets('taken slug error verbatim in dialog, fix then switch', (
      tester,
    ) async {
      final auth = _FakeAuth()
        ..createFailure = const ValidationFailure('slug already taken');
      await _pumpSettings(tester, auth, const [Perm.workspaceCreate]);
      final createButton = find.widgetWithText(
        OutlinedButton,
        'Create workspace',
      );
      await tester.ensureVisible(createButton);
      await tester.tap(createButton);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'Acme');
      await tester.enterText(find.byType(TextFormField).at(1), 'acme');
      await tester.tap(find.widgetWithText(FilledButton, 'Create workspace'));
      await tester.pumpAndSettle();
      expect(find.text('slug already taken'), findsOneWidget);
      // Dialog stayed open; fix the slug and retry.
      auth.createFailure = null;
      await tester.enterText(find.byType(TextFormField).at(1), 'acme-2');
      await tester.tap(find.widgetWithText(FilledButton, 'Create workspace'));
      await tester.pumpAndSettle();
      expect(find.text('Workspace created'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Switch now'));
      await tester.pumpAndSettle();
      expect(auth.switchCalls, ['w2']);
      expect(find.textContaining('Switched to'), findsOneWidget);
    });

    testWidgets('back cannot dismiss dialog while create is pending', (
      tester,
    ) async {
      final auth = _FakeAuth()..createGate = Completer<void>();
      await _pumpSettings(tester, auth, const [Perm.workspaceCreate]);
      final createButton = find.widgetWithText(
        OutlinedButton,
        'Create workspace',
      );
      await tester.ensureVisible(createButton);
      await tester.tap(createButton);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Acme Dental');
      await tester.tap(find.widgetWithText(FilledButton, 'Create workspace'));
      await tester.pump();
      expect(auth.createCalls, hasLength(1));
      // System Back while the POST is pending: dialog must stay,
      // otherwise a successful creation would be discarded.
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Workspace created'), findsNothing);
      auth.createGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Workspace created'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Stay'));
      await tester.pumpAndSettle();
    });

    testWidgets('invalid slug is blocked locally, zero create calls', (
      tester,
    ) async {
      final auth = _FakeAuth();
      await _pumpSettings(tester, auth, const [Perm.workspaceCreate]);
      final createButton = find.widgetWithText(
        OutlinedButton,
        'Create workspace',
      );
      await tester.ensureVisible(createButton);
      await tester.tap(createButton);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'Acme');
      await tester.enterText(find.byType(TextFormField).at(1), 'Bad_Slug');
      await tester.tap(find.widgetWithText(FilledButton, 'Create workspace'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Slug must be 2-64 characters'),
        findsOneWidget,
      );
      expect(auth.createCalls, isEmpty);
    });
  });
}
