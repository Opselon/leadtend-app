// Wave 59: two-factor authentication (TOTP). Payload-contract
// tests capture the exact method/path/body the real repositories
// emit (verified against the backend mfa.rs handlers); widget
// tests prove enrollment retries once after step-up, the secret
// and recovery codes are shown exactly once in non-poppable
// dialogs, proof-gated disable/regenerate, the honest
// not-configured state, and the login second-factor step.
// Fixture secrets/codes are obviously fake, never real-looking.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:leadtend_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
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
import 'package:leadtend_app/features/profile/presentation/widgets/mfa_section.dart';
import 'package:material_ui/material_ui.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  final List<(int, String, Map<String, List<String>>)> responses = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.path, options.data));
    final (status, body, headers) = responses.isEmpty
        ? (200, '{}', const <String, List<String>>{})
        : responses.removeAt(0);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...headers,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _FakeSecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values.remove(key);
}

const _fixtureSecret = 'FIXTURESECRETNOTREAL';
const _fixtureCodes = ['AAAAA-AAAAA', 'BBBBB-BBBBB'];

final class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() => throw UnimplementedError();
  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) =>
      throw UnimplementedError();

  MfaStatus status = const MfaStatus(
    configured: true,
    enabled: false,
    pending: false,
    recoveryCodesRemaining: 0,
  );
  int statusCalls = 0;
  int stepUpCalls = 0;
  final List<Result<MfaEnrollment>> enrollResults = [];
  final List<String> verifyCalls = [];
  final List<({String? password, String? code})> disableCalls = [];
  final List<({String? password, String? code})> regenerateCalls = [];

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
  Future<Result<MfaStatus>> mfaStatus() async {
    statusCalls++;
    return Ok(status);
  }

  @override
  Future<Result<MfaEnrollment>> mfaEnroll() async => enrollResults.removeAt(0);

  @override
  Future<Result<List<String>>> mfaEnrollVerify(String code) async {
    verifyCalls.add(code);
    status = const MfaStatus(
      configured: true,
      enabled: true,
      pending: false,
      recoveryCodesRemaining: 2,
    );
    return const Ok(_fixtureCodes);
  }

  @override
  Future<Result<void>> mfaDisable({String? password, String? code}) async {
    disableCalls.add((password: password, code: code));
    status = const MfaStatus(
      configured: true,
      enabled: false,
      pending: false,
      recoveryCodesRemaining: 0,
    );
    return const Ok(null);
  }

  @override
  Future<Result<List<String>>> mfaRegenerateRecoveryCodes({
    String? password,
    String? code,
  }) async {
    regenerateCalls.add((password: password, code: code));
    return const Ok(_fixtureCodes);
  }

  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    stepUpCalls++;
    return const Ok(null);
  }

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
  Future<Result<ApiKeyList>> apiKeys() => throw UnimplementedError();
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
}

final class _FakeAuthRepository implements AuthRepository {
  int loginCalls = 0;
  final List<String> mfaCodes = [];
  final List<Result<Session>> mfaResults = [];

  static const _session = Session(
    user: AppUser(
      id: 'u1',
      email: 'customer@example.com',
      displayName: 'Test Customer',
    ),
    workspace: Workspace(id: 'w1', name: 'Acme', slug: 'acme'),
    role: 'sales_member',
    roleKey: 'customer',
    roleName: 'Customer',
    capabilities: Capabilities(
      roleKey: 'customer',
      roleName: 'Customer',
      permissions: [],
    ),
  );

  @override
  Future<Result<AuthProviders>> providers() async => const Ok(
    AuthProviders(
      passwordEnabled: true,
      googleEnabled: false,
      registrationEnabled: true,
      emailVerificationRequired: false,
      mailConfigured: true,
    ),
  );

  @override
  Future<Result<LoginOutcome>> login(String identifier, String password) async {
    loginCalls++;
    return const Ok(LoginMfaRequired());
  }

  @override
  Future<Result<Session>> completeMfaLogin(String code) async {
    mfaCodes.add(code);
    return mfaResults.removeAt(0);
  }

  @override
  Future<Result<Session>> currentSession() async =>
      const Err(UnauthorizedFailure('Signed out'));

