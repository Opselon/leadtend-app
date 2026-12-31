// Wave 58: API keys. Payload-contract tests capture the exact
// method/path/body the real repository emits (verified against the
// backend public_api/keys.rs handlers); widget tests prove the
// section fetches only with `developer.view`, create retries once
// after step-up and shows the secret exactly once, view-only
// sessions get no actions, and revoke/delete need confirmation.
// Fixture secrets are obviously fake and never real-looking.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:leadtend_app/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/account_privacy_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/api_keys_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  final List<(int, String)> responses = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.path, options.data));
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

const _keyJson = <String, Object?>{
  'id': 'key-1',
  'workspace_id': 'ws-1',
  'name': 'Website lead form',
  'key_prefix': 'lt_live_ab12cd34',
  'scopes': ['leads:read', 'leads:write'],
  'rate_limit_per_minute': 600,
  'expires_at': '2027-03-30T00:00:00Z',
  'revoked_at': null,
  'last_used_at': null,
  'status': 'active',
  'created_at': '2026-12-30T00:00:00Z',
  'updated_at': '2026-12-30T00:00:00Z',
};

ApiKeyInfo _key({String status = 'active'}) => ApiKeyInfo(
  id: 'key-1',
  name: 'Website lead form',
  keyPrefix: 'lt_live_ab12cd34',
  scopes: const ['leads:read', 'leads:write'],
  rateLimitPerMinute: 600,
  status: status,
  expiresAt: DateTime.utc(2027, 3, 30),
  createdAt: DateTime.utc(2026, 12, 30),
);

