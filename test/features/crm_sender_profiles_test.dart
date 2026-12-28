// Wave 34: sender profiles (4 backend operations).
// Payload-contract tests capture the exact method/path/body
// the real repository emits; widget tests prove the page
// fetches nothing without sender_profiles.view, write
// actions render only with sender_profiles.manage, the
// create/edit/delete flows refresh only after server
// confirmation, server errors are verbatim, and stale
// responses are discarded after a workspace switch.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_sender_profiles/data/datasources/sender_profiles_remote_datasource.dart';
import 'package:leadtend_app/features/crm_sender_profiles/data/models/sender_profile_models.dart';
import 'package:leadtend_app/features/crm_sender_profiles/data/repositories/sender_profiles_repository_impl.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/repositories/sender_profiles_repository.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/usecases/sender_profile_usecases.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/controllers/sender_profiles_controller.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/pages/sender_profiles_page.dart';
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

SenderProfilesRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return SenderProfilesRepositoryImpl(
    SenderProfilesRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _profileJson = <String, Object?>{
  'id': 'sp-1',
  'workspace_id': 'ws-1',
  'channel': 'whatsapp',
  'display_name': 'LeadTend Support',
  'handle_or_address': '+1 555 010 2030',
  'profile_url': null,
  'signature': null,
  'is_default': true,
  'is_active': true,
  'created_by': 'user-1',
  'created_at': '2026-12-27T10:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
};

/// In-memory stand-in for the backend contract (test fixture
/// only): server-side channel filter, full-replace update,
/// active default clears the channel's previous default,
/// delete by id.
final class _FakeRepository implements SenderProfilesRepository {
  _FakeRepository([List<SenderProfile>? seed]) : profiles = [...?seed];

  final List<SenderProfile> profiles;
  int listFetches = 0;
  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  String? lastChannel;
  SenderProfileInput? lastCreate;
  String? lastUpdateId;
  SenderProfileInput? lastUpdate;
  String? lastDeleteId;
  Failure? listFailure;
  Failure? createFailure;
  Failure? updateFailure;
  Failure? deleteFailure;
  Completer<void>? firstListGate;
  List<SenderProfile>? firstListResult;
  Completer<void>? createGate;
  var _seq = 100;

  SenderProfile _saved(String id, SenderProfileInput input) => SenderProfile(
    id: id,
    workspaceId: 'ws-1',
    channel: input.channel,
    displayName: input.displayName.trim(),
    handleOrAddress: input.handleOrAddress.trim(),
    profileUrl: (input.profileUrl?.trim().isEmpty ?? true)
        ? null
        : input.profileUrl!.trim(),
    signature: (input.signature?.trim().isEmpty ?? true)
        ? null
        : input.signature!.trim(),
    isDefault: input.isDefault,
    isActive: input.isActive,
    createdBy: 'user-1',
    createdAt: DateTime.utc(2026, 12, 28, 12),
    updatedAt: DateTime.utc(2026, 12, 28, 12),
  );

  void _clearOtherDefaults(SenderProfile saved) {
    if (!saved.isDefault || !saved.isActive) return;
    for (var i = 0; i < profiles.length; i++) {
      final other = profiles[i];
      if (other.id != saved.id &&
          other.channel == saved.channel &&
          other.isDefault) {
        profiles[i] = SenderProfile(
          id: other.id,
          workspaceId: other.workspaceId,
          channel: other.channel,
          displayName: other.displayName,
          handleOrAddress: other.handleOrAddress,
          profileUrl: other.profileUrl,
          signature: other.signature,
          isDefault: false,
          isActive: other.isActive,
          createdBy: other.createdBy,
          createdAt: other.createdAt,
          updatedAt: other.updatedAt,
        );
      }
    }
  }

  @override
  Future<Result<List<SenderProfile>>> list({String? channel}) async {
    listFetches++;
    lastChannel = channel;
    if (listFetches == 1 && firstListGate != null) {
      await firstListGate!.future;
      return Ok(firstListResult ?? const []);
    }
    if (listFailure != null) {
      final failure = listFailure!;
      listFailure = null;
      return Err(failure);
    }
    return Ok([
      for (final profile in profiles)
        if (channel == null || profile.channel == channel) profile,
    ]);
  }

  @override
  Future<Result<SenderProfile>> create(SenderProfileInput input) async {
    createCalls++;
    lastCreate = input;
    if (createGate != null) await createGate!.future;
    if (createFailure != null) return Err(createFailure!);
    final saved = _saved('sp-${++_seq}', input);
    _clearOtherDefaults(saved);
    profiles.add(saved);
    return Ok(saved);
  }

  @override
  Future<Result<SenderProfile>> update(
    String id,
    SenderProfileInput input,
  ) async {
    updateCalls++;
    lastUpdateId = id;
    lastUpdate = input;
    if (updateFailure != null) return Err(updateFailure!);
    final index = profiles.indexWhere((p) => p.id == id);
    if (index < 0) {
      return const Err(ServerFailure('profile not found', statusCode: 404));
    }
    final saved = _saved(id, input);
    _clearOtherDefaults(saved);
    profiles[index] = saved;
    return Ok(saved);
  }

  @override
  Future<Result<void>> delete(String id) async {
    deleteCalls++;
    lastDeleteId = id;
    if (deleteFailure != null) return Err(deleteFailure!);
    profiles.removeWhere((p) => p.id == id);
    return const Ok(null);
  }
}

SenderProfile _profile({
  String id = 'sp-1',
  String channel = 'whatsapp',
  String displayName = 'LeadTend Support',
  String handle = '+1 555 010 2030',
  String? profileUrl,
  String? signature,
  bool isDefault = true,
  bool isActive = true,
}) => SenderProfile(
  id: id,
  workspaceId: 'ws-1',
  channel: channel,
  displayName: displayName,
  handleOrAddress: handle,
  profileUrl: profileUrl,
  signature: signature,
  isDefault: isDefault,
  isActive: isActive,
  createdBy: 'user-1',
  createdAt: DateTime.utc(2026, 12, 27, 10),
  updatedAt: DateTime.utc(2026, 12, 28, 10),
);

Widget _harness(_FakeRepository repo, {required List<String> permissions}) {
  final router = GoRouter(
    initialLocation: '/crm/sender-profiles',
    routes: [
      GoRoute(
        path: '/crm/sender-profiles',
        builder: (_, _) => const Scaffold(body: SenderProfilesPage()),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      senderProfilesRepositoryProvider.overrideWithValue(repo),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            for (final key in permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

Finder _dialogField(int index) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
    .at(index);

Future<void> _pickChannel(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(DropdownButtonFormField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('list GETs the endpoint and parses {items}', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_profileJson],
        };
      final result = await _repo(adapter).list();
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/sender-profiles',
      );
      final profiles = result.fold(
        (v) => v,
        (f) => throw StateError(f.message),
      );
      expect(profiles.single.displayName, 'LeadTend Support');
      expect(profiles.single.isDefault, isTrue);
      expect(profiles.single.signature, isNull);
    });

    test('list channel filter is a server-side query param', () async {
      final adapter = _CaptureAdapter()..responseBody = {'items': <Object?>[]};
      await _repo(adapter).list(channel: 'email');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/sender-profiles?channel=email',
      );
    });

    test(
      'create POSTs exact keys, flags always sent, nulls explicit',
      () async {
        final adapter = _CaptureAdapter()..responseBody = _profileJson;
        final result = await _repo(adapter).create(
          const SenderProfileInput(
            channel: 'whatsapp',
            displayName: '  LeadTend Support ',
            handleOrAddress: ' +1 555 010 2030 ',
            profileUrl: '   ',
            signature: '  ',
          ),
        );
        expect(result.isOk, isTrue);
        expect(adapter.calls.single.$1, 'POST');
        expect(
          adapter.calls.single.$2,
          'https://api.example.test/api/v1/sender-profiles',
        );
        final body = adapter.calls.single.$3 as Map;
        expect(body.keys.toSet(), {
          'channel',
          'display_name',
          'handle_or_address',
          'profile_url',
          'signature',
          'is_default',
          'is_active',
        });
        expect(body, {
          'channel': 'whatsapp',
          'display_name': 'LeadTend Support',
          'handle_or_address': '+1 555 010 2030',
          'profile_url': null,
          'signature': null,
          // Omitted in the input: still sent explicitly so the
          // full replace never hits the server defaults.
          'is_default': false,
          'is_active': true,
        });
      },
    );

    test('update PATCHes the id path with trimmed optionals', () async {
      final adapter = _CaptureAdapter()..responseBody = _profileJson;
      final result = await _repo(adapter).update(
        'sp-1',
        const SenderProfileInput(
          channel: 'email',
          displayName: 'LeadTend',
          handleOrAddress: 'hello@example.com',
          profileUrl: '  https://example.com/about ',
          signature: '  — LeadTend team ',
          isDefault: true,
          isActive: false,
        ),
      );
      expect(result.isOk, isTrue);
      expect(adapter.calls.single.$1, 'PATCH');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/sender-profiles/sp-1',
      );
      final body = adapter.calls.single.$3 as Map;
      expect(body['profile_url'], 'https://example.com/about');
      expect(body['signature'], '— LeadTend team');
      expect(body['is_default'], isTrue);
      expect(body['is_active'], isFalse);
    });

    test('delete DELETEs the id path and accepts 204', () async {
      final adapter = _CaptureAdapter()..statusCode = 204;
      final result = await _repo(adapter).delete('sp-1');
      expect(result.isOk, isTrue);
      expect(adapter.calls.single.$1, 'DELETE');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/sender-profiles/sp-1',
      );
    });

    test('models tolerate missing optional fields', () {
      final profile = SenderProfileModels.profile(const {
        'id': 'sp-2',
        'channel': 'email',
      });
      expect(profile.displayName, '');
      expect(profile.profileUrl, isNull);
      expect(profile.isDefault, isFalse);
      expect(profile.isActive, isFalse);
      expect(SenderProfileModels.list(const {}), isEmpty);
    });
  });

  group('validation, labels and filtering mirror the contract', () {
    test('channel and per-channel handle rules match the backend', () {
      SenderProfileInput input(String channel, String handle) =>
          SenderProfileInput(
            channel: channel,
            displayName: 'LeadTend',
            handleOrAddress: handle,
          );
      expect(
        validateSenderProfileInput(input('telegram', '@leadtend')),
        'unknown sender channel: telegram',
      );
      expect(
        validateSenderProfileInput(
          const SenderProfileInput(
            channel: 'email',
            displayName: ' ',
            handleOrAddress: 'hello@example.com',
          ),
        ),
        'display_name must not be empty',
      );
      expect(
        validateSenderProfileInput(input('email', ' ')),
        'handle_or_address must not be empty',
      );
      expect(
        validateSenderProfileInput(input('email', 'hello@example')),
        'email sender identity must be an email address',
      );
      expect(validateSenderProfileInput(input('email', 'a@b.co')), isNull);
      expect(
        validateSenderProfileInput(input('instagram', 'lead tend')),
        'instagram handle must not contain spaces',
      );
      expect(
        validateSenderProfileInput(input('whatsapp', '+1 555')),
        'whatsapp sender identity must be a phone number',
      );
      expect(
        validateSenderProfileInput(input('whatsapp', '+1 555 010 2030')),
        isNull,
      );
    });

    test('channel labels: known proper, unknown verbatim', () {
      expect(senderChannelLabel('whatsapp'), 'WhatsApp');
      expect(senderChannelLabel('instagram'), 'Instagram');
      expect(senderChannelLabel('email'), 'Email');
      expect(senderChannelLabel('telegram'), 'telegram');
    });

    test('search matches name/handle/channel label/signature', () {
      final profiles = [
        _profile(),
        _profile(
          id: 'sp-2',
          channel: 'email',
          displayName: 'LeadTend News',
          handle: 'news@example.com',
          signature: 'Weekly digest',
          isDefault: false,
        ),
      ];
      expect(filterSenderProfiles(profiles, query: 'news@example'), [
        profiles.last,
      ]);
      expect(filterSenderProfiles(profiles, query: 'whatsapp'), [
        profiles.first,
      ]);
      expect(filterSenderProfiles(profiles, query: 'digest'), [profiles.last]);
      expect(filterSenderProfiles(profiles, query: 'support'), [
        profiles.first,
      ]);
    });

    test('capabilities gate access and shell destination', () {
      Capabilities caps(List<String> keys) => Capabilities(
        roleKey: 'staff',
        roleName: 'Staff',
        permissions: [
          for (final key in keys) GrantedPermission(key: key, scope: 'all'),
        ],
      );
      expect(caps(const []).hasSenderProfilesAccess, isFalse);
      expect(
        caps(const [Perm.senderProfilesView]).hasSenderProfilesAccess,
        isTrue,
      );
      expect(
        caps(const [Perm.senderProfilesManage]).hasSenderProfilesAccess,
        isTrue,
      );
      expect(
        destinationsFor(caps(const [Perm.senderProfilesView]))
            .map((d) => d.path),
        contains('/crm/sender-profiles'),
      );
      expect(
        destinationsFor(caps(const [])).map((d) => d.path),
        isNot(contains('/crm/sender-profiles')),
      );
    });
  });

  testWidgets('no keys (customer): no-access, fetches nothing', (tester) async {
    final repo = _FakeRepository([_profile()]);
    await tester.pumpWidget(_harness(repo, permissions: const []));
    await tester.pumpAndSettle();
    expect(find.text('No access'), findsOneWidget);
    expect(repo.listFetches, 0);
    expect(repo.createCalls, 0);
    expect(repo.updateCalls, 0);
    expect(repo.deleteCalls, 0);
  });

  testWidgets('manage without view: notice, no list fetch, can create', (
    tester,
  ) async {
    final repo = _FakeRepository([_profile()]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.senderProfilesManage]),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot view them'), findsOneWidget);
    expect(repo.listFetches, 0);

    await tester.tap(find.widgetWithText(FilledButton, 'New sender profile'));
    await tester.pumpAndSettle();
    expect(find.textContaining('never enter a password'), findsOneWidget);
    await tester.enterText(_dialogField(0), 'LeadTend Sales');
    await tester.enterText(_dialogField(1), '+1 555 010 9999');
    await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
    await tester.pumpAndSettle();
    expect(repo.createCalls, 1);
    expect(repo.lastCreate!.channel, 'whatsapp');
    expect(repo.lastCreate!.displayName, 'LeadTend Sales');
    // Creating must not trigger a list fetch without view.
    expect(repo.listFetches, 0);
    expect(
      find.textContaining('Created sender profile "LeadTend Sales"'),
      findsOneWidget,
    );
  });

  testWidgets('view-only: read-only cards, channel filter, search', (
    tester,
  ) async {
    final repo = _FakeRepository([
      _profile(signature: '— Support team'),
      _profile(
        id: 'sp-2',
        channel: 'email',
        displayName: 'LeadTend News',
        handle: 'news@example.com',
        isDefault: false,
        isActive: false,
      ),
    ]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.senderProfilesView]),
    );
    await tester.pumpAndSettle();
    expect(repo.listFetches, 1);
    expect(repo.lastChannel, isNull);
    expect(find.text('LeadTend Support'), findsOneWidget);
    expect(find.text('LeadTend News'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);
    expect(find.text('— Support team'), findsOneWidget);
    expect(find.text('No signature'), findsOneWidget);
    expect(
      find.textContaining('cannot create, edit or delete'),
      findsOneWidget,
    );
    expect(find.text('New sender profile'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    // Channel filter goes to the server.
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Email'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Email'));
    await tester.pumpAndSettle();
    expect(repo.listFetches, 2);
    expect(repo.lastChannel, 'email');
    expect(find.text('LeadTend Support'), findsNothing);
    expect(find.text('LeadTend News'), findsOneWidget);

    await tester.ensureVisible(find.byType(TextField).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'support');
    await tester.pumpAndSettle();
    expect(find.text('LeadTend News'), findsNothing);
    expect(
      find.textContaining('No loaded sender profiles match'),
      findsOneWidget,
    );
    expect(repo.createCalls, 0);
    expect(repo.deleteCalls, 0);
  });

  testWidgets('create flow: validation, channel picker, refresh', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeRepository();
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.senderProfilesView, Perm.senderProfilesManage],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No sender profiles yet'), findsOneWidget);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'New sender profile').first,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, 'New sender profile').first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('display_name must not be empty'), findsOneWidget);
    expect(repo.createCalls, 0);

    await _pickChannel(tester, 'Email');
    await tester.enterText(_dialogField(0), 'LeadTend');
    await tester.enterText(_dialogField(1), 'not-an-email');
    await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
    await tester.pumpAndSettle();
    expect(
      find.text('email sender identity must be an email address'),
      findsOneWidget,
    );
    expect(repo.createCalls, 0);

    await tester.enterText(_dialogField(1), 'hello@example.com');
    await tester.enterText(_dialogField(3), '— LeadTend team');
    await tester.ensureVisible(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Save profile'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
    await tester.pumpAndSettle();
    expect(repo.createCalls, 1);
    expect(repo.lastCreate!.channel, 'email');
    expect(repo.lastCreate!.isDefault, isTrue);
    expect(repo.lastCreate!.isActive, isTrue);
    // List reloads after the server confirms the create.
    expect(repo.listFetches, 2);
    expect(find.text('LeadTend'), findsOneWidget);
    expect(find.text('hello@example.com'), findsOneWidget);
    expect(find.text('— LeadTend team'), findsOneWidget);
  });

  testWidgets('edit prefills every field, full replace clears optionals', (
    tester,
  ) async {
    final repo = _FakeRepository([
      _profile(
        profileUrl: 'https://example.com/support',
        signature: '— Support team',
      ),
    ]);
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.senderProfilesView, Perm.senderProfilesManage],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit sender profile'), findsOneWidget);
    expect(
      find.textContaining('Saving replaces the whole profile'),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(_dialogField(0)).controller!.text,
      'LeadTend Support',
    );
    expect(
      tester.widget<TextField>(_dialogField(2)).controller!.text,
      'https://example.com/support',
    );
    expect(
      tester.widget<TextField>(_dialogField(3)).controller!.text,
      '— Support team',
    );
    // Clearing the optionals overwrites the stored profile.
    await tester.enterText(_dialogField(2), '');
    await tester.enterText(_dialogField(3), '');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Save profile'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
    await tester.pumpAndSettle();
    expect(repo.updateCalls, 1);
    expect(repo.lastUpdateId, 'sp-1');
    expect(repo.profiles.single.profileUrl, isNull);
    expect(repo.profiles.single.signature, isNull);
    // Flags were prefilled and re-sent, not reset by defaults.
    expect(repo.lastUpdate!.isDefault, isTrue);
    expect(repo.lastUpdate!.isActive, isTrue);
    expect(find.text('No signature'), findsOneWidget);
    expect(repo.listFetches, 2);
  });

  testWidgets('delete confirm removes only after server confirms', (
    tester,
  ) async {
    final repo = _FakeRepository([_profile()]);
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.senderProfilesView, Perm.senderProfilesManage],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete sender profile?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls, 1);
    expect(repo.lastDeleteId, 'sp-1');
    expect(repo.listFetches, 2);
    expect(find.text('LeadTend Support'), findsNothing);
    expect(find.text('No sender profiles yet'), findsOneWidget);
  });

  testWidgets('server errors verbatim: create and delete keep dialogs', (
    tester,
  ) async {
    final repo = _FakeRepository([_profile()])
      ..createFailure = const ServerFailure(
        'handle already exists for this channel',
        statusCode: 409,
      )
      ..deleteFailure = const ServerFailure(
        'profile is used by a queued outreach item',
        statusCode: 409,
      );
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.senderProfilesView, Perm.senderProfilesManage],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'New sender profile'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Duplicate');
    await tester.enterText(_dialogField(1), '+1 555 010 2030');
    await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('handle already exists for this channel'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    // No refresh after a failed write.
    expect(repo.listFetches, 1);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(
      find.text('profile is used by a queued outreach item'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(repo.listFetches, 1);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('LeadTend Support'), findsOneWidget);
  });

  testWidgets('list error shown verbatim with retry', (tester) async {
    final repo = _FakeRepository([_profile()])
      ..listFailure = const ServerFailure(
        'sender profiles are temporarily unavailable',
        statusCode: 500,
      );
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.senderProfilesView]),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('sender profiles are temporarily unavailable'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('LeadTend Support'), findsOneWidget);
    expect(repo.listFetches, 2);
  });

  test('stale list response discarded after workspace switch', () async {
    final repo =
        _FakeRepository([_profile(id: 'sp-ws2', displayName: 'Workspace Two')])
          ..firstListGate = Completer<void>()
          ..firstListResult = [_profile(displayName: 'Workspace One')];
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(_session('ws-1')),
    );
    final container = ProviderContainer(
      overrides: [
        senderProfilesRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(senderProfilesProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    expect(repo.listFetches, 1);

    container.read(sessionState.notifier).set(_session('ws-2'));
    expect(container.read(senderProfilesProvider).profiles, isEmpty);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(senderProfilesProvider).profiles.single.displayName,
      'Workspace Two',
    );

    repo.firstListGate!.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(senderProfilesProvider).profiles.single.displayName,
      'Workspace Two',
    );
  });

  test('stale write after workspace switch does not refresh', () async {
    final repo = _FakeRepository([_profile()])..createGate = Completer<void>();
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(_session('ws-1')),
    );
    final container = ProviderContainer(
      overrides: [
        senderProfilesRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(senderProfilesProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(repo.listFetches, 1);

    final pending = container
        .read(senderProfilesProvider.notifier)
        .create(
          const SenderProfileInput(
            channel: 'email',
            displayName: 'LeadTend',
            handleOrAddress: 'hello@example.com',
          ),
        );
    container.read(sessionState.notifier).set(_session('ws-2'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    // The switch itself reloads once for the new workspace.
    expect(repo.listFetches, 2);

    repo.createGate!.complete();
    final result = await pending;
    expect(result.isOk, isTrue);
    await Future<void>.delayed(Duration.zero);
    // The stale write continuation must not refresh again.
    expect(repo.listFetches, 2);
  });
}

Session _session(String ws) => Session(
  user: const AppUser(id: 'u1', email: 'a@b.c', displayName: 'A'),
  workspace: Workspace(id: ws, name: ws, slug: ws),
  role: 'admin',
  roleKey: 'admin',
  roleName: 'Admin',
  capabilities: const Capabilities.none(),
);

final class _SessionNotifier extends Notifier<Session?> {
  _SessionNotifier(this._initial);
  final Session? _initial;
  @override
  Session? build() => _initial;
  void set(Session? value) => state = value;
}
