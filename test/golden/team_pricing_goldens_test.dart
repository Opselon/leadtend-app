@Tags(['golden'])
library;

// Golden screenshots of team/roles + pricing admin (issue #12) with
// OpenAPI-shaped test fixtures (example.com people, fixture prices —
// never real workspace data). Generated locally with
// `flutter test --update-goldens --tags golden test/golden/team_pricing_goldens_test.dart`
// Pinned in CI on Ubuntu (issue #15): `flutter test --tags golden`.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/pricing_item_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_operations_repository.dart';
import '../support/golden_fonts.dart';

FakeOperationsRepository _seeded() {
  final repo = FakeOperationsRepository();
  repo.teamMembers = [
    const JsonRecord({
      'user_id': 'user-1',
      'display_name': 'Ada Admin',
      'email': 'ada@example.com',
      'role': 'admin',
      'role_id': 'role-admin',
      'role_key': 'admin',
      'role_name': 'Admin',
      'created_at': '2026-12-01T00:00:00Z',
    }),
    const JsonRecord({
      'user_id': 'user-2',
      'display_name': 'Sam Sales',
      'email': 'sam@example.com',
      'role': 'sales_member',
      'role_id': 'role-sales',
      'role_key': 'sales',
      'role_name': 'Sales',
      'created_at': '2026-12-02T00:00:00Z',
    }),
  ];
  repo.invitationItems = [
    const TeamInvitation(
      JsonRecord({
        'id': 'inv-1',
        'email': 'pending@example.com',
        'role_id': 'role-sales',
        'role_key': 'sales',
        'role_name': 'Sales',
        'status': 'pending',
        'expires_at': '2027-01-15T00:00:00Z',
        'created_at': '2026-12-27T00:00:00Z',
      }),
    ),
  ];
  repo.roleItems = [
    const WorkspaceRole(
      JsonRecord({
        'id': 'role-admin',
        'role_key': 'admin',
        'display_name': 'Admin',
        'is_system': true,
        'member_count': 1,
        'permissions': [
          {'key': 'team.manage', 'scope': 'all'},
        ],
      }),
    ),
    const WorkspaceRole(
      JsonRecord({
        'id': 'role-support',
        'role_key': 'support',
        'display_name': 'Support',
        'description': 'Helps customers',
        'is_system': false,
        'member_count': 0,
        'permissions': [
          {'key': 'tasks.view', 'scope': 'all'},
        ],
      }),
    ),
  ];
  repo.priceItems = [
    const JsonRecord({
      'id': 'price-1',
      'service_code': 'website',
      'service_name': 'Website',
      'base_price_usd': 590,
      'discount_percent': 0,
      'effective_price_usd': 590,
      'billing_period': 'one_time',
      'price_type': 'starting',
      'is_active': true,
      'sort_order': 1,
    }),
    const JsonRecord({
      'id': 'price-2',
      'service_code': 'seo',
      'service_name': 'SEO',
      'base_price_usd': 390,
      'discount_percent': 10,
      'effective_price_usd': 351,
      'billing_period': 'monthly',
      'price_type': 'starting',
      'is_active': false,
      'sort_order': 2,
    }),
  ];
  repo.servicePriceDetail = const JsonRecord({
    'id': 'price-1',
    'service_code': 'website',
    'service_name': 'Website',
    'service_group': 'build',
    'tagline': 'Fixture tagline',
    'currency': 'USD',
    'base_price_usd': 590,
    'discount_percent': 10,
    'effective_price_usd': 531,
    'price_label': r'$531',
    'billing_period': 'one_time',
    'price_type': 'starting',
    'is_active': true,
    'sort_order': 1,
    'notes': 'fixture note',
    'created_at': '2026-12-01T00:00:00Z',
    'updated_at': '2026-12-02T00:00:00Z',
  });
  repo.pricingRangeDetail = const PricingRange(
    JsonRecord({
      'id': 'range-1',
      'workspace_id': 'ws-1',
      'service_code': 'website',
      'min_usd': 490,
      'max_usd': 990,
      'currency': 'USD',
      'notes': 'approved fixture',
      'is_active': true,
      'approved_by': 'user-1',
      'approved_at': '2026-12-01T00:00:00Z',
      'created_at': '2026-12-01T00:00:00Z',
      'updated_at': '2026-12-02T00:00:00Z',
    }),
  );
  return repo;
}

Widget _detailHarness({required bool light, required Widget page}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(_seeded()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'admin',
          roleName: 'Admin',
          permissions: [
            GrantedPermission(key: 'pricing.view', scope: 'all'),
            GrantedPermission(key: 'pricing.manage', scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: page,
    ),
  );
}

Widget _harness({required bool light}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(_seeded()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'admin',
          roleName: 'Admin',
          permissions: [
            GrantedPermission(key: 'team.view', scope: 'all'),
            GrantedPermission(key: 'team.manage', scope: 'all'),
            GrantedPermission(key: 'roles.view', scope: 'all'),
            GrantedPermission(key: 'roles.manage', scope: 'all'),
            GrantedPermission(key: 'pricing.view', scope: 'all'),
            GrantedPermission(key: 'pricing.manage', scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: const Scaffold(body: OperationsPage()),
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
    required bool pricing,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(light: light));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    if (pricing) {
      await tester.tap(find.text('Pricing'));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('team admin light mobile', (tester) async {
    await shot(
      tester,
      'team-admin-light-mobile',
      size: const Size(430, 932),
      light: true,
      pricing: false,
    );
  });
  testWidgets('team admin dark desktop', (tester) async {
    await shot(
      tester,
      'team-admin-dark-desktop',
      size: const Size(1280, 820),
      light: false,
      pricing: false,
    );
  });
  testWidgets('pricing admin light mobile', (tester) async {
    await shot(
      tester,
      'pricing-admin-light-mobile',
      size: const Size(430, 932),
      light: true,
      pricing: true,
    );
  });
  testWidgets('pricing admin dark desktop', (tester) async {
    await shot(
      tester,
      'pricing-admin-dark-desktop',
      size: const Size(1280, 820),
      light: false,
      pricing: true,
    );
  });

  Future<void> detailShot(
    WidgetTester tester,
    String name, {
    required Size size,
    required bool light,
    required Widget page,
    required String heading,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_detailHarness(light: light, page: page));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text(heading), findsWidgets);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('service price detail light mobile', (tester) async {
    await detailShot(
      tester,
      'service-price-detail-light-mobile',
      size: const Size(430, 932),
      light: true,
      page: const ServicePriceDetailPage(id: 'price-1'),
      heading: 'Website',
    );
  });
  testWidgets('service price detail dark desktop', (tester) async {
    await detailShot(
      tester,
      'service-price-detail-dark-desktop',
      size: const Size(1280, 820),
      light: false,
      page: const ServicePriceDetailPage(id: 'price-1'),
      heading: 'Website',
    );
  });
  testWidgets('pricing range detail light desktop', (tester) async {
    await detailShot(
      tester,
      'pricing-range-detail-light-desktop',
      size: const Size(1280, 820),
      light: true,
      page: const PricingRangeDetailPage(id: 'range-1'),
      heading: 'Website',
    );
  });
  testWidgets('pricing range detail dark mobile', (tester) async {
    await detailShot(
      tester,
      'pricing-range-detail-dark-mobile',
      size: const Size(430, 932),
      light: false,
      page: const PricingRangeDetailPage(id: 'range-1'),
      heading: 'Website',
    );
  });
}
