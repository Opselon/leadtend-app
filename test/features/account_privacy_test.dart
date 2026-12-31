// Wave 13: account sign-in & privacy. Payload-contract tests capture
// the exact method/path/body the real repository emits (verified
// OpenAPI schemas); widget tests prove consent is fetched only with
// `legal.consent.view`, writes need `legal.consent.record`, and the
// only sign-in method cannot be unlinked from the UI.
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
import 'package:material_ui/material_ui.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.path, options.data));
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

const _consentJson = <String, Object?>{
  'current_version': '2026-12-26.3',
  'mandatory_documents': ['terms', 'privacy', 'license'],
  'missing': <String>[],
  'consent_current': true,
  'acceptances': [
    {
      'document_key': 'terms',
      'document_version': '2026-12-26.3',
      'content_hash': 'abc',
      'source': 'account_settings',
      'accepted_at': '2026-12-27T00:00:00Z',
    },
  ],
  'marketing': {'granted': false, 'source': null, 'updated_at': null},
};

final class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() => throw UnimplementedError();
  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) =>
      throw UnimplementedError();

  int consentCalls = 0;
  final List<bool> marketingWrites = [];
  IdentityList identityList = const IdentityList(
    identities: [],
    hasPassword: true,
  );
  ConsentStatus consentStatus = const ConsentStatus(
    currentVersion: '2026-12-26.3',
    mandatoryDocuments: ['terms', 'privacy', 'license'],
    missing: [],
    consentCurrent: true,
    acceptances: [],
    marketingGranted: false,
  );

  @override
  Future<Result<CustomerProfile>> profile() => throw UnimplementedError();
  @override
  Future<Result<CustomerProfile>> update(ProfileInput input) =>
      throw UnimplementedError();
  @override
  Future<Result<IdentityList>> identities() async => Ok(identityList);
  @override
  Future<Result<void>> unlinkIdentity(String provider) async => const Ok(null);
  @override
  Future<Result<ConsentStatus>> consent() async {
    consentCalls++;
    return Ok(consentStatus);
  }

  @override
  Future<Result<ConsentStatus>> recordConsent() async => Ok(consentStatus);
  @override
  Future<Result<ConsentStatus>> recordMarketingConsent(bool granted) async {
    marketingWrites.add(granted);
    return Ok(consentStatus);
  }

  int dataRightsCalls = 0;
  @override
  Future<Result<DataRightsStatus>> dataRightsStatus() async {
    dataRightsCalls++;
    return const Ok(
      DataRightsStatus(
        canOwn: true,
        canWorkspace: false,
        formats: ['json', 'csv'],
        canRequestAccount: true,
        canRequestWorkspace: false,
        accountBlockedOwnsSharedWorkspace: false,
        accountLegalHold: LegalHoldCounts(),
        workspaceLegalHold: LegalHoldCounts(),
      ),
    );
  }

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
  Future<Result<void>> stepUp({String? password, String? code}) async =>
      const Ok(null);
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
  List<String> keys,
) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        profileRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(child: AccountPrivacySection()),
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

    test('identities parses list + has_password', () async {
      adapter.responseBody = {
        'identities': [
          {
            'id': 'id-1',
            'provider': 'google',
            'issuer': 'https://accounts.google.com',
            'email': 'ada@example.com',
            'display_name': 'Ada',
            'created_at': '2026-12-01T00:00:00Z',
            'last_login_at': '2026-12-27T00:00:00Z',
          },
        ],
        'has_password': false,
      };
      final result = await repo.identities();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/auth/identities');
      final list = result.valueOrNull!;
      expect(list.hasPassword, isFalse);
      expect(list.identities.single.provider, 'google');
      expect(list.canUnlink(list.identities.single), isFalse);
    });

    test('unlink deletes by provider', () async {
      await repo.unlinkIdentity('google');
      expect(adapter.calls.single.$1, 'DELETE');
      expect(adapter.calls.single.$2, '/api/v1/auth/identities/google');
    });

    test('consent parses status, acceptances and marketing', () async {
      adapter.responseBody = _consentJson;
      final result = await repo.consent();
      expect(adapter.calls.single.$2, '/api/v1/legal/consent');
      final status = result.valueOrNull!;
      expect(status.consentCurrent, isTrue);
      expect(status.mandatoryDocuments, ['terms', 'privacy', 'license']);
      expect(status.acceptances.single.documentKey, 'terms');
      expect(status.marketingGranted, isFalse);
    });

    test('recordConsent posts all mandatory + real source', () async {
      adapter.responseBody = _consentJson;
      await repo.recordConsent();
      final call = adapter.calls.single;
      expect(call.$1, 'POST');
      expect(call.$2, '/api/v1/legal/consent');
      expect(call.$3, {
        'accept_terms': true,
        'accept_privacy': true,
        'accept_license': true,
        'accept_marketing': false,
        'source': 'account_settings',
      });
    });

    test('marketing consent posts granted only', () async {
      adapter.responseBody = _consentJson;
      await repo.recordMarketingConsent(true);
      final call = adapter.calls.single;
      expect(call.$1, 'POST');
      expect(call.$2, '/api/v1/legal/marketing-consent');
      expect(call.$3, {'granted': true});
    });
  });

  group('widget gating', () {
    testWidgets('no consent permission: section absent, zero fetches', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const []);
      expect(find.text('Sign-in methods'), findsOneWidget);
      expect(find.text('No linked accounts'), findsOneWidget);
      expect(find.text('Privacy & consent'), findsNothing);
      expect(repo.consentCalls, 0);
    });

    testWidgets('view-only: consent shown, switch disabled', (tester) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [Perm.legalConsentView]);
      expect(find.text('Privacy & consent'), findsOneWidget);
      expect(repo.consentCalls, 1);
      final tile = tester.widget<SwitchListTile>(
        find.byKey(const Key('marketing-consent-switch')),
      );
      expect(tile.onChanged, isNull);
    });

    testWidgets('record permission: toggle writes through repository', (
      tester,
    ) async {
      final repo = _FakeProfileRepository();
      await _pump(tester, repo, const [
        Perm.legalConsentView,
        Perm.legalConsentRecord,
      ]);
      await tester.ensureVisible(
        find.byKey(const Key('marketing-consent-switch')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('marketing-consent-switch')));
      await tester.pumpAndSettle();
      expect(repo.marketingWrites, [true]);
    });

    testWidgets('only sign-in method: unlink disabled with explanation', (
      tester,
    ) async {
      final repo = _FakeProfileRepository()
        ..identityList = const IdentityList(
          identities: [
            LinkedIdentity(
              id: 'id-1',
              provider: 'google',
              issuer: 'https://accounts.google.com',
              email: 'ada@example.com',
            ),
          ],
          hasPassword: false,
        );
      await _pump(tester, repo, const []);
      final button = tester.widget<TextButton>(
        find.byKey(const Key('unlink-google')),
      );
      expect(button.onPressed, isNull);
      expect(find.textContaining('only sign-in method'), findsOneWidget);
    });
  });
}
