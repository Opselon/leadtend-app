// Wave 57: data rights. Payload-contract tests capture the exact
// method/path/body the real repository emits (verified against the
// backend data_rights.rs handlers); widget tests prove the section
// is fetched only with `data.export`, export retries once after
// step-up and hands bytes to the share sheet, erasure needs the
// exact typed phrase, and execute stays hidden before cooling-off.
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
import 'package:leadtend_app/features/profile/presentation/widgets/data_rights_section.dart';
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

const _statusJson = <String, Object?>{
  'export': {
    'can_own': true,
    'can_workspace': false,
    'formats': ['json', 'csv'],
    'section_row_cap': 10000,
  },
  'erasure': {
    'can_request_account': true,
    'can_request_workspace': false,
    'workspace_slug': 'acme',
    'cooling_off_days': 30,
    'account_blocked_owns_shared_workspace': false,
    'pending_request': null,
    'account_legal_hold': {
      'invoices_preserved_anonymized': 2,
      'orders_preserved_anonymized': 3,
      'legal_acceptances_preserved_anonymized': 1,
      'payments_preserved_anonymized': 2,
      'audit_events_preserved': 9,
    },
    'workspace_legal_hold': {
      'invoices_preserved_anonymized': 0,
      'orders_preserved_anonymized': 0,
      'legal_acceptances_preserved_anonymized': 0,
      'payments_preserved_anonymized': 0,
      'audit_events_preserved': 0,
    },
  },
};

const _requestJson = <String, Object?>{
  'request': {
    'id': 'req-1',
    'kind': 'account',
    'subject_user_id': 'user-1',
    'workspace_id': 'ws-1',
    'requested_by': 'user-1',
    'request_source': 'self',
    'status': 'pending',
    'reason': null,
    'cooling_off_until': '2027-01-29T00:00:00Z',
    'legal_hold': <String, Object?>{},
    'created_at': '2026-12-30T00:00:00Z',
  },
};

DataRightsStatus _status({ErasureRequest? pending, bool blocked = false}) =>
    DataRightsStatus(
      canOwn: true,
      canWorkspace: false,
      formats: const ['json', 'csv'],
      sectionRowCap: 10000,
      canRequestAccount: true,
      canRequestWorkspace: false,
      workspaceSlug: 'acme',
      coolingOffDays: 30,
      accountBlockedOwnsSharedWorkspace: blocked,
      pendingRequest: pending,
      accountLegalHold: const LegalHoldCounts(
        invoicesPreserved: 2,
        ordersPreserved: 3,
        legalAcceptancesPreserved: 1,
        paymentsPreserved: 2,
        auditEventsPreserved: 9,
      ),
      workspaceLegalHold: const LegalHoldCounts(),
    );

