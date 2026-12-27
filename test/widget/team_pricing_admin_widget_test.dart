// Widget tests for team/roles/pricing admin writes (issue #12).
// Fake repository with OpenAPI-shaped fixtures — never the real API.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'Staff',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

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
        'id': 'role-sales',
        'role_key': 'sales',
        'display_name': 'Sales',
        'is_system': true,
        'member_count': 1,
        'permissions': [
          {'key': 'leads.view', 'scope': 'assigned'},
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
  repo.catalogItems = const [
    PermissionCatalogItem({
      'key': 'leads.view',
      'label': 'View leads',
      'description': 'See lead records.',
      'category': 'Leads',
      'sensitive': false,
      'supported_scopes': ['all', 'assigned', 'own'],
    }),
    PermissionCatalogItem({
      'key': 'tasks.view',
      'label': 'View tasks',
      'category': 'Tasks',
      'sensitive': false,
      'supported_scopes': ['all'],
    }),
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
      'paddle_price_id': 'pri_123',
      'moonpay_paylink_id': null,
      'moonpay_paylink_url': null,
      'notes': null,
    }),
  ];
  repo.tierItems = [
    const JsonRecord({
      'id': 'tier-basic',
      'service_code': 'website',
      'service_name': 'Website',
      'tier_key': 'basic',
      'name': 'Basic',
      'price_usd': 590,
      'billing_period': 'one_time',
      'is_recommended': false,
      'is_active': true,
      'paddle_price_id': 'pri_123',
    }),
    const JsonRecord({
      'id': 'tier-pro',
      'service_code': 'website',
      'service_name': 'Website',
      'tier_key': 'pro',
      'name': 'Pro',
      'price_usd': 990,
      'billing_period': 'one_time',
      'is_recommended': true,
      'is_active': true,
    }),
  ];
  repo.addonItems = [
    const JsonRecord({
      'addon_key': 'extra-pages',
      'title': 'Extra pages / sections',
      'description': 'Additional designed pages.',
      'category': 'Design',
      'price_percent': 12,
      'min_price_usd': 90,
      'is_active': true,
    }),
  ];
  repo.rangeItems = [
    const PricingRange(
      JsonRecord({
        'id': 'range-1',
        'service_code': 'website',
        'min_usd': 490,
        'max_usd': 990,
        'is_active': true,
        'notes': 'Approved',
      }),
    ),
  ];
  repo.configItems = const [
    PricingConfigEntry({
      'service_code': 'website',
      'service_title': 'Website',
      'quotable': true,
    }),
    PricingConfigEntry({
      'service_code': 'seo',
      'service_title': 'SEO',
      'quotable': false,
    }),
  ];
  return repo;
}

Widget _harness(FakeOperationsRepository repo, Capabilities caps) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(repo),
      capabilitiesProvider.overrideWithValue(caps),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: const Scaffold(body: OperationsPage()),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  FakeOperationsRepository repo,
  Capabilities caps,
) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_harness(repo, caps));
  await tester.pumpAndSettle();
}

const _managerKeys = [
  Perm.teamView,
  Perm.teamManage,
  Perm.rolesView,
  Perm.rolesManage,
  Perm.pricingView,
  Perm.pricingManage,
];

