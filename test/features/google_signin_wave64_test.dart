// Wave 64: native Google sign-in (backend ADR 0064). PKCE vector
// (RFC 7636 Appendix B), deep-link parsing, pending-verifier store,
// payload contract for begin/exchange (exact start URL, exact
// exchange body, cookie capture, MFA outcome, no-pending refusal),
// widget flow (success lands signed-in, failure/link_required/
// cancelled messages, MFA step, Windows fallback), and the
// Android/iOS manifest audit. Fixture codes are obviously fake.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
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
import 'package:leadtend_app/features/auth/data/datasources/google_pkce.dart';
import 'package:leadtend_app/features/auth/data/datasources/pending_google_sign_in_store.dart';
import 'package:leadtend_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:leadtend_app/features/auth/domain/entities/google_sign_in.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/domain/repositories/google_deep_link_source.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:material_ui/material_ui.dart';

const _rfcVerifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
const _rfcChallenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';
final _fixtureCode = 'a1' * 32; // 64 hex chars, obviously fake.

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

const _session = Session(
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
    permissions: [GrantedPermission(key: Perm.ordersView, scope: 'own')],
  ),
);

final class _FakeAuthRepository implements AuthRepository {
  bool pending = false;
  int beginCalls = 0;
  int exchangeCalls = 0;
  final List<String> calls = [];
  Result<LoginOutcome> exchangeResult = const Ok(LoginSignedIn(_session));

  @override
  Future<Result<AuthProviders>> providers() async => const Ok(
    AuthProviders(
      passwordEnabled: true,
      googleEnabled: true,
      registrationEnabled: true,
      emailVerificationRequired: false,
      mailConfigured: true,
    ),
  );

  @override
  Future<Result<Session>> currentSession() async =>
      const Err(UnauthorizedFailure('Signed out'));

  @override
  Future<Result<Uri>> beginGoogleSignIn() async {
    beginCalls++;
    pending = true;
    return Ok(
      Uri.parse(
        'https://leadtend.tech/api/v1/auth/google/start'
        '?client=app&code_challenge=$_rfcChallenge',
      ),
    );
  }

  @override
  Future<Result<LoginOutcome>> exchangeGoogleCode(String code) async {
    exchangeCalls++;
    pending = false;
    return exchangeResult;
  }

  @override
  Future<bool> hasPendingGoogleSignIn() async => pending;

  @override
  Future<void> discardPendingGoogleSignIn() async {
    calls.add('discard');
    pending = false;
  }

  @override
  Future<Result<LoginOutcome>> login(String identifier, String password) async {
    calls.add('login');
    return const Err(UnauthorizedFailure('Invalid credentials'));
  }

  @override
  Future<Result<Session>> completeMfaLogin(String code) async {
    calls.add('mfa');
    return const Ok(_session);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

final class _FakeDeepLinkSource implements GoogleDeepLinkSource {
  final StreamController<Uri> controller = StreamController<Uri>.broadcast();
  Uri? initial;

  @override
  Future<Uri?> initialLink() async => initial;

  @override
  Stream<Uri> get links => controller.stream;

  void emit(String link) => controller.add(Uri.parse(link));
}

class _HarnessApp extends ConsumerStatefulWidget {
  const _HarnessApp();
  @override
  ConsumerState<_HarnessApp> createState() => _HarnessAppState();
}

class _HarnessAppState extends ConsumerState<_HarnessApp> {
  final _refresh = ValueNotifier<int>(0);
  late final GoRouter _router = GoRouter(
    initialLocation: '/login',
    refreshListenable: _refresh,
    redirect: (context, state) {
      final signedIn = ref.read(authControllerProvider) is AuthSignedIn;
      if (signedIn && state.matchedLocation == '/login') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(
        path: '/home',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('Home signed in'))),
      ),
      GoRoute(path: '/register', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/services', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/book', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/welcome', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/accept-invitation', builder: (_, _) => const Scaffold()),
    ],
  );

