@Tags(['golden'])
library;

// Golden screenshots of the bookings admin tab in the honest
// empty state: the fixture repository returns no bookings and
// unconfigured availability, exactly like a workspace that has
// not opened public booking yet. No fixture rows are invented
// for goldens.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/bookings_admin_tab.dart';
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
            GrantedPermission(key: Perm.bookingsView, scope: 'all'),
            GrantedPermission(key: Perm.bookingsManage, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: const Scaffold(body: BookingsAdminTab()),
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
    expect(find.text('Booking availability'), findsOneWidget);
    expect(find.text('No bookings'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('bookings admin dark mobile', (tester) async {
    await shot(
      tester,
      'bookings-admin-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('bookings admin light mobile', (tester) async {
    await shot(
      tester,
      'bookings-admin-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('bookings admin dark desktop', (tester) async {
    await shot(
      tester,
      'bookings-admin-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('bookings admin light desktop', (tester) async {
    await shot(
      tester,
      'bookings-admin-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
