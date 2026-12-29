@Tags(['golden'])
library;

// Golden screenshots of the wave 52 pricing tab sections
// (quote check + services catalog) with fixture data
// (tests only).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/pricing_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';
import '../support/golden_fonts.dart';

Widget _harness(FakeOperationsRepository fake, {required bool light}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.pricingView, scope: 'all'),
            GrantedPermission(key: Perm.servicesView, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: const Scaffold(body: PricingAdminTab()),
    ),
  );
}

FakeOperationsRepository _fake() => FakeOperationsRepository()
  ..pricingCheckResult = const PricingCheckResult({
    'quotable_as_written': false,
    'violations': [
      {
        'code': 'figure_without_range',
        'detail': 'No approved range for website-build',
      },
    ],
  })
  ..servicesCatalogItems = const [
    CatalogService({
      'code': 'website-build',
      'title': 'Website Build',
      'service_group': 'presence',
      'tagline': 'A site that sells while you sleep',
      'pricing_models': ['fixed', 'subscription'],
    }),
    CatalogService({
      'code': 'local-seo',
      'title': 'Local SEO',
      'service_group': 'presence',
      'tagline': 'Show up first in your city',
      'pricing_models': ['retainer'],
    }),
    CatalogService({
      'code': 'crm-setup',
      'title': 'CRM Setup',
      'service_group': 'operations',
      'tagline': 'Pipeline, automations and reporting',
      'pricing_models': ['fixed', 'custom'],
    }),
  ];

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('quote check light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(_fake(), light: true));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Quote check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quote check'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Build: 2500 USD');
    await tester.tap(find.text('Check text'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('No approved range for website-build'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/quote-check-mobile-light.png'),
    );
  });

  testWidgets('services catalog dark desktop', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(_fake(), light: false));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Catalog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catalog'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Website Build'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/services-catalog-desktop.png'),
    );
  });
}
