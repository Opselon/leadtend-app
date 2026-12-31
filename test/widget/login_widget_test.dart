// Widget tests use fake repositories only — never the real API.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:material_ui/material_ui.dart';

final class FakeAuthRepository implements AuthRepository {
  @override
  Future<Result<Session>> acceptInvitation({
    required String token,
    String? displayName,
    String? password,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) => throw UnimplementedError();
  FakeAuthRepository({this.loginFailure});
  final Failure? loginFailure;
  int loginCalls = 0;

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
      permissions: [GrantedPermission(key: Perm.ordersView, scope: 'own')],
    ),
  );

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
  Future<Result<LoginOutcome>> login(String identifier, String password) async {
    loginCalls++;
    if (loginFailure != null) return Err(loginFailure!);
    return const Ok(LoginSignedIn(_session));
  }

  @override
  Future<Result<Session>> currentSession() async =>
      const Err(UnauthorizedFailure('Signed out'));

  @override
  Future<Result<Session>> completeMfaLogin(String code) =>
      throw UnimplementedError();
  @override
  Future<Result<Uri>> beginGoogleSignIn() => throw UnimplementedError();
  @override
  Future<Result<LoginOutcome>> exchangeGoogleCode(String code) =>
      throw UnimplementedError();
  @override
  Future<bool> hasPendingGoogleSignIn() async => false;
  @override
  Future<void> discardPendingGoogleSignIn() async {}
  @override
  Future<Result<RegisterOutcome>> register({
    required String email,
    required String password,
    required String displayName,
    String? workspaceName,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) async => const Err(ValidationFailure('not used'));

  @override
  Future<Result<void>> logout() async => const Ok(null);
  @override
  Future<Result<void>> logoutAll() async => const Ok(null);
  @override
  Future<Result<List<UserSessionInfo>>> sessions() async => const Ok([]);
  @override
  Future<Result<void>> revokeSession(String id) async => const Ok(null);
  @override
  Future<Result<void>> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async => const Ok(null);
  @override
  Future<Result<void>> requestPasswordReset(String email) async =>
      const Ok(null);
  @override
  Future<Result<void>> resetPassword(String token, String newPassword) async =>
      const Ok(null);
  @override
  Future<Result<void>> verifyEmail(String token) async => const Ok(null);
  @override
  Future<Result<void>> resendVerification(String email) async => const Ok(null);
  @override
  Future<Result<List<Workspace>>> workspaces() async => const Ok([]);
  @override
  Future<Result<Workspace>> createWorkspace({
    required String name,
    String? slug,
  }) async => const Err(UnauthorizedFailure('Signed out'));

  @override
  Future<Result<Session>> switchWorkspace(String workspaceId) async =>
      const Ok(_session);
}

Widget harness(FakeAuthRepository repository) {
  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/services', builder: (_, _) => const Scaffold()),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [authRepositoryProvider.overrideWithValue(repository)],
    child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
  );
}

void main() {
  testWidgets('login validation blocks empty submit', (tester) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(harness(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email or username.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(repository.loginCalls, 0);
  });

  testWidgets('login failure shows backend message', (tester) async {
    final repository = FakeAuthRepository(
      loginFailure: const UnauthorizedFailure('Invalid credentials'),
    );
    await tester.pumpWidget(harness(repository));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('login-identifier')),
      'customer@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'wrong-password',
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Invalid credentials'), findsOneWidget);
    expect(repository.loginCalls, 1);
  });

  testWidgets('login page offers register and services', (tester) async {
    await tester.pumpWidget(harness(FakeAuthRepository()));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Browse services & pricing'), findsOneWidget);
  });
}
