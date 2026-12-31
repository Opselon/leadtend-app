@Tags(['golden'])
library;

// Golden screenshot of the wave 58 API-keys section (light
// mobile) with fixture metadata only — no secret ever appears in
// a golden. One active key with actions, one revoked key.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/api_keys_section.dart';
import 'package:material_ui/material_ui.dart';

import '../support/golden_fonts.dart';

final class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() => throw UnimplementedError();
  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) =>
      throw UnimplementedError();

  @override
  Future<Result<CustomerProfile>> profile() => throw UnimplementedError();
  @override
  Future<Result<CustomerProfile>> update(ProfileInput input) =>
      throw UnimplementedError();
  @override
  Future<Result<IdentityList>> identities() => throw UnimplementedError();
  @override
  Future<Result<void>> unlinkIdentity(String provider) =>
      throw UnimplementedError();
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
  Future<Result<ApiKeyList>> apiKeys() async => Ok(
    ApiKeyList(
      items: [
        ApiKeyInfo(
          id: 'key-1',
          name: 'Website lead form',
          keyPrefix: 'lt_live_ab12cd34',
          scopes: const ['leads:read', 'leads:write'],
          rateLimitPerMinute: 600,
          status: 'active',
          expiresAt: DateTime.utc(2027, 3, 30),
          lastUsedAt: DateTime.utc(2026, 12, 29, 10, 30),
          createdAt: DateTime.utc(2026, 12, 30),
        ),
        ApiKeyInfo(
          id: 'key-2',
          name: 'Old integration',
          keyPrefix: 'lt_live_ef56gh78',
          scopes: const ['usage:read'],
          rateLimitPerMinute: 60,
          status: 'revoked',
          expiresAt: DateTime.utc(2027, 1, 15),
          revokedAt: DateTime.utc(2026, 12, 28, 9),
          createdAt: DateTime.utc(2026, 11),
        ),
      ],
      total: 2,
    ),
  );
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
  Future<Result<void>> stepUp({String? password, String? code}) =>
      throw UnimplementedError();
}

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('api keys light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = LtTheme.light();
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          profileRepositoryProvider.overrideWithValue(_FakeProfileRepository()),
          capabilitiesProvider.overrideWithValue(
            const Capabilities(
              roleKey: 'customer',
              roleName: 'Test',
              permissions: [
                GrantedPermission(key: Perm.developerView, scope: 'all'),
                GrantedPermission(key: Perm.developerManage, scope: 'all'),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: ApiKeysSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('API keys'), findsOneWidget);
    expect(find.text('Website lead form'), findsOneWidget);
    expect(find.text('Old integration'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/api-keys-mobile-light.png'),
    );
  });
}