  @override
  void dispose() {
    _refresh.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (_, _) => _refresh.value++);
    return MaterialApp.router(theme: LtTheme.dark(), routerConfig: _router);
  }
}

Widget _harness(
  _FakeAuthRepository repository,
  _FakeDeepLinkSource source,
  List<Uri> launched,
) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    authRepositoryProvider.overrideWithValue(repository),
    googleDeepLinkSourceProvider.overrideWithValue(source),
    externalUrlLauncherProvider.overrideWithValue((uri) async {
      launched.add(uri);
      return true;
    }),
  ],
  child: const _HarnessApp(),
);

void main() {
  group('PKCE', () {
    test('RFC 7636 Appendix B vector', () {
      expect(pkceChallengeForVerifier(_rfcVerifier), _rfcChallenge);
    });

    test('generated pair is unreserved, sized, and consistent', () {
      final pair = generatePkcePair(Random(7));
      expect(pair.verifier.length, inInclusiveRange(43, 128));
      expect(RegExp(r'^[A-Za-z0-9\-._~]+$').hasMatch(pair.verifier), isTrue);
      expect(pair.challenge.length, 43);
      expect(pair.challenge.contains('='), isFalse);
      expect(pair.challenge, pkceChallengeForVerifier(pair.verifier));
    });
  });

  group('deep-link parsing', () {
    test('valid code', () {
      final link = parseGoogleDeepLink(
        Uri.parse('tech.leadtend.app://auth?code=$_fixtureCode'),
      );
      expect(link, isA<GoogleDeepLinkCode>());
      expect((link! as GoogleDeepLinkCode).code, _fixtureCode);
    });

    test('every stable error code maps', () {
      const expected = {
        'link_required': GoogleSignInError.linkRequired,
        'google_cancelled': GoogleSignInError.cancelled,
        'google_failed': GoogleSignInError.failed,
        'google_disabled': GoogleSignInError.disabled,
        'email_unverified': GoogleSignInError.emailUnverified,
        'registration_closed': GoogleSignInError.registrationClosed,
        'no_workspace': GoogleSignInError.noWorkspace,
      };
      for (final entry in expected.entries) {
        final link = parseGoogleDeepLink(
          Uri.parse('tech.leadtend.app://auth?error=${entry.key}'),
        );
        expect(link, isA<GoogleDeepLinkError>(), reason: entry.key);
        expect((link! as GoogleDeepLinkError).error, entry.value);
        expect(googleSignInErrorMessage(entry.value), isNotEmpty);
      }
    });

    test('wrong scheme or host is not ours', () {
      expect(
        parseGoogleDeepLink(
          Uri.parse('https://leadtend.tech/auth?code=$_fixtureCode'),
        ),
        isNull,
      );
      expect(
        parseGoogleDeepLink(
          Uri.parse('tech.leadtend.app://other?code=$_fixtureCode'),
        ),
        isNull,
      );
      expect(
        parseGoogleDeepLink(Uri.parse('other.app://auth?code=$_fixtureCode')),
        isNull,
      );
    });

    test('both params, neither, malformed code, unknown error', () {
      for (final link in [
        'tech.leadtend.app://auth?code=$_fixtureCode&error=google_failed',
        'tech.leadtend.app://auth',
        'tech.leadtend.app://auth?code=abc123',
        'tech.leadtend.app://auth?code=${'g' * 64}',
        'tech.leadtend.app://auth?code=${'a' * 63}',
        'tech.leadtend.app://auth?code=${'a' * 65}',
        'tech.leadtend.app://auth?error=surprise',
        'tech.leadtend.app://auth/extra?code=$_fixtureCode',
      ]) {
        expect(
          parseGoogleDeepLink(Uri.parse(link)),
          isA<GoogleDeepLinkInvalid>(),
          reason: link,
        );
      }
    });

    test('link_required guidance names Account & security', () {
      final message = googleSignInErrorMessage(GoogleSignInError.linkRequired);
      expect(message, contains('already exists'));
      expect(message, contains('email and password'));
      expect(message, contains('Account & security'));
    });
  });

  group('pending verifier store', () {
    test('save/read, expiry, corrupt entry, clear', () async {
      final storage = _FakeSecureStorage();
      var now = DateTime.utc(2026, 12, 30, 12);
      final store = PendingGoogleSignInStore(storage, () => now);
      expect(await store.read(), isNull);

      await store.save(_rfcVerifier);
      expect(await store.read(), _rfcVerifier);

      now = now.add(PendingGoogleSignInStore.ttl);
      expect(await store.read(), isNull, reason: 'expired at TTL');
      expect(storage.values, isEmpty, reason: 'expired entry removed');

      storage.values['leadtend.google_signin_pending.v1'] = 'not json';
      expect(await store.read(), isNull);
      expect(storage.values, isEmpty, reason: 'corrupt entry removed');

      await store.save(_rfcVerifier);
      await store.clear();
      expect(await store.read(), isNull);
    });
  });

  group('payload contract', () {
    late _CaptureAdapter adapter;
    late SecureCookieStore cookies;
    late PendingGoogleSignInStore pending;
    late AuthRepositoryImpl repo;

    setUp(() {
      adapter = _CaptureAdapter();
      cookies = SecureCookieStore(_FakeSecureStorage());
      pending = PendingGoogleSignInStore(_FakeSecureStorage());
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://leadtend.tech',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;
      final api = ApiClient(cookieStore: cookies, dio: dio);
      repo = AuthRepositoryImpl(
        AuthRemoteDataSource(api),
        pendingGoogleStore: pending,
        pkceGenerator: () =>
            const PkcePair(verifier: _rfcVerifier, challenge: _rfcChallenge),
      );
    });

    Map<String, Object?> sessionJson({required bool mfa}) => {
      'user': {
        'id': 'u1',
        'email': 'customer@example.com',
        'display_name': 'Test Customer',
        'email_verified': true,
        'has_password': true,
      },
      'workspace': {'id': 'w1', 'name': 'Acme', 'slug': 'acme'},
      'role': 'sales_member',
      'role_key': 'customer',
      'role_name': 'Customer',
      'mfa_required': mfa,
    };

    test('begin builds exact start URL and persists verifier', () async {
      final result = await repo.beginGoogleSignIn();
      expect(
        result.valueOrNull.toString(),
        'https://leadtend.tech/api/v1/auth/google/start'
        '?client=app&code_challenge=$_rfcChallenge',
      );
      expect(await pending.read(), _rfcVerifier);
      expect(adapter.calls, isEmpty, reason: 'begin is local only');
    });

    test('exchange posts code+verifier, captures session cookie', () async {
      await repo.beginGoogleSignIn();
      adapter.responses.addAll([
        (
          200,
          jsonEncode(sessionJson(mfa: false)),
          const {
            'set-cookie': ['session=fixture-session; HttpOnly; Path=/; Secure'],
          },
        ),
        (200, jsonEncode({'permissions': <Object?>[]}), const {}),
      ]);
      final outcome = await repo.exchangeGoogleCode(_fixtureCode);
      expect(outcome.valueOrNull, isA<LoginSignedIn>());
      expect((outcome.valueOrNull! as LoginSignedIn).session.user.id, 'u1');
      expect(adapter.calls.first.$1, 'POST');
      expect(adapter.calls.first.$2, '/api/v1/auth/google/exchange');
      expect(adapter.calls.first.$3, {
        'code': _fixtureCode,
        'code_verifier': _rfcVerifier,
      });
      expect(await cookies.cookieHeader(), contains('session='));
      expect(await pending.read(), isNull, reason: 'verifier cleared');
    });

    test('exchange mfa_required is a challenge, not a session', () async {
      await repo.beginGoogleSignIn();
      adapter.responses.add((
        200,
        jsonEncode({'role_key': '', 'role_name': '', 'mfa_required': true}),
        const {
          'set-cookie': [
            'mfa_challenge=fixture-challenge; HttpOnly; '
                'Path=/api/v1/auth; Max-Age=300; Secure',
          ],
        },
      ));
      final outcome = await repo.exchangeGoogleCode(_fixtureCode);
      expect(outcome.valueOrNull, isA<LoginMfaRequired>());
      expect(adapter.calls, hasLength(1), reason: 'no permissions fetch');
      expect(await cookies.cookieHeader(), contains('mfa_challenge='));
    });

    test('exchange without pending flow never hits the network', () async {
      final outcome = await repo.exchangeGoogleCode(_fixtureCode);
      expect(outcome.failureOrNull, isA<ValidationFailure>());
      expect(adapter.calls, isEmpty);
    });

    test('rejected exchange clears verifier; retry needs new flow', () async {
      await repo.beginGoogleSignIn();
      adapter.responses.add((
        401,
        jsonEncode({
          'error': {'code': 'invalid_code', 'message': 'Invalid code.'},
        }),
        const {},
      ));
      final first = await repo.exchangeGoogleCode(_fixtureCode);
      expect(first.failureOrNull, isA<UnauthorizedFailure>());
      expect(await pending.read(), isNull);
      final second = await repo.exchangeGoogleCode(_fixtureCode);
      expect(second.failureOrNull, isA<ValidationFailure>());
      expect(adapter.calls, hasLength(1), reason: 'no second HTTP call');
    });
  });

  group('widget flow', () {
    late _FakeAuthRepository repository;
    late _FakeDeepLinkSource source;
    late List<Uri> launched;

    setUp(() {
      repository = _FakeAuthRepository();
      source = _FakeDeepLinkSource();
      launched = [];
    });

    tearDown(() async {
      debugDefaultTargetPlatformOverride = null;
      await source.controller.close();
    });

    testWidgets('tap opens system browser and waits for callback', (
      tester,
    ) async {
      await tester.pumpWidget(_harness(repository, source, launched));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('login-google')));
      await tester.tap(find.byKey(const Key('login-google')));
      await tester.pumpAndSettle();
      expect(repository.beginCalls, 1);
      expect(launched, hasLength(1));
      expect(launched.single.queryParameters['client'], 'app');
      expect(launched.single.queryParameters['code_challenge'], _rfcChallenge);
      expect(
        find.textContaining('Finish signing in with Google'),
        findsOneWidget,
      );
    });

    testWidgets('exchange success lands signed-in', (tester) async {
      repository.pending = true;
      await tester.pumpWidget(_harness(repository, source, launched));
      await tester.pumpAndSettle();
      source.emit('tech.leadtend.app://auth?code=$_fixtureCode');
      await tester.pumpAndSettle();
      expect(repository.exchangeCalls, 1);
      expect(find.text('Home signed in'), findsOneWidget);
    });

    testWidgets('exchange failure shows expired-link error', (tester) async {
      repository
        ..pending = true
        ..exchangeResult = const Err(UnauthorizedFailure('Invalid code.'));
      await tester.pumpWidget(_harness(repository, source, launched));
      await tester.pumpAndSettle();
      source.emit('tech.leadtend.app://auth?code=$_fixtureCode');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('expired or was already used'),
        findsOneWidget,
      );
      expect(find.text('Home signed in'), findsNothing);
    });

    testWidgets('link_required deep link shows guidance', (tester) async {
      repository.pending = true;
      await tester.pumpWidget(_harness(repository, source, launched));
      await tester.pumpAndSettle();
      source.emit('tech.leadtend.app://auth?error=link_required');
      await tester.pumpAndSettle();
      expect(find.textContaining('already exists'), findsOneWidget);
      expect(find.textContaining('Account & security'), findsOneWidget);
      expect(repository.exchangeCalls, 0);
      expect(repository.pending, isFalse, reason: 'pending discarded');
    });

    testWidgets('cancelled deep link is gentle', (tester) async {
      repository.pending = true;
      await tester.pumpWidget(_harness(repository, source, launched));
      await tester.pumpAndSettle();
      source.emit('tech.leadtend.app://auth?error=google_cancelled');
      await tester.pumpAndSettle();
      expect(find.textContaining('was cancelled'), findsOneWidget);
    });

    testWidgets('MFA-required outcome shows the MFA step', (tester) async {
      repository
        ..pending = true
        ..exchangeResult = const Ok(LoginMfaRequired());
      await tester.pumpWidget(_harness(repository, source, launched));
      await tester.pumpAndSettle();
      source.emit('tech.leadtend.app://auth?code=$_fixtureCode');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login-mfa-code')), findsOneWidget);
      expect(find.byKey(const Key('login-mfa-submit')), findsOneWidget);
    });

    testWidgets('code link without pending flow is never exchanged', (
      tester,
    ) async {
      repository.pending = false;
      await tester.pumpWidget(_harness(repository, source, launched));
      await tester.pumpAndSettle();
      source.emit('tech.leadtend.app://auth?code=$_fixtureCode');
      await tester.pumpAndSettle();
      expect(repository.exchangeCalls, 0);
      expect(find.textContaining('could not be verified'), findsOneWidget);
    });

    testWidgets('Windows tap explains fallback, starts nothing', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await tester.pumpWidget(_harness(repository, source, launched));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('login-google')));
      await tester.tap(find.byKey(const Key('login-google')));
      await tester.pumpAndSettle();
      expect(find.textContaining('not available on Windows'), findsOneWidget);
      expect(find.text('Open website'), findsOneWidget);
      expect(repository.beginCalls, 0);
      expect(launched, isEmpty);
      await tester.tap(find.text('Stay here'));
      await tester.pumpAndSettle();
      // Must reset before the test body ends: the binding verifies
      // debug vars before tearDown runs.
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('switching sign-in method abandons Google flow (Codex P2)', () {
    test('password login discards pending Google flow first', () async {
      final repository = _FakeAuthRepository()..pending = true;
      final container = ProviderContainer(
        retry: noProviderRetry,
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      await container
          .read(authControllerProvider.notifier)
          .login('customer@example.com', 'fixture-password');
      expect(repository.calls, ['discard', 'login']);
      expect(repository.pending, isFalse);
    });

    test('MFA completion discards pending Google flow first', () async {
      final repository = _FakeAuthRepository()..pending = true;
      final container = ProviderContainer(
        retry: noProviderRetry,
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      await container
          .read(authControllerProvider.notifier)
          .completeMfaLogin('123456');
      expect(repository.calls, ['discard', 'mfa']);
      expect(repository.pending, isFalse);
    });
  });

  group('manifest audit', () {
    test('Android: only INTERNET+USE_BIOMETRIC, cleartext off, callback', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      final permissions = RegExp(
        r'android:name="android\.permission\.([A-Z_]+)"',
      ).allMatches(manifest).map((m) => m.group(1)).toSet();
      expect(permissions, {'INTERNET', 'USE_BIOMETRIC'});
      expect(manifest, contains('android:usesCleartextTraffic="false"'));
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:launchMode="singleTop"'));
      expect(manifest, contains('android:name="flutter_deeplinking_enabled"'));
      expect(manifest, contains('android:value="false"'));
      expect(manifest, contains('android.intent.action.VIEW'));
      expect(manifest, contains('android.intent.category.DEFAULT'));
      expect(manifest, contains('android.intent.category.BROWSABLE'));
      expect(manifest, contains('android:scheme="tech.leadtend.app"'));
      expect(manifest, contains('android:host="auth"'));
    });

    test('iOS: URL scheme registered for the callback', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, contains('CFBundleURLTypes'));
      expect(plist, contains('CFBundleURLSchemes'));
      expect(plist, contains('<string>tech.leadtend.app</string>'));
    });
  });
}
