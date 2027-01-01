// Large-text layout on the account settings and sign-in
// dialogs — change password, active sessions, sign out,
// sign out everywhere, create workspace, and the honest
// Google sign-in fallback on platforms without native
// completion: each is opened through its real production
// control and must render without overflow at accessibility
// text sizes on a narrow phone and on desktop, in both
// themes, and pass the tap-target and labeled-target
// guidelines.
//
// Fixture rows are test-only (example.com account, long
// workspace and session names so wrapping is exercised); no
// real customer data and no network. Dependencies: the
// settings and login pages plus their providers/repository,
// overridden here.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:leadtend_app/features/settings/presentation/pages/settings_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

const _workspace = Workspace(
  id: 'workspace-1',
  name: 'Example International Business Services Limited',
  slug: 'example-international-business-services',
);

const _session = Session(
  user: AppUser(
    id: 'user-1',
    email: 'customer.with.a.long.address@example.com',
    displayName: 'Example Customer With A Long Display Name',
    emailVerified: true,
  ),
  workspace: _workspace,
  role: 'sales_member',
  roleKey: 'customer',
  roleName: 'Customer',
  capabilities: Capabilities(
    roleKey: 'customer',
    roleName: 'Customer',
    permissions: [
      GrantedPermission(key: 'workspace.create', scope: 'own'),
      GrantedPermission(key: 'customer.profile.view', scope: 'own'),
    ],
  ),
);

Widget _app(Widget page, {required bool light, required double scale}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(_session),
      authRepositoryProvider.overrideWithValue(_FixtureAuthRepository()),
    ],
    child: MaterialApp(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      home: Scaffold(body: page),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

final class _FixtureAuthRepository extends Fake implements AuthRepository {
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
  Future<Result<List<UserSessionInfo>>> sessions() async => Ok([
    UserSessionInfo(
      id: 'session-1',
      workspaceName: _workspace.name,
      createdAt: DateTime.utc(2026, 12, 1, 10),
      expiresAt: DateTime.utc(2027, 1, 30, 10),
      current: true,
      userAgent:
          'Mozilla/5.0 (fixture browser with a long user agent string '
          'that must wrap in full)',
    ),
    UserSessionInfo(
      id: 'session-2',
      workspaceName: _workspace.name,
      createdAt: DateTime.utc(2026, 11, 15, 9),
      expiresAt: DateTime.utc(2027, 1, 14, 9),
      current: false,
      userAgent:
          'Mozilla/5.0 (another fixture browser with a long user '
          'agent string that must wrap in full)',
    ),
  ]);

  @override
  Future<Result<List<Workspace>>> workspaces() async => const Ok([_workspace]);
}

typedef _DialogProbe = ({
  String name,
  Widget Function() page,
  String opener,
  String marker,
});

void main() {
  setUpAll(loadGoldenFonts);

  final probes = <_DialogProbe>[
    (
      name: 'change password',
      page: SettingsPage.new,
      opener: 'Change password',
      marker: 'New password (at least 8 characters)',
    ),
    (
      name: 'active sessions',
      page: SettingsPage.new,
      opener: 'Active sessions',
      marker: 'This device',
    ),
    (
      name: 'sign out everywhere confirm',
      page: SettingsPage.new,
      opener: 'Sign out everywhere',
      marker: 'Sign out everywhere?',
    ),
    (
      name: 'sign out confirm',
      page: SettingsPage.new,
      opener: 'Sign out',
      marker: 'Sign out?',
    ),
    (
      name: 'create workspace',
      page: SettingsPage.new,
      opener: 'Create workspace',
      marker: 'You become the owner of the new workspace.',
    ),
    (
      name: 'Google sign-in fallback',
      page: LoginPage.new,
      opener: 'Continue with Google',
      marker: 'Google sign-in',
    ),
  ];

  for (final probe in probes) {
    group('${probe.name} dialog at large text', () {
      Future<void> pumpDialog(
        WidgetTester tester, {
        required bool light,
        required double scale,
        Size size = const Size(360, 4000),
      }) async {
        // The Google fallback dialog is the Windows/desktop path;
        // the test host otherwise reports Android.
        if (probe.name == 'Google sign-in fallback') {
          debugDefaultTargetPlatformOverride = TargetPlatform.windows;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
        }
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_app(probe.page(), light: light, scale: scale));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        final opener = find.text(probe.opener).last;
        await tester.ensureVisible(opener);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(opener);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        expect(
          find.byWidgetPredicate(
            (widget) => widget is AlertDialog || widget is SimpleDialog,
          ),
          findsOneWidget,
          reason: '${probe.name} dialog did not open',
        );
        expect(
          find.textContaining(probe.marker),
          findsWidgets,
          reason: '${probe.name} marker "${probe.marker}" missing',
        );
      }

      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await pumpDialog(tester, light: light, scale: scale);
              expect(
                tester.takeException(),
                isNull,
                reason: '${probe.name} dialog overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await pumpDialog(
          tester,
          light: false,
          scale: 2,
          size: const Size(1280, 4000),
        );
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpDialog(tester, light: true, scale: 1.3);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
