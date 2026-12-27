@Tags(['golden'])
library;

// Golden screenshots of team/roles + pricing admin (issue #12) with
// OpenAPI-shaped test fixtures (example.com people, fixture prices —
// never real workspace data). Generated locally with
// `flutter test --update-goldens --tags golden test/golden/team_pricing_goldens_test.dart`
// and excluded from CI (--exclude-tags golden).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_operations_repository.dart';

Future<void> _loadRealFonts() async {
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/workspace/.tools/flutter';
  final fonts = <String, List<String>>{
    'Roboto': [
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf',
    ],
    'MaterialIcons': [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    var added = false;
    for (final path in entry.value) {
      final file = File(path);
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
        added = true;
      }
    }
    if (added) await loader.load();
  }
}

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
  return repo;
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
  setUpAll(_loadRealFonts);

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
}
