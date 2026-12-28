@Tags(['golden'])
library;

// Golden screenshots of communication templates with
// clearly-fixture test data (test only, never in app code):
// one active WhatsApp template with no subject, one inactive
// SMS template with a subject.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/repositories/communication_templates_repository.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/pages/communication_templates_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FixtureRepository implements CommunicationTemplatesRepository {
  @override
  Future<Result<CommunicationTemplatePage>> list({
    String? channel,
    int limit = 50,
    int offset = 0,
  }) async {
    final templates = [
      CommunicationTemplate(
        id: 'fixture-1',
        workspaceId: 'fixture-workspace',
        name: 'Welcome message',
        channel: 'whatsapp',
        body: 'Hi there, welcome aboard.',
        isActive: true,
        updatedAt: DateTime.utc(2026, 12, 28, 10),
      ),
      CommunicationTemplate(
        id: 'fixture-2',
        workspaceId: 'fixture-workspace',
        name: 'Seasonal offer',
        channel: 'sms',
        subject: 'Seasonal offer inside',
        body: 'A short seasonal offer.',
        isActive: false,
        updatedAt: DateTime.utc(2026, 12, 20, 10),
      ),
    ];
    return Ok(
      CommunicationTemplatePage(templates: templates, total: templates.length),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/communication-templates',
    routes: [
      GoRoute(
        path: '/crm/communication-templates',
        builder: (_, _) => const Scaffold(body: CommunicationTemplatesPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      communicationTemplatesRepositoryProvider.overrideWithValue(
        _FixtureRepository(),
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
    expect(find.text('Welcome message'), findsOneWidget);
    expect(find.text('No subject'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('communication templates dark mobile', (tester) async {
    await shot(
      tester,
      'communication-templates-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('communication templates light mobile', (tester) async {
    await shot(
      tester,
      'communication-templates-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('communication templates dark desktop', (tester) async {
    await shot(
      tester,
      'communication-templates-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('communication templates light desktop', (tester) async {
    await shot(
      tester,
      'communication-templates-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