final class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() => throw UnimplementedError();
  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) =>
      throw UnimplementedError();

  ApiKeyList list = ApiKeyList(items: [_key()], total: 1);
  int listCalls = 0;
  int stepUpCalls = 0;
  final List<Result<ApiKeySecret>> createResults = [];
  final List<CreateApiKeyInput> createCalls = [];
  final List<(String, int)> rotateCalls = [];
  final List<String> revokeCalls = [];
  final List<String> deleteCalls = [];

  @override
  Future<Result<CustomerProfile>> profile() => throw UnimplementedError();
  @override
  Future<Result<CustomerProfile>> update(ProfileInput input) =>
      throw UnimplementedError();
  @override
  Future<Result<IdentityList>> identities() async =>
      const Ok(IdentityList(identities: [], hasPassword: true));
  @override
  Future<Result<void>> unlinkIdentity(String provider) async => const Ok(null);
  @override
  Future<Result<ConsentStatus>> consent() => throw UnimplementedError();
  @override
  Future<Result<ConsentStatus>> recordConsent() => throw UnimplementedError();
  @override
  Future<Result<ConsentStatus>> recordMarketingConsent(bool granted) =>
      throw UnimplementedError();
  @override
  Future<Result<DataRightsStatus>> dataRightsStatus() =>
      throw UnimplementedError();
  @override
  Future<Result<List<int>>> exportData(String scope, String format) =>
      throw UnimplementedError();
  @override
  Future<Result<ErasureRequest>> createErasureRequest(
    String kind,
    String confirmation,
    String? reason,
  ) => throw UnimplementedError();
  @override
  Future<Result<ErasureRequest>> cancelErasureRequest(String id) =>
      throw UnimplementedError();
  @override
  Future<Result<ErasureRequest>> executeErasureRequest(String id) =>
      throw UnimplementedError();
  @override
  Future<Result<ApiKeyList>> apiKeys() async {
    listCalls++;
    return Ok(list);
  }

  @override
  Future<Result<ApiKeySecret>> createApiKey(CreateApiKeyInput input) async {
    createCalls.add(input);
    return createResults.removeAt(0);
  }

  @override
  Future<Result<ApiKeySecret>> rotateApiKey(String id, int graceHours) async {
    rotateCalls.add((id, graceHours));
    return Ok(
      ApiKeySecret(key: _key(), secret: 'lt_live_FIXTURE_NOT_A_REAL_SECRET'),
    );
  }

  @override
  Future<Result<ApiKeyInfo>> revokeApiKey(String id) async {
    revokeCalls.add(id);
    return Ok(_key(status: 'revoked'));
  }

  @override
  Future<Result<void>> deleteApiKey(String id) async {
    deleteCalls.add(id);
    return const Ok(null);
  }

  @override
  Future<Result<WebhookEndpointList>> webhookEndpoints() =>
      throw UnimplementedError();
  @override
  Future<Result<WebhookEndpointSecret>> createWebhookEndpoint(
    CreateWebhookInput input,
  ) => throw UnimplementedError();
  @override
  Future<Result<WebhookEndpoint>> updateWebhookEndpoint(
    String id,
    UpdateWebhookInput input,
  ) => throw UnimplementedError();
  @override
  Future<Result<void>> deleteWebhookEndpoint(String id) =>
      throw UnimplementedError();
  @override
  Future<Result<WebhookEndpointSecret>> rotateWebhookSecret(
    String id,
    int graceHours,
  ) => throw UnimplementedError();
  @override
  Future<Result<WebhookQueued>> testWebhookEndpoint(String id) =>
      throw UnimplementedError();
  @override
  Future<Result<WebhookDeliveryList>> webhookDeliveries(
    String endpointId, {
    String? status,
    int offset = 0,
  }) => throw UnimplementedError();
  @override
  Future<Result<WebhookQueued>> replayWebhookDelivery(
    String endpointId,
    String deliveryId,
  ) => throw UnimplementedError();
  @override
  Future<Result<MfaStatus>> mfaStatus() async => const Ok(
    MfaStatus(
      configured: true,
      enabled: false,
      pending: false,
      recoveryCodesRemaining: 0,
    ),
  );
  @override
  Future<Result<MfaEnrollment>> mfaEnroll() => throw UnimplementedError();
  @override
  Future<Result<List<String>>> mfaEnrollVerify(String code) =>
      throw UnimplementedError();
  @override
  Future<Result<void>> mfaDisable({String? password, String? code}) =>
      throw UnimplementedError();
  @override
  Future<Result<List<String>>> mfaRegenerateRecoveryCodes({
    String? password,
    String? code,
  }) => throw UnimplementedError();
  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    stepUpCalls++;
    return const Ok(null);
  }
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'customer',
  roleName: 'Customer',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  _FakeProfileRepository repo,
  List<String> keys, {
  Future<ShareResult> Function(ShareParams)? share,
  bool sectionOnly = false,
}) async {
  tester.view.physicalSize = const Size(430, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        profileRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: sectionOnly
                ? ApiKeysSection(shareOverride: share)
                : const AccountPrivacySection(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts', () {
    late _CaptureAdapter adapter;
    late ProfileRepositoryImpl repo;

    setUp(() {
      adapter = _CaptureAdapter();
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://example.invalid',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;
      repo = ProfileRepositoryImpl(
        ProfileRemoteDataSource(
          ApiClient(cookieStore: SecureCookieStore(), dio: dio),
        ),
      );
    });

    test('list parses flat items/total, metadata only', () async {
      adapter.responses.add((
        200,
        jsonEncode({
          'items': [_keyJson],
          'total': 1,
        }),
      ));
      final result = await repo.apiKeys();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/api-keys');
      final list = result.valueOrNull!;
      expect(list.total, 1);
      expect(list.items.single.name, 'Website lead form');
      expect(list.items.single.keyPrefix, 'lt_live_ab12cd34');
      expect(list.items.single.scopes, ['leads:read', 'leads:write']);
      expect(list.items.single.status, 'active');
      expect(list.items.single.lastUsedAt, isNull);
    });

    test('create posts exact body, parses {key, secret}', () async {
      adapter.responses.add((
        201,
        jsonEncode({
          'key': _keyJson,
          'secret': 'lt_live_FIXTURE_NOT_A_REAL_SECRET',
        }),
      ));
      final result = await repo.createApiKey(
        const CreateApiKeyInput(
          name: 'Website lead form',
          scopes: ['leads:read', 'leads:write'],
          expiresInDays: 90,
          rateLimitPerMinute: 600,
        ),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(adapter.calls.single.$2, '/api/v1/api-keys');
      expect(adapter.calls.single.$3, {
        'name': 'Website lead form',
        'scopes': ['leads:read', 'leads:write'],
        'expires_in_days': 90,
        'rate_limit_per_minute': 600,
      });
      expect(result.valueOrNull?.key.id, 'key-1');
      expect(result.valueOrNull?.secret, 'lt_live_FIXTURE_NOT_A_REAL_SECRET');
    });

    test('rotate/revoke/delete exact paths and bodies', () async {
      adapter.responses.addAll([
        (
          200,
          jsonEncode({
            'key': _keyJson,
            'secret': 'lt_live_FIXTURE_NOT_A_REAL_SECRET',
          }),
        ),
        (200, jsonEncode({..._keyJson, 'status': 'revoked'})),
        (204, ''),
      ]);
      final rotated = await repo.rotateApiKey('key-1', 24);
      expect(rotated.valueOrNull?.key.id, 'key-1');
      final revoked = await repo.revokeApiKey('key-1');
      expect(revoked.valueOrNull?.status, 'revoked');
      final deleted = await repo.deleteApiKey('key-1');
      expect(deleted.failureOrNull, isNull);
      expect(adapter.calls[0].$1, 'POST');
      expect(adapter.calls[0].$2, '/api/v1/api-keys/key-1/rotate');
      expect(adapter.calls[0].$3, {'grace_hours': 24});
      expect(adapter.calls[1].$1, 'POST');
      expect(adapter.calls[1].$2, '/api/v1/api-keys/key-1/revoke');
      expect(adapter.calls[2].$1, 'DELETE');
      expect(adapter.calls[2].$2, '/api/v1/api-keys/key-1');
    });

    test('error envelope decodes step_up_required verbatim', () async {
      adapter.responses.add((
        403,
        jsonEncode({
          'error': {'code': 'step_up_required', 'message': 'Step-up required'},
        }),
      ));
      final result = await repo.revokeApiKey('key-1');
      expect(result.failureOrNull?.code, 'step_up_required');
      expect(result.failureOrNull?.message, 'Step-up required');
    });
  });

  group('widgets', () {
    testWidgets('no section and no fetch without developer keys', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const []);
      expect(find.text('API keys'), findsNothing);
      expect(repo.listCalls, 0);
    });

    testWidgets('manage-only fetches nothing, can still create', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [Perm.developerManage]);
      expect(find.text('API keys'), findsOneWidget);
      expect(repo.listCalls, 0);
      expect(find.byKey(const Key('api-key-create-button')), findsOneWidget);
    });

    testWidgets('view-only lists keys, no action buttons', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [Perm.developerView], sectionOnly: true);
      expect(repo.listCalls, 1);
      expect(find.text('Website lead form'), findsOneWidget);
      expect(find.text('lt_live_ab12cd34...'), findsOneWidget);
      expect(find.text('leads:read'), findsOneWidget);
      expect(find.byKey(const Key('api-key-create-button')), findsNothing);
      expect(find.byKey(const Key('api-key-rotate-key-1')), findsNothing);
      expect(find.byKey(const Key('api-key-revoke-key-1')), findsNothing);
      expect(find.byKey(const Key('api-key-delete-key-1')), findsNothing);
    });

    testWidgets('create retries once after step-up, secret shown once', (
      tester,
    ) async {
      final repo = _FakeProfileRepository()
        ..createResults.addAll([
          const Err(
            ForbiddenFailure('Step-up required', code: 'step_up_required'),
          ),
          Ok(
            ApiKeySecret(
              key: _key(),
              secret: 'lt_live_FIXTURE_NOT_A_REAL_SECRET',
            ),
          ),
        ]);
      ShareParams? shared;
      await _pump(
        tester,
        repo,
        const [Perm.developerView, Perm.developerManage],
        sectionOnly: true,
        share: (params) async {
          shared = params;
          return const ShareResult('ok', ShareResultStatus.success);
        },
      );
      await tester.tap(find.byKey(const Key('api-key-create-button')));
      await tester.pumpAndSettle();
      // Submit stays disabled until name + a scope are set.
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('api-key-create-submit')),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const Key('api-key-name')),
        'Website lead form',
      );
      await tester.tap(find.byKey(const Key('api-key-scope-leads:write')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('api-key-scope-leads:read')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('api-key-create-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('stepup-password')),
        'hunter2',
      );
      await tester.tap(find.byKey(const Key('stepup-confirm')));
      await tester.pumpAndSettle();
      expect(repo.stepUpCalls, 1);
      expect(repo.createCalls, hasLength(2));
      // Scopes are sent in catalog order regardless of tap order.
      expect(repo.createCalls.first.scopes, ['leads:read', 'leads:write']);
      expect(repo.createCalls.first.expiresInDays, 90);
      expect(repo.createCalls.first.rateLimitPerMinute, 600);
      expect(find.text('Copy your API key now'), findsOneWidget);
      expect(find.text('lt_live_FIXTURE_NOT_A_REAL_SECRET'), findsOneWidget);
      // System Back must not discard the only copy (Codex P2).
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('lt_live_FIXTURE_NOT_A_REAL_SECRET'), findsOneWidget);
      await tester.tap(find.byKey(const Key('api-key-secret-share')));
      await tester.pumpAndSettle();
      expect(shared?.text, 'lt_live_FIXTURE_NOT_A_REAL_SECRET');
      await tester.tap(find.byKey(const Key('api-key-secret-done')));
      await tester.pumpAndSettle();
      // Gone after closing: shown exactly once, nowhere persisted.
      expect(find.text('lt_live_FIXTURE_NOT_A_REAL_SECRET'), findsNothing);
    });

    testWidgets('revoke and delete need confirmation', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('api-key-revoke-key-1')));
      await tester.pumpAndSettle();
      expect(find.text('Revoke “Website lead form”?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.revokeCalls, isEmpty);
      await tester.tap(find.byKey(const Key('api-key-revoke-key-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revoke key'));
      await tester.pumpAndSettle();
      expect(repo.revokeCalls, ['key-1']);
      await tester.tap(find.byKey(const Key('api-key-delete-key-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete key'));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, ['key-1']);
    });

    testWidgets('rotate asks grace, revoked key has no rotate/revoke', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('api-key-rotate-key-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('api-key-grace-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('api-key-rotate-submit')));
      await tester.pumpAndSettle();
      expect(repo.rotateCalls, [('key-1', 0)]);
      expect(find.text('New API key secret'), findsOneWidget);
      await tester.tap(find.byKey(const Key('api-key-secret-done')));
      await tester.pumpAndSettle();

      final revokedRepo = _FakeProfileRepository()
        ..list = ApiKeyList(items: [_key(status: 'revoked')], total: 1);
      await _pump(tester, revokedRepo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      expect(find.byKey(const Key('api-key-rotate-key-1')), findsNothing);
      expect(find.byKey(const Key('api-key-revoke-key-1')), findsNothing);
      expect(find.byKey(const Key('api-key-delete-key-1')), findsOneWidget);
    });

    testWidgets('empty list is an honest empty state', (tester) async {
      final repo = _FakeProfileRepository()
        ..list = const ApiKeyList(items: [], total: 0);
      await _pump(tester, repo, const [Perm.developerView], sectionOnly: true);
      expect(find.text('No API keys yet'), findsOneWidget);
    });
  });
}
