@Tags(['golden'])
library;

// Golden screenshots of the wave 50 lead lifecycle section
// (convert / generate draft / generate proposal actions).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_lifecycle.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FakeRepo extends Fake implements LeadsRepository {}

Widget _harness({required bool light}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [leadsRepositoryProvider.overrideWithValue(_FakeRepo())],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: const Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.all(20),
          child: LeadLifecycleSections(
            leadId: 'lead-1',
            businessName: 'Alpha Bakery',
            proposedPriceUsd: 1200,
            capabilities: Capabilities(
              roleKey: 'staff',
              roleName: 'Staff',
              permissions: [
                GrantedPermission(key: Perm.leadsConvert, scope: 'all'),
                GrantedPermission(key: Perm.aiDraftsGenerate, scope: 'all'),
                GrantedPermission(key: Perm.proposalsCreate, scope: 'all'),
              ],
            ),
          ),
        ),
      ),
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
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('Lead lifecycle'), findsOneWidget);
    expect(find.text('Convert to account'), findsOneWidget);
    expect(find.text('Generate message draft'), findsOneWidget);
    expect(find.text('Generate proposal'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('lead lifecycle light mobile', (tester) async {
    await shot(
      tester,
      'lead-lifecycle-mobile-light',
      size: const Size(430, 900),
      light: true,
    );
  });
  testWidgets('lead lifecycle dark desktop', (tester) async {
    await shot(
      tester,
      'lead-lifecycle-desktop',
      size: const Size(1280, 800),
      light: false,
    );
  });
}
