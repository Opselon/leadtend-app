// Wave 60: webhooks. Payload-contract tests capture the exact
// method/path/body the real repository emits (verified against
// the backend public_api/webhooks.rs handlers); widget tests
// prove the section fetches only with `developer.view`, create
// retries once after step-up and shows the signing secret
// exactly once, view-only sessions get no actions, deliveries
// filter by status, and only dead deliveries can be replayed.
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
import 'package:leadtend_app/features/profile/presentation/widgets/webhooks_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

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

const _endpointJson = <String, Object?>{
  'id': 'wh-1',
  'workspace_id': 'ws-1',
  'name': 'CRM sync',
  'url': 'https://example.com/hooks/leadtend',
  'event_types': ['lead.created', 'lead.status_changed'],
  'enabled': true,
  'secret_version': 2,
  'consecutive_failures': 3,
  'disabled_reason': null,
  'created_at': '2026-12-30T00:00:00Z',
  'updated_at': '2026-12-30T00:00:00Z',
};

const _deliveryJson = <String, Object?>{
  'id': 'del-1',
  'endpoint_id': 'wh-1',
  'event_id': 'evt-1',
  'event_type': 'lead.created',
  'status': 'dead',
  'attempts': 8,
  'next_attempt_at': null,
  'last_status_code': 500,
  'last_error': 'HTTP 500 from receiver',
  'delivered_at': null,
  'created_at': '2026-12-30T00:00:00Z',
  'updated_at': '2026-12-30T00:00:00Z',
};

WebhookEndpoint _endpoint({bool enabled = true, String? disabledReason}) =>
    WebhookEndpoint(
      id: 'wh-1',
      name: 'CRM sync',
      url: 'https://example.com/hooks/leadtend',
      eventTypes: const ['lead.created', 'lead.status_changed'],
      enabled: enabled,
      secretVersion: 2,
      consecutiveFailures: 3,
      disabledReason: disabledReason,
      createdAt: DateTime.utc(2026, 12, 30),
    );

WebhookDelivery _delivery(String id, String status) => WebhookDelivery(
  id: id,
  endpointId: 'wh-1',
  eventId: 'evt-$id',
  eventType: 'lead.created',
  status: status,
  attempts: status == 'dead' ? 8 : 1,
  lastStatusCode: status == 'dead' ? 500 : null,
  lastError: status == 'dead' ? 'HTTP 500 from receiver' : null,
  createdAt: DateTime.utc(2026, 12, 30),
);

