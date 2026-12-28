@Tags(['golden'])
library;

// Golden screenshots of the staff invoices tab in the honest
// empty state: the fixture repository returns no invoices, exactly
// like a workspace that has not issued one yet. No fixture rows
// are invented for goldens.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/invoices_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';
import '../support/golden_fonts.dart';

Widget _harness({required bool light}) {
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
            GrantedPermission(key: Perm.paymentsView, scope: 'all'),
            GrantedPermission(key: Perm.paymentsManage, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: const Scaffold(body: InvoicesAdminTab()),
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
    expect(find.text('Staff invoices'), findsOneWidget);
    expect(find.text('No invoices'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('invoices admin light mobile', (tester) async {
    await shot(
      tester,
      'invoices-admin-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('invoices admin dark mobile', (tester) async {
    await shot(
      tester,
      'invoices-admin-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('invoices admin dark desktop', (tester) async {
    await shot(
      tester,
      'invoices-admin-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('invoices admin light desktop', (tester) async {
    await shot(
      tester,
      'invoices-admin-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
