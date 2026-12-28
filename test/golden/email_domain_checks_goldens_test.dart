@Tags(['golden'])
library;

// Golden screenshots of email domain checks in the honest
// empty state: the fixture repository returns no checks and
// no checklist, exactly like a workspace that has recorded
// nothing yet. No fixture rows are invented for goldens.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/repositories/email_domain_checks_repository.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/pages/email_domain_checks_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyRepository implements EmailDomainChecksRepository {
  @override
  Future<Result<EmailDomainCheckList>> list() async =>
      const Ok(EmailDomainCheckList(checks: [], checklist: []));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/email-domain-checks',
    routes: [
      GoRoute(
        path: '/crm/email-domain-checks',
        builder: (_, _) => const Scaffold(body: EmailDomainChecksPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      emailDomainChecksRepositoryProvider.overrideWithValue(_EmptyRepository()),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.emailDomainChecksView, scope: 'all'),
            GrantedPermission(key: Perm.emailDomainChecksManage, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      routerConfig: router,
    ),
  );
}

void main() {
  setUpAll(loadGoldenFonts);

  Future<void> shot(
    WidgetTester tester,
    String name, {
    required Size size,
    required bool light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(light: light));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('No email domain checks yet'), findsOneWidget);
    expect(find.textContaining('not live-verified'), findsWidgets);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('email domain checks dark mobile', (tester) async {
    await shot(
      tester,
      'email-domain-checks-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('email domain checks light mobile', (tester) async {
    await shot(
      tester,
      'email-domain-checks-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('email domain checks dark desktop', (tester) async {
    await shot(
      tester,
      'email-domain-checks-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('email domain checks light desktop', (tester) async {
    await shot(
      tester,
      'email-domain-checks-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
