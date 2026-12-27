@Tags(['golden'])
library;

// Golden screenshots of real UI (no fake data). Generated locally with
// `flutter test --update-goldens --tags golden` and excluded from CI
// (--exclude-tags golden) so platform font differences cannot flake CI.
// The generated PNGs are copied to docs/screenshots for the README.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:leadtend_app/features/auth/presentation/pages/register_page.dart';

final class _ScreenshotAuthRepository implements AuthRepository {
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
  Future<Result<Session>> login(String i, String p) async =>
      const Err(UnauthorizedFailure('Signed out'));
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
  }) async =>
      const Err(ValidationFailure('not used'));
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
  }) async =>
      const Ok(null);
  @override
  Future<Result<void>> requestPasswordReset(String email) async =>
      const Ok(null);
  @override
  Future<Result<void>> resetPassword(String t, String p) async =>
      const Ok(null);
  @override
  Future<Result<void>> verifyEmail(String token) async => const Ok(null);
  @override
  Future<Result<void>> resendVerification(String email) async => const Ok(null);
  @override
  Future<Result<List<Workspace>>> workspaces() async => const Ok([]);
  @override
  Future<Result<Session>> switchWorkspace(String id) async =>
      const Err(UnauthorizedFailure('Signed out'));
}

Widget _harness(String initial) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
      GoRoute(path: '/forgot-password', builder: (_, __) => const Scaffold()),
      GoRoute(path: '/services', builder: (_, __) => const Scaffold()),
      GoRoute(path: '/legal/:key', builder: (_, __) => const Scaffold()),
    ],
  );
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(_ScreenshotAuthRepository()),
    ],
    child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
  );
}

Future<void> _loadRealFonts() async {
  // Golden tests default to the Ahem block font; load Roboto + icons from
  // the Flutter SDK cache when available so screenshots are readable.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/workspace/.tools/flutter';
  final fonts = <String, List<String>>{
    'Roboto': [
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf',
    ],
    'MaterialIcons': [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    var added = false;
    for (final path in entry.value) {
      final file = File(path);
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
        added = true;
      }
    }
    if (added) await loader.load();
  }
}

void main() {
  setUpAll(_loadRealFonts);

  testWidgets('login screenshot', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness('/login'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LoginPage),
      matchesGoldenFile('goldens/login-mobile.png'),
    );
  });

  testWidgets('register screenshot', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness('/register'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(RegisterPage),
      matchesGoldenFile('goldens/register-mobile.png'),
    );
  });
}
