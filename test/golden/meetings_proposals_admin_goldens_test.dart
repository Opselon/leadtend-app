@Tags(['golden'])
library;

// Golden screenshots of the staff meetings and proposals tabs
// in the honest empty state: the fixture repository returns no
// meetings or proposals, exactly like a workspace that has not
// created one yet. No fixture rows are invented for goldens.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/meetings_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/proposals_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';
import '../support/golden_fonts.dart';

Widget _harness({required bool light, required bool proposals}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(
        FakeOperationsRepository(),
      ),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.meetingsView, scope: 'all'),
            GrantedPermission(key: Perm.meetingsManage, scope: 'all'),
            GrantedPermission(key: Perm.proposalsView, scope: 'all'),
            GrantedPermission(key: Perm.proposalsCreate, scope: 'all'),
            GrantedPermission(key: Perm.proposalsUpdate, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: Scaffold(
        body: proposals ? const ProposalsAdminTab() : const MeetingsAdminTab(),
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
    required bool proposals,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(light: light, proposals: proposals));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text(proposals ? 'Proposals' : 'Meetings'), findsOneWidget);
    expect(
      find.text(proposals ? 'No proposals' : 'No meetings'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('meetings admin light mobile', (tester) async {
    await shot(
      tester,
      'meetings-admin-mobile-light',
      size: const Size(430, 932),
      light: true,
      proposals: false,
    );
  });
  testWidgets('meetings admin dark desktop', (tester) async {
    await shot(
      tester,
      'meetings-admin-desktop',
      size: const Size(1280, 820),
      light: false,
      proposals: false,
    );
  });
  testWidgets('proposals admin light mobile', (tester) async {
    await shot(
      tester,
      'proposals-admin-mobile-light',
      size: const Size(430, 932),
      light: true,
      proposals: true,
    );
  });
  testWidgets('proposals admin dark desktop', (tester) async {
    await shot(
      tester,
      'proposals-admin-desktop',
      size: const Size(1280, 820),
      light: false,
      proposals: true,
    );
  });
}
