@Tags(['golden'])
library;

// Golden screenshots of the wave 47 negotiation board with fixture
// data (tests only).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/negotiation_board_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FakeRepo extends Fake implements LeadsRepository {
  @override
  Future<Result<NegotiationBoard>> negotiationBoard({
    String? stage,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(
    NegotiationBoard({
      'items': [
        {
          'lead_id': 'lead-1',
          'business_name': 'Alpha Bakery',
          'city': 'Austin',
          'category': 'Bakery',
          'stage': 'negotiating',
          'next_action': 'Reply to price objection',
          'do_not_contact': false,
        },
        {
          'lead_id': 'lead-2',
          'business_name': 'Beta Gym',
          'city': 'Denver',
          'category': 'Fitness',
          'stage': 'proposal',
          'next_action': 'Send revised proposal',
          'do_not_contact': false,
        },
        {
          'lead_id': 'lead-3',
          'business_name': 'Gamma Dental',
          'city': 'Miami',
          'category': 'Dental',
          'stage': 'contacted',
          'do_not_contact': true,
        },
      ],
      'total': 3,
      'limit': 50,
      'offset': 0,
      'stage_counts': [
        {'stage': 'contacted', 'count': 1},
        {'stage': 'negotiating', 'count': 1},
        {'stage': 'proposal', 'count': 1},
        {'stage': 'won', 'count': 0},
      ],
    }),
  );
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
            GrantedPermission(key: Perm.negotiationView, scope: 'all'),
            GrantedPermission(key: Perm.leadsView, scope: 'all'),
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
            builder: (_, _) => const Scaffold(body: NegotiationBoardPage()),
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
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('Negotiation board'), findsOneWidget);
    expect(find.text('Alpha Bakery'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('negotiation board light mobile', (tester) async {
    await shot(
      tester,
      'negotiation-board-mobile-light',
      size: const Size(430, 1000),
      light: true,
    );
  });
  testWidgets('negotiation board dark desktop', (tester) async {
    await shot(
      tester,
      'negotiation-board-desktop',
      size: const Size(1280, 900),
      light: false,
    );
  });
}
