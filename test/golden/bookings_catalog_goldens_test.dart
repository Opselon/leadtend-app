@Tags(['golden'])
library;

// Golden screenshot of the wave 56 booking catalog segment in
// the honest empty state: the fixture repository returns zeroed
// stats (no-show rate not reported), no hosts and no event
// types, exactly like a workspace that has not configured
// catalog booking yet. No fixture rows are invented for goldens.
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

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('booking catalog light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = LtTheme.light();
    await tester.pumpWidget(
      ProviderScope(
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
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catalog'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'catalog layout exception');
    expect(find.text('Booking statistics'), findsOneWidget);
    expect(find.text('No booking hosts'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/booking-catalog-mobile-light.png'),
    );
  });
}