final class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() => throw UnimplementedError();
  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) =>
      throw UnimplementedError();

  WebhookEndpointList list = WebhookEndpointList(
    items: [_endpoint()],
    total: 1,
  );
  int listCalls = 0;
  int stepUpCalls = 0;
  final List<Result<WebhookEndpointSecret>> createResults = [];
  final List<CreateWebhookInput> createCalls = [];
  final List<(String, UpdateWebhookInput)> updateCalls = [];
  final List<String> deleteCalls = [];
  final List<(String, int)> rotateCalls = [];
  final List<String> testCalls = [];
  final List<(String, String?)> deliveryCalls = [];
  final List<int> deliveryOffsets = [];
  int deliveryPageSize = 50;
  final List<(String, String)> replayCalls = [];
  List<WebhookDelivery> deliveries = [
    _delivery('del-1', 'dead'),
    _delivery('del-2', 'succeeded'),
  ];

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
  Future<Result<ApiKeyList>> apiKeys() async =>
      const Ok(ApiKeyList(items: [], total: 0));
  @override
  Future<Result<ApiKeySecret>> createApiKey(CreateApiKeyInput input) =>
      throw UnimplementedError();
  @override
  Future<Result<ApiKeySecret>> rotateApiKey(String id, int graceHours) =>
      throw UnimplementedError();
  @override
  Future<Result<ApiKeyInfo>> revokeApiKey(String id) =>
      throw UnimplementedError();
  @override
  Future<Result<void>> deleteApiKey(String id) => throw UnimplementedError();
  @override
  Future<Result<WebhookEndpointList>> webhookEndpoints() async {
    listCalls++;
    return Ok(list);
  }

  @override
  Future<Result<WebhookEndpointSecret>> createWebhookEndpoint(
    CreateWebhookInput input,
  ) async {
    createCalls.add(input);
    return createResults.removeAt(0);
  }

  @override
  Future<Result<WebhookEndpoint>> updateWebhookEndpoint(
    String id,
    UpdateWebhookInput input,
  ) async {
    updateCalls.add((id, input));
    return Ok(_endpoint(enabled: input.enabled ?? true));
  }

  @override
  Future<Result<void>> deleteWebhookEndpoint(String id) async {
    deleteCalls.add(id);
    return const Ok(null);
  }

  @override
  Future<Result<WebhookEndpointSecret>> rotateWebhookSecret(
    String id,
    int graceHours,
  ) async {
    rotateCalls.add((id, graceHours));
    return Ok(
      WebhookEndpointSecret(
        endpoint: _endpoint(),
        signingSecret: 'whsec_FIXTURE_NOT_A_REAL_SECRET',
      ),
    );
  }

  @override
  Future<Result<WebhookQueued>> testWebhookEndpoint(String id) async {
    testCalls.add(id);
    return const Ok(
      WebhookQueued(eventId: 'evt-t', deliveryId: 'del-t', status: 'pending'),
    );
  }

  @override
  Future<Result<WebhookDeliveryList>> webhookDeliveries(
    String endpointId, {
    String? status,
    int offset = 0,
  }) async {
    deliveryCalls.add((endpointId, status));
    deliveryOffsets.add(offset);
    final filtered = status == null
        ? deliveries
        : deliveries.where((d) => d.status == status).toList();
    final items = filtered.skip(offset).take(deliveryPageSize).toList();
    return Ok(
      WebhookDeliveryList(
        items: items,
        total: filtered.length,
        limit: deliveryPageSize,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<WebhookQueued>> replayWebhookDelivery(
    String endpointId,
    String deliveryId,
  ) async {
    replayCalls.add((endpointId, deliveryId));
    return const Ok(
      WebhookQueued(eventId: 'evt-1', deliveryId: 'del-1', status: 'pending'),
    );
  }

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
  tester.view.physicalSize = const Size(430, 2400);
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
                ? WebhooksSection(shareOverride: share)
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

    test('list parses flat items/total', () async {
      adapter.responses.add((
        200,
        jsonEncode({
          'items': [_endpointJson],
          'total': 1,
        }),
      ));
      final result = await repo.webhookEndpoints();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/webhook-endpoints');
      final list = result.valueOrNull!;
      expect(list.total, 1);
      final endpoint = list.items.single;
      expect(endpoint.name, 'CRM sync');
      expect(endpoint.eventTypes, ['lead.created', 'lead.status_changed']);
      expect(endpoint.enabled, isTrue);
      expect(endpoint.secretVersion, 2);
      expect(endpoint.consecutiveFailures, 3);
      expect(endpoint.disabledReason, isNull);
    });

    test(
      'create posts exact body, parses {endpoint, signing_secret}',
      () async {
        adapter.responses.add((
          201,
          jsonEncode({
            'endpoint': _endpointJson,
            'signing_secret': 'whsec_FIXTURE_NOT_A_REAL_SECRET',
          }),
        ));
        final result = await repo.createWebhookEndpoint(
          const CreateWebhookInput(
            name: 'CRM sync',
            url: 'https://example.com/hooks/leadtend',
            eventTypes: ['lead.created', 'lead.status_changed'],
          ),
        );
        expect(adapter.calls.single.$1, 'POST');
        expect(adapter.calls.single.$2, '/api/v1/webhook-endpoints');
        expect(adapter.calls.single.$3, {
          'name': 'CRM sync',
          'url': 'https://example.com/hooks/leadtend',
          'event_types': ['lead.created', 'lead.status_changed'],
        });
        expect(result.valueOrNull?.endpoint.id, 'wh-1');
        expect(
          result.valueOrNull?.signingSecret,
          'whsec_FIXTURE_NOT_A_REAL_SECRET',
        );
      },
    );

    test('patch sends only set fields, parses flat endpoint', () async {
      adapter.responses.addAll([
        (200, jsonEncode({..._endpointJson, 'enabled': false})),
        (200, jsonEncode(_endpointJson)),
      ]);
      final disabled = await repo.updateWebhookEndpoint(
        'wh-1',
        const UpdateWebhookInput(enabled: false),
      );
      expect(disabled.valueOrNull?.enabled, isFalse);
      await repo.updateWebhookEndpoint(
        'wh-1',
        const UpdateWebhookInput(
          name: 'Renamed',
          url: 'https://example.com/other',
          eventTypes: ['lead.created'],
        ),
      );
      expect(adapter.calls[0].$1, 'PATCH');
      expect(adapter.calls[0].$2, '/api/v1/webhook-endpoints/wh-1');
      expect(adapter.calls[0].$3, {'enabled': false});
      expect(adapter.calls[1].$3, {
        'name': 'Renamed',
        'url': 'https://example.com/other',
        'event_types': ['lead.created'],
      });
    });

    test('delete/rotate/test exact paths and bodies', () async {
      adapter.responses.addAll([
        (204, ''),
        (
          200,
          jsonEncode({
            'endpoint': _endpointJson,
            'signing_secret': 'whsec_FIXTURE_NOT_A_REAL_SECRET',
          }),
        ),
        (
          202,
          jsonEncode({
            'event_id': 'evt-t',
            'delivery_id': 'del-t',
            'status': 'pending',
          }),
        ),
      ]);
      final deleted = await repo.deleteWebhookEndpoint('wh-1');
      expect(deleted.failureOrNull, isNull);
      final rotated = await repo.rotateWebhookSecret('wh-1', 12);
      expect(rotated.valueOrNull?.endpoint.id, 'wh-1');
      final queued = await repo.testWebhookEndpoint('wh-1');
      expect(queued.valueOrNull?.status, 'pending');
      expect(queued.valueOrNull?.deliveryId, 'del-t');
      expect(adapter.calls[0].$1, 'DELETE');
      expect(adapter.calls[0].$2, '/api/v1/webhook-endpoints/wh-1');
      expect(adapter.calls[1].$1, 'POST');
      expect(
        adapter.calls[1].$2,
        '/api/v1/webhook-endpoints/wh-1/rotate-secret',
      );
      expect(adapter.calls[1].$3, {'grace_hours': 12});
      expect(adapter.calls[2].$1, 'POST');
      expect(adapter.calls[2].$2, '/api/v1/webhook-endpoints/wh-1/test');
    });

    test('deliveries filter query and replay path', () async {
      adapter.responses.addAll([
        (
          200,
          jsonEncode({
            'items': [_deliveryJson],
            'total': 1,
            'limit': 50,
            'offset': 0,
          }),
        ),
        (
          200,
          jsonEncode({
            'items': <Object?>[],
            'total': 0,
            'limit': 50,
            'offset': 0,
          }),
        ),
        (
          202,
          jsonEncode({
            'event_id': 'evt-1',
            'delivery_id': 'del-1',
            'status': 'pending',
          }),
        ),
      ]);
      final dead = await repo.webhookDeliveries('wh-1', status: 'dead');
      expect(dead.valueOrNull?.items.single.isDead, isTrue);
      expect(dead.valueOrNull?.items.single.lastStatusCode, 500);
      expect(dead.valueOrNull?.total, 1);
      await repo.webhookDeliveries('wh-1');
      adapter.responses.insert(0, (
        200,
        jsonEncode({
          'items': <Object?>[],
          'total': 60,
          'limit': 50,
          'offset': 50,
        }),
      ));
      await repo.webhookDeliveries('wh-1', status: 'dead', offset: 50);
      expect(adapter.calls.last.$4, {'status': 'dead', 'offset': 50});
      final replayed = await repo.replayWebhookDelivery('wh-1', 'del-1');
      expect(replayed.valueOrNull?.status, 'pending');
      expect(adapter.calls[0].$1, 'GET');
      expect(adapter.calls[0].$2, '/api/v1/webhook-endpoints/wh-1/deliveries');
      expect(adapter.calls[0].$4, {'status': 'dead'});
      expect(adapter.calls[1].$4, isEmpty);
      expect(adapter.calls[3].$1, 'POST');
      expect(
        adapter.calls[3].$2,
        '/api/v1/webhook-endpoints/wh-1/deliveries/del-1/replay',
      );
    });

    test('503 signing-not-configured envelope surfaces verbatim', () async {
      adapter.responses.add((
        503,
        jsonEncode({
          'error': {
            'code': 'unavailable',
            'message': 'Webhook signing is not configured',
          },
        }),
      ));
      final result = await repo.createWebhookEndpoint(
        const CreateWebhookInput(
          name: 'CRM sync',
          url: 'https://example.com/hooks/leadtend',
          eventTypes: ['lead.created'],
        ),
      );
      expect(
        result.failureOrNull?.message,
        'Webhook signing is not configured',
      );
    });

    test('url rules mirror the server shape checks', () {
      expect(WebhookRules.urlError('https://example.com/hook'), isNull);
      expect(WebhookRules.urlError('https://example.com:443/hook'), isNull);
      expect(WebhookRules.urlError('http://example.com/hook'), isNotNull);
      expect(WebhookRules.urlError('https://example.com:8443/hook'), isNotNull);
      expect(
        WebhookRules.urlError('https://user:pass@example.com/hook'),
        isNotNull,
      );
      expect(WebhookRules.urlError('https://example.com/hook#x'), isNotNull);
      expect(WebhookRules.urlError(''), isNotNull);
    });
  });

  group('widgets', () {
    testWidgets('no section and no fetch without developer keys', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const []);
      expect(find.text('Webhooks'), findsNothing);
      expect(repo.listCalls, 0);
      expect(repo.deliveryCalls, isEmpty);
    });

    testWidgets('manage-only fetches nothing, can still create', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [Perm.developerManage]);
      expect(find.text('Webhooks'), findsOneWidget);
      expect(repo.listCalls, 0);
      expect(find.byKey(const Key('webhook-create-button')), findsOneWidget);
    });

    testWidgets('view-only lists endpoints, no mutation actions', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [Perm.developerView], sectionOnly: true);
      expect(repo.listCalls, 1);
      expect(find.text('CRM sync'), findsOneWidget);
      expect(find.text('https://example.com/hooks/leadtend'), findsOneWidget);
      expect(find.text('lead.created'), findsOneWidget);
      expect(find.textContaining('Secret v2'), findsOneWidget);
      expect(find.textContaining('3 consecutive failures'), findsOneWidget);
      expect(find.byKey(const Key('webhook-create-button')), findsNothing);
      expect(find.byKey(const Key('webhook-test-wh-1')), findsNothing);
      expect(find.byKey(const Key('webhook-edit-wh-1')), findsNothing);
      expect(find.byKey(const Key('webhook-toggle-wh-1')), findsNothing);
      expect(find.byKey(const Key('webhook-rotate-wh-1')), findsNothing);
      expect(find.byKey(const Key('webhook-delete-wh-1')), findsNothing);
      // Deliveries stay readable, but replay needs manage.
      await tester.tap(find.byKey(const Key('webhook-deliveries-wh-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('webhook-replay-del-1')), findsNothing);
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
            WebhookEndpointSecret(
              endpoint: _endpoint(),
              signingSecret: 'whsec_FIXTURE_NOT_A_REAL_SECRET',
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
      await tester.tap(find.byKey(const Key('webhook-create-button')));
      await tester.pumpAndSettle();
      // Submit stays disabled until name + https URL + an event.
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('webhook-form-submit')))
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byKey(const Key('webhook-name')), 'CRM sync');
      await tester.enterText(
        find.byKey(const Key('webhook-url')),
        'http://example.com/hooks/leadtend',
      );
      await tester.tap(
        find.byKey(const Key('webhook-event-lead.status_changed')),
      );
      await tester.pumpAndSettle();
      // Plain HTTP keeps submit disabled (server refuses it too).
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('webhook-form-submit')))
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const Key('webhook-url')),
        'https://example.com/hooks/leadtend',
      );
      await tester.tap(find.byKey(const Key('webhook-event-lead.created')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('webhook-form-submit')));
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
      // Events are sent in catalog order regardless of tap order.
      expect(repo.createCalls.first.eventTypes, [
        'lead.created',
        'lead.status_changed',
      ]);
      expect(find.text('Copy your signing secret now'), findsOneWidget);
      expect(find.text('whsec_FIXTURE_NOT_A_REAL_SECRET'), findsOneWidget);
      // System Back must not discard the only copy.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('whsec_FIXTURE_NOT_A_REAL_SECRET'), findsOneWidget);
      await tester.tap(find.byKey(const Key('webhook-secret-share')));
      await tester.pumpAndSettle();
      expect(shared?.text, 'whsec_FIXTURE_NOT_A_REAL_SECRET');
      await tester.tap(find.byKey(const Key('webhook-secret-done')));
      await tester.pumpAndSettle();
      // Gone after closing: shown exactly once, nowhere persisted.
      expect(find.text('whsec_FIXTURE_NOT_A_REAL_SECRET'), findsNothing);
    });

    testWidgets('edit, disable and re-enable go through PATCH', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('webhook-edit-wh-1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('webhook-name')), 'Renamed');
      await tester.tap(find.byKey(const Key('webhook-form-submit')));
      await tester.pumpAndSettle();
      expect(repo.updateCalls, hasLength(1));
      expect(repo.updateCalls.single.$2.name, 'Renamed');
      expect(repo.updateCalls.single.$2.enabled, isNull);
      await tester.tap(find.byKey(const Key('webhook-toggle-wh-1')));
      await tester.pumpAndSettle();
      expect(repo.updateCalls.last.$2.enabled, isFalse);
    });

    testWidgets('disabled endpoint: reason shown, no test action', (
      tester,
    ) async {
      final repo = _FakeProfileRepository()
        ..list = WebhookEndpointList(
          items: [
            _endpoint(enabled: false, disabledReason: 'too many failures'),
          ],
          total: 1,
        );
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      expect(find.textContaining('too many failures'), findsOneWidget);
      expect(find.byKey(const Key('webhook-test-wh-1')), findsNothing);
      expect(find.text('Enable'), findsOneWidget);
    });

    testWidgets('delete needs confirmation', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('webhook-delete-wh-1')));
      await tester.pumpAndSettle();
      expect(find.text('Delete “CRM sync”?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, isEmpty);
      await tester.tap(find.byKey(const Key('webhook-delete-wh-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete webhook'));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, ['wh-1']);
    });

    testWidgets('rotate asks grace 0-72, secret shown once', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('webhook-rotate-wh-1')));
      await tester.pumpAndSettle();
      // Default grace is 24h; out-of-range input disables submit.
      await tester.enterText(
        find.byKey(const Key('webhook-grace-hours')),
        '99',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('webhook-rotate-submit')),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byKey(const Key('webhook-grace-hours')), '0');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('webhook-rotate-submit')));
      await tester.pumpAndSettle();
      expect(repo.rotateCalls, [('wh-1', 0)]);
      expect(find.text('New signing secret'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('whsec_FIXTURE_NOT_A_REAL_SECRET'), findsOneWidget);
      await tester.tap(find.byKey(const Key('webhook-secret-done')));
      await tester.pumpAndSettle();
      expect(find.text('whsec_FIXTURE_NOT_A_REAL_SECRET'), findsNothing);
    });

    testWidgets('test ping queues and reports honestly', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('webhook-test-wh-1')));
      await tester.pumpAndSettle();
      expect(repo.testCalls, ['wh-1']);
      expect(find.text('Test event queued for delivery.'), findsOneWidget);
    });

    testWidgets('deliveries filter by status, replay only on dead', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('webhook-deliveries-wh-1')));
      await tester.pumpAndSettle();
      expect(repo.deliveryCalls, [('wh-1', null)]);
      expect(find.byKey(const Key('webhook-replay-del-1')), findsOneWidget);
      expect(find.byKey(const Key('webhook-replay-del-2')), findsNothing);
      await tester.tap(
        find.byKey(const Key('webhook-delivery-filter-succeeded-wh-1')),
      );
      await tester.pumpAndSettle();
      expect(repo.deliveryCalls.last, ('wh-1', 'succeeded'));
      expect(find.byKey(const Key('webhook-replay-del-1')), findsNothing);
      await tester.tap(
        find.byKey(const Key('webhook-delivery-filter-dead-wh-1')),
      );
      await tester.pumpAndSettle();
      expect(repo.deliveryCalls.last, ('wh-1', 'dead'));
      await tester.tap(find.byKey(const Key('webhook-replay-del-1')));
      await tester.pumpAndSettle();
      expect(repo.replayCalls, [('wh-1', 'del-1')]);
      expect(find.text('Delivery queued for replay.'), findsOneWidget);
    });

    testWidgets('deliveries page with load more (Codex P2)', (tester) async {
      final repo = _FakeProfileRepository()
        ..deliveryPageSize = 1
        ..deliveries = [
          _delivery('del-1', 'succeeded'),
          _delivery('del-2', 'dead'),
        ];
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('webhook-deliveries-wh-1')));
      await tester.pumpAndSettle();
      expect(find.text('Showing 1 of 2 deliveries.'), findsOneWidget);
      expect(find.byKey(const Key('webhook-replay-del-2')), findsNothing);
      await tester.tap(find.byKey(const Key('webhook-deliveries-more-wh-1')));
      await tester.pumpAndSettle();
      expect(repo.deliveryOffsets, [0, 1]);
      // Older dead delivery is now reachable for replay.
      expect(find.byKey(const Key('webhook-replay-del-2')), findsOneWidget);
      expect(
        find.byKey(const Key('webhook-deliveries-more-wh-1')),
        findsNothing,
      );
    });

    testWidgets('test ping refreshes expanded deliveries (Codex P2)', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.developerView,
        Perm.developerManage,
      ], sectionOnly: true);
      await tester.tap(find.byKey(const Key('webhook-deliveries-wh-1')));
      await tester.pumpAndSettle();
      final before = repo.deliveryCalls.length;
      await tester.tap(find.byKey(const Key('webhook-test-wh-1')));
      await tester.pumpAndSettle();
      expect(repo.testCalls, ['wh-1']);
      expect(repo.deliveryCalls.length, greaterThan(before));
    });

    testWidgets('empty list and empty deliveries are honest', (tester) async {
      final repo = _FakeProfileRepository()
        ..list = const WebhookEndpointList(items: [], total: 0);
      await _pump(tester, repo, const [Perm.developerView], sectionOnly: true);
      expect(find.text('No webhooks yet'), findsOneWidget);

      final repo2 = _FakeProfileRepository()..deliveries = <WebhookDelivery>[];
      await _pump(tester, repo2, const [Perm.developerView], sectionOnly: true);
      await tester.tap(find.byKey(const Key('webhook-deliveries-wh-1')));
      await tester.pumpAndSettle();
      expect(find.text('No deliveries'), findsOneWidget);
    });
  });
}
