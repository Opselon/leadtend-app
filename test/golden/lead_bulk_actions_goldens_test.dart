@Tags(['golden'])
library;

// Golden screenshots of the wave 45 lead bulk-action selection
// state with fixture data (tests only).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FakeRepo extends Fake implements LeadsRepository {
  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async {
    final items = [
      const Lead(
        JsonRecord({
          'id': 'lead-1',
          'business_name': 'Alpha Bakery',
          'status': 'new',
          'segment': 'food_beverage',
          'city': 'Austin',
          'country_code': 'US',
          'rating': 4.8,
          'review_count': 132,
          'proposed_price_usd': 499,
        }),
      ),
      const Lead(
        JsonRecord({
          'id': 'lead-2',
          'business_name': 'Beta Gym',
          'status': 'qualified',
          'segment': 'fitness',
          'city': 'Denver',
          'country_code': 'US',
          'rating': 4.6,
          'review_count': 87,
          'proposed_price_usd': 799,
        }),
      ),
      const Lead(
        JsonRecord({
          'id': 'lead-3',
          'business_name': 'Gamma Dental',
          'status': 'contacted',
          'segment': 'healthcare',
          'city': 'Miami',
          'country_code': 'US',
          'rating': 4.9,
          'review_count': 210,
          'proposed_price_usd': 1299,
        }),
      ),
    ];
    return Ok(Page(items: items, total: items.length, limit: limit, offset: 0));
  }
}

Widget _harness({required bool light}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      leadsRepositoryProvider.overrideWithValue(_FakeRepo()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.leadsBulkAssign, scope: 'all'),
            GrantedPermission(key: Perm.leadsBulkTag, scope: 'all'),
            GrantedPermission(key: Perm.leadsPurgeCoordinates, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: LeadsPage()),
          ),
          GoRoute(
            path: '/crm/leads/:id',
            builder: (_, _) => const Scaffold(body: Text('Lead detail')),
          ),
        ],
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
    await tester.tap(find.byKey(const Key('leads-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lead-select-lead-1')));
    await tester.tap(find.byKey(const Key('lead-select-lead-2')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('2 selected'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('lead bulk actions light mobile', (tester) async {
    await shot(
      tester,
      'lead-bulk-actions-mobile-light',
      size: const Size(430, 1000),
      light: true,
    );
  });
  testWidgets('lead bulk actions dark desktop', (tester) async {
    await shot(
      tester,
      'lead-bulk-actions-desktop',
      size: const Size(1280, 900),
      light: false,
    );
  });
}