  @override
  Future<void> discardPendingGoogleSignIn() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<void> _pumpSection(
  WidgetTester tester,
  _FakeProfileRepository repo,
) async {
  tester.view.physicalSize = const Size(430, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [profileRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: const Scaffold(body: SingleChildScrollView(child: MfaSection())),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts', () {
    late _CaptureAdapter adapter;
    late SecureCookieStore cookies;
    late ApiClient api;
    late ProfileRepositoryImpl profileRepo;
    late AuthRepositoryImpl authRepo;

    setUp(() {
      adapter = _CaptureAdapter();
      cookies = SecureCookieStore(_FakeSecureStorage());
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://example.invalid',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;
      api = ApiClient(cookieStore: cookies, dio: dio);
      profileRepo = ProfileRepositoryImpl(ProfileRemoteDataSource(api));
      authRepo = AuthRepositoryImpl(AuthRemoteDataSource(api));
    });

    test('status/enroll/verify exact paths, bodies and parsing', () async {
      adapter.responses.addAll([
        (
          200,
          jsonEncode({
            'configured': true,
            'enabled': false,
            'pending': true,
            'enabled_at': null,
            'recovery_codes_remaining': 0,
          }),
          const {},
        ),
        (
          200,
          jsonEncode({
            'otpauth_uri':
                'otpauth://totp/LeadTend:fixture%40example.com'
                '?secret=$_fixtureSecret&issuer=LeadTend'
                '&algorithm=SHA1&digits=6&period=30',
            'secret': _fixtureSecret,
            'expires_at': '2026-12-30T00:10:00Z',
          }),
          const {},
        ),
        (200, jsonEncode({'recovery_codes': _fixtureCodes}), const {}),
      ]);
      final status = await profileRepo.mfaStatus();
      expect(status.valueOrNull?.configured, isTrue);
      expect(status.valueOrNull?.pending, isTrue);
      expect(status.valueOrNull?.enabled, isFalse);
      final enrollment = await profileRepo.mfaEnroll();
      expect(enrollment.valueOrNull?.secret, _fixtureSecret);
      expect(
        enrollment.valueOrNull?.otpauthUri,
        startsWith('otpauth://totp/LeadTend:'),
      );
      final codes = await profileRepo.mfaEnrollVerify('123456');
      expect(codes.valueOrNull, _fixtureCodes);
      expect(adapter.calls.map((c) => (c.$1, c.$2)).toList(), [
        ('GET', '/api/v1/auth/mfa'),
        ('POST', '/api/v1/auth/mfa/enroll'),
        ('POST', '/api/v1/auth/mfa/enroll/verify'),
      ]);
      expect(adapter.calls[2].$3, {'code': '123456'});
    });

    test('disable/recovery proof bodies omit empty fields', () async {
      adapter.responses.addAll([
        (204, '', const {}),
        (200, jsonEncode({'recovery_codes': _fixtureCodes}), const {}),
      ]);
      final disabled = await profileRepo.mfaDisable(code: 'AAAAA-AAAAA');
      expect(disabled.failureOrNull, isNull);
      final codes = await profileRepo.mfaRegenerateRecoveryCodes(
        password: 'fixture-password',
      );
      expect(codes.valueOrNull, _fixtureCodes);
      expect(adapter.calls[0].$2, '/api/v1/auth/mfa/disable');
      expect(adapter.calls[0].$3, {'code': 'AAAAA-AAAAA'});
      expect(adapter.calls[1].$2, '/api/v1/auth/mfa/recovery-codes');
      expect(adapter.calls[1].$3, {'password': 'fixture-password'});
    });

    test('login mfa_required is a challenge, not a session', () async {
      adapter.responses.add((
        200,
        jsonEncode({'role_key': '', 'role_name': '', 'mfa_required': true}),
        const {
          'set-cookie': [
            'mfa_challenge=fixture-challenge; HttpOnly; SameSite=Lax; '
                'Path=/api/v1/auth; Max-Age=300; Secure',
          ],
        },
      ));
      final outcome = await authRepo.login('customer@example.com', 'pw');
      expect(outcome.valueOrNull, isA<LoginMfaRequired>());
      // No permissions fetch without a session.
      expect(adapter.calls, hasLength(1));
      expect(await cookies.cookieHeader(), contains('mfa_challenge='));
    });

    test('completeMfaLogin posts code and builds the session', () async {
      adapter.responses.addAll([
        (
          200,
          jsonEncode({
            'user': {
              'id': 'u1',
              'email': 'customer@example.com',
              'display_name': 'Test Customer',
              'email_verified': true,
              'has_password': true,
              'created_at': '2026-01-01T00:00:00Z',
            },
            'workspace': {
              'id': 'w1',
              'name': 'Acme',
              'slug': 'acme',
              'created_at': '2026-01-01T00:00:00Z',
            },
            'role': 'sales_member',
            'role_key': 'customer',
            'role_name': 'Customer',
            'mfa_required': false,
          }),
          const {},
        ),
        (200, jsonEncode({'permissions': <Object?>[]}), const {}),
      ]);
      final session = await authRepo.completeMfaLogin('123456');
      expect(session.valueOrNull?.user.id, 'u1');
      expect(adapter.calls.first.$1, 'POST');
      expect(adapter.calls.first.$2, '/api/v1/auth/login/mfa');
      expect(adapter.calls.first.$3, {'code': '123456'});
    });

    test('wrong-code 401 keeps cookies; ordinary 401 clears them', () async {
      await cookies.applySetCookieHeaders([
        'session=fixture-session; HttpOnly; Path=/',
        'mfa_challenge=fixture-challenge; HttpOnly; Path=/api/v1/auth',
      ]);
      adapter.responses.add((
        401,
        jsonEncode({
          'error': {
            'code': 'invalid_mfa_code',
            'message': 'That code is incorrect or has expired. Try again.',
          },
        }),
        const {},
      ));
      final wrong = await authRepo.completeMfaLogin('000000');
      expect(wrong.failureOrNull?.code, 'invalid_mfa_code');
      expect(await cookies.cookieHeader(), contains('mfa_challenge='));
      expect(await cookies.cookieHeader(), contains('session='));

      adapter.responses.add((
        401,
        jsonEncode({
          'error': {
            'code': 'unauthorized',
            'message': 'Authentication required',
          },
        }),
        const {},
      ));
      await api.getMap('/api/v1/auth/me');
      expect(await cookies.cookieHeader(), isNull);
    });

    test('code rules mirror server shapes', () {
      expect(MfaRules.isTotpCode('123456'), isTrue);
      expect(MfaRules.isTotpCode('12345'), isFalse);
      expect(MfaRules.isRecoveryCode('AAAAA-AAAAA'), isTrue);
      expect(MfaRules.isRecoveryCode('aaaaa aaaaa'), isTrue);
      expect(MfaRules.isRecoveryCode('AAAAA-AAA1A'), isFalse);
      expect(MfaRules.isSecondFactorCode('123456'), isTrue);
    });
  });

  group('mfa section widget', () {
    testWidgets('not configured: honest notice, no setup button', (
      tester,
    ) async {
      final repo = _FakeProfileRepository()
        ..status = const MfaStatus(
          configured: false,
          enabled: false,
          pending: false,
          recoveryCodesRemaining: 0,
        );
      await _pumpSection(tester, repo);
      expect(repo.statusCalls, 1);
      expect(find.textContaining('not available on this server'), findsOne);
      expect(find.byKey(const Key('mfa-setup-button')), findsNothing);
    });

    testWidgets('enroll retries once after step-up, secret and recovery '
        'codes shown once, Back cannot discard them', (tester) async {
      final repo = _FakeProfileRepository()
        ..enrollResults.addAll([
          const Err(
            ForbiddenFailure(
              'Please re-enter your password or authenticator code '
              'to continue.',
              code: 'step_up_required',
            ),
          ),
          Ok(
            MfaEnrollment(
              secret: _fixtureSecret,
              otpauthUri: 'otpauth://totp/LeadTend:fixture',
              expiresAt: DateTime.utc(2026, 12, 30, 0, 10),
            ),
          ),
        ]);
      await _pumpSection(tester, repo);
      await tester.tap(find.byKey(const Key('mfa-setup-button')));
      await tester.pumpAndSettle();
      // Step-up prompt.
      await tester.enterText(
        find.byKey(const Key('mfa-proof-password')),
        'fixture-password',
      );
      await tester.tap(find.byKey(const Key('mfa-proof-confirm')));
      await tester.pumpAndSettle();
      expect(repo.stepUpCalls, 1);
      expect(find.byKey(const Key('mfa-enroll-secret')), findsOneWidget);
      expect(find.text(_fixtureSecret), findsOneWidget);
      // Back cannot discard the one-time secret.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mfa-enroll-secret')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('mfa-enroll-code')),
        '123456',
      );
      await tester.tap(find.byKey(const Key('mfa-enroll-verify')));
      await tester.pumpAndSettle();
      expect(repo.verifyCalls, ['123456']);
      expect(find.byKey(const Key('mfa-recovery-codes')), findsOneWidget);
      expect(find.textContaining('AAAAA-AAAAA'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mfa-recovery-codes')), findsOneWidget);
      await tester.tap(find.byKey(const Key('mfa-recovery-done')));
      await tester.pumpAndSettle();
      expect(find.textContaining('is on for your account'), findsOne);
    });

    testWidgets('enabled: regenerate and disable need proof', (tester) async {
      final repo = _FakeProfileRepository()
        ..status = MfaStatus(
          configured: true,
          enabled: true,
          pending: false,
          enabledAt: DateTime.utc(2026, 12),
          recoveryCodesRemaining: 7,
        );
      await _pumpSection(tester, repo);
      expect(find.textContaining('7 recovery codes left'), findsOne);
      await tester.tap(find.byKey(const Key('mfa-recovery-button')));
      await tester.pumpAndSettle();
      // Empty proof is refused client-side, mirroring the server.
      await tester.tap(find.byKey(const Key('mfa-proof-confirm')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter your password'), findsOne);
      expect(repo.regenerateCalls, isEmpty);
      await tester.enterText(find.byKey(const Key('mfa-proof-code')), '123456');
      await tester.tap(find.byKey(const Key('mfa-proof-confirm')));
      await tester.pumpAndSettle();
      expect(repo.regenerateCalls.single.code, '123456');
      expect(find.byKey(const Key('mfa-recovery-codes')), findsOneWidget);
      await tester.tap(find.byKey(const Key('mfa-recovery-done')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('mfa-disable-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('mfa-proof-password')),
        'fixture-password',
      );
      await tester.tap(find.byKey(const Key('mfa-proof-confirm')));
      await tester.pumpAndSettle();
      expect(repo.disableCalls.single.password, 'fixture-password');
      expect(find.byKey(const Key('mfa-setup-button')), findsOneWidget);
    });
  });

  group('login second factor', () {
    testWidgets('password then code; wrong code stays on challenge', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeAuthRepository()
        ..mfaResults.addAll([
          const Err(
            UnauthorizedFailure(
              'That code is incorrect or has expired. Try again.',
              code: 'invalid_mfa_code',
            ),
          ),
          const Ok(_FakeAuthRepository._session),
        ]);
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
          GoRoute(path: '/register', builder: (_, _) => const Scaffold()),
          GoRoute(
            path: '/forgot-password',
            builder: (_, _) => const Scaffold(),
          ),
          GoRoute(
            path: '/accept-invitation',
            builder: (_, _) => const Scaffold(),
          ),
          GoRoute(path: '/services', builder: (_, _) => const Scaffold()),
          GoRoute(path: '/book', builder: (_, _) => const Scaffold()),
          GoRoute(path: '/welcome', builder: (_, _) => const Scaffold()),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp.router(
            theme: LtTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login-identifier')),
        'customer@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login-password')),
        'fixture-password',
      );
      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pumpAndSettle();
      expect(repo.loginCalls, 1);
      expect(find.byKey(const Key('login-mfa-code')), findsOneWidget);
      expect(find.byKey(const Key('login-password')), findsNothing);

      await tester.enterText(find.byKey(const Key('login-mfa-code')), '000000');
      await tester.tap(find.byKey(const Key('login-mfa-submit')));
      await tester.pumpAndSettle();
      expect(repo.mfaCodes, ['000000']);
      expect(find.textContaining('incorrect or has expired'), findsOne);
      expect(find.byKey(const Key('login-mfa-code')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('login-mfa-code')), '123456');
      await tester.tap(find.byKey(const Key('login-mfa-submit')));
      await tester.pumpAndSettle();
      expect(repo.mfaCodes, ['000000', '123456']);
    });
  });
}
