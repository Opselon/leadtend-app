@Tags(['golden'])
library;

// Golden screenshots of email templates with clearly-fixture
// test data (test only, never in app code): one active template
// with subject and server-extracted variables, one inactive
// template with no subject.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/repositories/email_templates_repository.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/pages/email_templates_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FixtureEmailTemplatesRepository
    implements EmailTemplatesRepository {
  @override
  Future<Result<List<EmailTemplate>>> list() async => Ok([
    EmailTemplate(
      id: 'fixture-1',
      workspaceId: 'fixture-workspace',
      name: 'Welcome email',
      subject: 'Welcome to {{company}}',
      body: 'Hi {{first_name}}, welcome to {{company}}.',
      variables: const ['company', 'first_name'],
      isActive: true,
      updatedAt: DateTime.utc(2026, 12, 28, 10),
    ),
    EmailTemplate(
      id: 'fixture-2',
      workspaceId: 'fixture-workspace',
      name: 'Seasonal follow-up',
      body: 'A short seasonal check-in with no placeholders.',
      isActive: false,
      updatedAt: DateTime.utc(2026, 12, 20, 10),
    ),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/email-templates',
    routes: [
      GoRoute(
        path: '/crm/email-templates',
        builder: (_, _) => const Scaffold(body: EmailTemplatesPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      emailTemplatesRepositoryProvider.overrideWithValue(
        _FixtureEmailTemplatesRepository(),
      ),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.templatesView, scope: 'all'),
            GrantedPermission(key: Perm.templatesManage, scope: 'all'),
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
    expect(find.text('Welcome email'), findsOneWidget);
    expect(find.text('No subject'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('email templates dark mobile', (tester) async {
    await shot(
      tester,
      'email-templates-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('email templates light mobile', (tester) async {
    await shot(
      tester,
      'email-templates-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('email templates dark desktop', (tester) async {
    await shot(
      tester,
      'email-templates-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('email templates light desktop', (tester) async {
    await shot(
      tester,
      'email-templates-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