void main() {
  testWidgets('customer sees no team/pricing tabs and fetches nothing', (
    tester,
  ) async {
    final repo = _seeded();
    await _pump(tester, repo, _caps(const ['customer.profile.view']));
    expect(find.text('Team'), findsNothing);
    expect(find.text('Pricing'), findsNothing);
    expect(repo.teamCalls, 0);
    expect(repo.invitationCalls, 0);
    expect(repo.roleCalls, 0);
    expect(repo.priceCalls, 0);
    expect(repo.tierCalls, 0);
  });

  testWidgets('read-only staff sees members/roles/prices, no actions, '
      'no invitations or catalog fetch', (tester) async {
    final repo = _seeded();
    await _pump(
      tester,
      repo,
      _caps(const [Perm.teamView, Perm.rolesView, Perm.pricingView]),
    );
    expect(find.text('Ada Admin'), findsOneWidget);
    expect(find.text('Invite'), findsNothing);
    expect(find.text('New role'), findsNothing);
    expect(find.byTooltip('Member actions'), findsNothing);
    expect(find.byTooltip('Role actions'), findsNothing);
    expect(find.text('Invitations'), findsNothing);
    expect(repo.invitationCalls, 0);
    expect(repo.catalogCalls, 0);

    await tester.tap(find.text('Pricing'));
    await tester.pumpAndSettle();
    expect(find.text('Website'), findsWidgets);
    expect(find.text('New price'), findsNothing);
    expect(find.byTooltip('Price actions'), findsNothing);
    // Only the prices section fetched; tiers/add-ons/ranges stay lazy.
    expect(repo.tierCalls, 0);
    expect(repo.addonCalls, 0);
    expect(repo.rangeCalls, 0);
    expect(repo.configCalls, 0);
  });

  testWidgets('manager invites with role and sees honest mail outcome', (
    tester,
  ) async {
    final repo = _seeded()..inviteDelivery = 'not_configured';
    await _pump(tester, repo, _caps(_managerKeys));
    await tester.tap(find.text('Invite'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'new@example.com',
    );
    await tester.tap(find.text('Send invitation'));
    await tester.pumpAndSettle();
    expect(repo.invites, [('new@example.com', null)]);
    expect(find.textContaining('email is not configured'), findsOneWidget);
  });

  testWidgets('manager changes a member role through confirm dialog', (
    tester,
  ) async {
    final repo = _seeded();
    await _pump(tester, repo, _caps(_managerKeys));
    await tester.tap(find.byTooltip('Member actions').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change role'));
    await tester.pumpAndSettle();
    expect(find.textContaining('takes effect immediately'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Support').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Change role'));
    await tester.pumpAndSettle();
    expect(repo.roleChanges, [('user-2', 'role-support')]);
    expect(find.text('Role updated.'), findsOneWidget);
  });

  testWidgets('manager removes member and revokes invitation after confirm', (
    tester,
  ) async {
    final repo = _seeded();
    await _pump(tester, repo, _caps(_managerKeys));
    await tester.tap(find.byTooltip('Member actions').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from workspace'));
    await tester.pumpAndSettle();
    expect(find.text('Remove team member?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(repo.removedMembers, ['user-2']);

    await tester.tap(find.byTooltip('Revoke invitation'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Revoke'));
    await tester.pumpAndSettle();
    expect(repo.revokedInvitations, ['inv-1']);
  });

  testWidgets('role editor fetches catalog once and creates custom role', (
    tester,
  ) async {
    final repo = _seeded();
    await _pump(tester, repo, _caps(_managerKeys));
    expect(repo.catalogCalls, 0);
    await tester.tap(find.text('New role'));
    await tester.pumpAndSettle();
    expect(repo.catalogCalls, 1);
    await tester.enterText(
      find.widgetWithText(TextField, 'Role name'),
      'Onboarding',
    );
    await tester.tap(find.text('View leads'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create role'));
    await tester.pumpAndSettle();
    expect(repo.createdRoles.length, 1);
    expect(repo.createdRoles.single.$1, 'Onboarding');
    expect(repo.createdRoles.single.$2.map((g) => (g.key, g.scope)).toList(), [
      ('leads.view', 'all'),
    ]);
    expect(find.text('Role created.'), findsOneWidget);
  });

  testWidgets('system roles have no edit/delete menu', (tester) async {
    final repo = _seeded();
    await _pump(tester, repo, _caps(_managerKeys));
    // Only the custom Support role exposes actions.
    expect(find.byTooltip('Role actions'), findsOneWidget);
  });

  testWidgets('server error stays in dialog verbatim, no fake success', (
    tester,
  ) async {
    final repo = _seeded()
      ..writeFailure = const ValidationFailure(
        'Grants must be a subset of your own permissions',
      );
    await _pump(tester, repo, _caps(_managerKeys));
    await tester.tap(find.text('New role'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Role name'),
      'Too powerful',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create role'));
    await tester.pumpAndSettle();
    expect(
      find.text('Grants must be a subset of your own permissions'),
      findsOneWidget,
    );
    expect(find.text('Role created.'), findsNothing);
  });

  testWidgets('pricing manager edits price preserving provider linkage', (
    tester,
  ) async {
    final repo = _seeded();
    await _pump(tester, repo, _caps(_managerKeys));
    await tester.tap(find.text('Pricing'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Price actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit price'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Base price (USD)'),
      '650',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save price'));
    await tester.pumpAndSettle();
    expect(repo.updatedPrices.length, 1);
    final (id, input) = repo.updatedPrices.single;
    expect(id, 'price-1');
    expect(input.basePriceUsd, 650);
    expect(input.paddlePriceId, 'pri_123');
    expect(input.sortOrder, 1);
    expect(find.text('Service price updated.'), findsOneWidget);
  });

  testWidgets('basic tier price is locked with server-rule explanation', (
    tester,
  ) async {
    final repo = _seeded();
    await _pump(tester, repo, _caps(_managerKeys));
    await tester.tap(find.text('Pricing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiers'));
    await tester.pumpAndSettle();
    expect(repo.tierCalls, 1);
    await tester.tap(find.byTooltip('Edit tier price').first);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Basic follows the published service price'),
      findsOneWidget,
    );
    final field = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Tier price (USD)'),
    );
    expect(field.enabled, isFalse);
  });

  testWidgets('add-on edit and quote-range create/toggle flows', (
    tester,
  ) async {
    final repo = _seeded();
    await _pump(tester, repo, _caps(_managerKeys));
    await tester.tap(find.text('Pricing'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add-ons'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit add-on price'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Price percent of plan (1–100)'),
      '15',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save add-on'));
    await tester.pumpAndSettle();
    expect(repo.addonEdits, [('extra-pages', 15, 90, true)]);

    await tester.tap(find.text('Ranges'));
    await tester.pumpAndSettle();
    expect(repo.configCalls, 0);
    await tester.tap(find.text('New range'));
    await tester.pumpAndSettle();
    expect(repo.configCalls, 1);
    await tester.tap(find.text('SEO'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Min (USD)'), '300');
    await tester.enterText(find.widgetWithText(TextField, 'Max (USD)'), '800');
    await tester.tap(find.widgetWithText(FilledButton, 'Create range'));
    await tester.pumpAndSettle();
    expect(repo.createdRanges, [('seo', 300, 800)]);

    await tester.tap(find.byTooltip('Range actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();
    expect(find.textContaining('stop being quotable'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Deactivate'));
    await tester.pumpAndSettle();
    expect(repo.rangeToggles, [('range-1', false)]);
  });
}