final class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() => throw UnimplementedError();
  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) =>
      throw UnimplementedError();

  DataRightsStatus status = _status();
  int statusCalls = 0;
  int stepUpCalls = 0;
  final List<Result<List<int>>> exportResults = [];
  final List<(String, String)> exportCalls = [];
  final List<(String, String, String?)> createCalls = [];
  final List<String> cancelCalls = [];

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
  Future<Result<DataRightsStatus>> dataRightsStatus() async {
    statusCalls++;
    return Ok(status);
  }

  @override
  Future<Result<List<int>>> exportData(String scope, String format) async {
    exportCalls.add((scope, format));
    return exportResults.removeAt(0);
  }

  @override
  Future<Result<ErasureRequest>> createErasureRequest(
    String kind,
    String confirmation,
    String? reason,
  ) async {
    createCalls.add((kind, confirmation, reason));
    return Ok(
      ErasureRequest(
        id: 'req-1',
        kind: kind,
        status: 'pending',
        coolingOffUntil: DateTime.now().add(const Duration(days: 30)),
      ),
    );
  }

  @override
  Future<Result<ErasureRequest>> cancelErasureRequest(String id) async {
    cancelCalls.add(id);
    return const Ok(
      ErasureRequest(id: 'req-1', kind: 'account', status: 'cancelled'),
    );
  }

  @override
  Future<Result<ErasureRequest>> executeErasureRequest(String id) async =>
      const Ok(
        ErasureRequest(id: 'req-1', kind: 'account', status: 'executed'),
      );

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
  Future<Result<void>> deleteApiKey(String id) async => const Ok(null);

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
    for (final key in keys) GrantedPermission(key: key, scope: 'own'),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  _FakeProfileRepository repo,
  List<String> keys, {
  Future<ShareResult> Function(ShareParams)? share,
  bool sectionOnly = false,
}) async {
  tester.view.physicalSize = const Size(430, 1600);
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
                ? DataRightsSection(shareOverride: share)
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

    test('status parses export/erasure/legal-hold', () async {
      adapter.responses.add((200, jsonEncode(_statusJson)));
      final result = await repo.dataRightsStatus();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/data-rights/status');
      final status = result.valueOrNull!;
      expect(status.canOwn, isTrue);
      expect(status.canWorkspace, isFalse);
      expect(status.formats, ['json', 'csv']);
      expect(status.sectionRowCap, 10000);
      expect(status.canRequestAccount, isTrue);
      expect(status.workspaceSlug, 'acme');
      expect(status.coolingOffDays, 30);
      expect(status.pendingRequest, isNull);
      expect(status.accountLegalHold.invoicesPreserved, 2);
      expect(status.accountLegalHold.auditEventsPreserved, 9);
      expect(status.accountLegalHold.total, 17);
    });

    test('export posts scope/format and returns bytes verbatim', () async {
      adapter.responses.add((200, '{"bundle":true}'));
      final result = await repo.exportData('own', 'json');
      expect(adapter.calls.single.$1, 'POST');
      expect(adapter.calls.single.$2, '/api/v1/data-rights/export');
      expect(adapter.calls.single.$3, {'scope': 'own', 'format': 'json'});
      expect(utf8.decode(result.valueOrNull!), '{"bundle":true}');
    });

    test('export error envelope decodes step_up_required', () async {
      adapter.responses.add((
        403,
        jsonEncode({
          'error': {'code': 'step_up_required', 'message': 'Step-up required'},
        }),
      ));
      final result = await repo.exportData('workspace', 'csv');
      expect(result.failureOrNull?.code, 'step_up_required');
      expect(result.failureOrNull?.message, 'Step-up required');
    });

    test('create/cancel/execute/step-up exact paths and bodies', () async {
      adapter.responses.addAll([
        (200, jsonEncode(_requestJson)),
        (200, jsonEncode(_requestJson)),
        (200, jsonEncode(_requestJson)),
        (200, '{}'),
      ]);
      final created = await repo.createErasureRequest(
        'account',
        'DELETE MY ACCOUNT',
        null,
      );
      expect(created.valueOrNull?.id, 'req-1');
      expect(created.valueOrNull?.status, 'pending');
      await repo.cancelErasureRequest('req-1');
      await repo.executeErasureRequest('req-1');
      await repo.stepUp(password: 'hunter2');
      expect(adapter.calls[0].$2, '/api/v1/data-rights/erasure-requests');
      expect(adapter.calls[0].$3, {
        'kind': 'account',
        'confirmation': 'DELETE MY ACCOUNT',
      });
      expect(
        adapter.calls[1].$2,
        '/api/v1/data-rights/erasure-requests/req-1/cancel',
      );
      expect(
        adapter.calls[2].$2,
        '/api/v1/data-rights/erasure-requests/req-1/execute',
      );
      expect(adapter.calls[3].$2, '/api/v1/auth/step-up');
      expect(adapter.calls[3].$3, {'password': 'hunter2'});
    });
  });

  group('widgets', () {
    testWidgets('no section and no fetch without data.export', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const []);
      expect(find.text('Export your data'), findsNothing);
      expect(repo.statusCalls, 0);
    });

    testWidgets('export retries once after step-up, shares bytes', (
      tester,
    ) async {
      final repo = _FakeProfileRepository()
        ..exportResults.addAll([
          const Err(
            ForbiddenFailure('Step-up required', code: 'step_up_required'),
          ),
          const Ok([123, 125]),
        ]);
      ShareParams? shared;
      await _pump(
        tester,
        repo,
        const [Perm.dataExport],
        sectionOnly: true,
        share: (params) async {
          shared = params;
          return const ShareResult('ok', ShareResultStatus.success);
        },
      );
      expect(find.text('Export your data'), findsOneWidget);
      await tester.tap(find.byKey(const Key('data-export-button')));
      await tester.pumpAndSettle();
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('stepup-password')),
        'hunter2',
      );
      await tester.tap(find.byKey(const Key('stepup-confirm')));
      await tester.pumpAndSettle();
      expect(repo.stepUpCalls, 1);
      expect(repo.exportCalls, [('own', 'json'), ('own', 'json')]);
      expect(shared?.files?.single.mimeType, 'application/json');
      expect(await shared!.files!.single.readAsBytes(), [123, 125]);
    });

    testWidgets('erasure dialog requires exact phrase', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [Perm.dataExport], sectionOnly: true);
      await tester.tap(find.byKey(const Key('erasure-request-account')));
      await tester.pumpAndSettle();
      final submit = find.byKey(const Key('erasure-submit'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('erasure-confirmation-field')),
        'delete my account',
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('erasure-confirmation-field')),
        'DELETE MY ACCOUNT',
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repo.createCalls, [('account', 'DELETE MY ACCOUNT', null)]);
    });

    testWidgets('pending shows cancel, execute hidden before cooling-off', (
      tester,
    ) async {
      final repo = _FakeProfileRepository()
        ..status = _status(
          pending: ErasureRequest(
            id: 'req-1',
            kind: 'account',
            status: 'pending',
            coolingOffUntil: DateTime.now().add(const Duration(days: 30)),
          ),
        );
      await _pump(tester, repo, const [Perm.dataExport], sectionOnly: true);
      expect(find.byKey(const Key('erasure-cancel')), findsOneWidget);
      expect(find.byKey(const Key('erasure-execute')), findsNothing);
      expect(find.text('Preserved for legal reasons'), findsOneWidget);
    });

    testWidgets('execute appears after cooling-off elapsed', (tester) async {
      final repo = _FakeProfileRepository()
        ..status = _status(
          pending: ErasureRequest(
            id: 'req-1',
            kind: 'account',
            status: 'pending',
            coolingOffUntil: DateTime.now().subtract(const Duration(days: 1)),
          ),
        );
      await _pump(tester, repo, const [Perm.dataExport], sectionOnly: true);
      expect(find.byKey(const Key('erasure-execute')), findsOneWidget);
    });
  });
}
