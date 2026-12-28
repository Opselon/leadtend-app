import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';
import 'package:leadtend_app/features/crm_analytics/domain/repositories/analytics_repository.dart';
import 'package:leadtend_app/features/intelligence/domain/intelligence.dart';
import 'package:leadtend_app/features/intelligence/presentation/pages/intelligence_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

final class _FakeAnalytics implements AnalyticsRepository {
  @override
  Future<Result<List<FunnelRow>>> funnel({String dimension = 'status'}) async =>
      const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'Staff',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

void main() {
  group('domain', () {
    test('shapeRows filters and sorts', () {
      final rows = shapeRows(
        const [
          (label: 'A', raw: 'a', count: 2),
          (label: 'B', raw: 'b', count: 9),
          (label: 'C', raw: 'c', count: 5),
        ],
        descending: true,
        minCount: 3,
      );
      expect(rows.map((row) => row.label), ['B', 'C']);
    });

    test('rowsToCsv exports exactly the shown rows with share', () {
      final csv = rowsToCsv(const [
        (label: 'New', raw: 'new', count: 3),
        (label: 'Won', raw: 'won', count: 1),
        (label: '=2+5', raw: '=2+5', count: 0),
        (label: ' @SUM(A1)', raw: '@x', count: 0),
      ]);
      expect(csv, contains('"New",3,75.0'));
      expect(csv, contains('"Won",1,25.0'));
      // Formula-leading labels are neutralized, never executable.
      expect(csv, contains("\"'=2+5\",0,"));
      expect(csv, contains("\"' @SUM(A1)\",0,"));
    });

    test('marketSize is an estimate from inputs, invalid is null', () {
      final result = marketSize(
        accounts: 1000,
        annualValue: 1200,
        serviceablePct: 25,
        obtainablePct: 10,
      );
      expect(result?.tam, 1200000);
      expect(result?.sam, 300000);
      expect(result?.som, 30000);
      expect(
        marketSize(
          accounts: 0,
          annualValue: 1200,
          serviceablePct: 25,
          obtainablePct: 10,
        ),
        isNull,
      );
      expect(
        marketSize(
          accounts: 10,
          annualValue: 1,
          serviceablePct: 101,
          obtainablePct: 10,
        ),
        isNull,
      );
      for (final bad in [double.nan, double.infinity]) {
        expect(
          marketSize(
            accounts: bad,
            annualValue: 1,
            serviceablePct: 10,
            obtainablePct: 10,
          ),
          isNull,
        );
      }
      // Multiplication overflow is rejected, not rendered.
      expect(
        marketSize(
          accounts: 1e308,
          annualValue: 1e308,
          serviceablePct: 10,
          obtainablePct: 10,
        ),
        isNull,
      );
    });

    test('saved views round-trip and tolerate corruption', () {
      const view = SavedView(
        name: 'By country',
        dimension: 'country',
        chart: 'donut',
        descending: false,
        minCount: 2,
        showShare: true,
      );
      final decoded = SavedView.decodeList(SavedView.encodeList([view]));
      expect(decoded.single.name, 'By country');
      expect(decoded.single.dimension, 'country');
      expect(SavedView.decodeList('not json'), isEmpty);
      expect(SavedView.decodeList(null), isEmpty);
    });

    test('saved searches round-trip structured fields', () {
      const search = SavedSearch(industry: 'Dental', geo: 'Berlin');
      final decoded = SavedSearch.decodeList(SavedSearch.encodeList([search]));
      expect(decoded.single.industry, 'Dental');
      expect(decoded.single.geo, 'Berlin');
      expect(decoded.single.label, 'Dental · Berlin');
      expect(SavedSearch.decodeList('junk'), isEmpty);
    });

    test('BI destination only with analytics.view', () {
      expect(
        destinationsFor(_caps(const [])).map((d) => d.path),
        isNot(contains('/crm/intelligence')),
      );
      expect(
        destinationsFor(_caps(const [Perm.analyticsView])).map((d) => d.path),
        contains('/crm/intelligence'),
      );
    });
  });

  group('widgets', () {
    Widget harness() {
      final router = GoRouter(
        initialLocation: '/crm/intelligence',
        routes: [
          GoRoute(
            path: '/crm/intelligence',
            builder: (_, _) => const Scaffold(body: IntelligencePage()),
          ),
          GoRoute(
            path: '/crm/leads',
            builder: (_, _) => const Scaffold(body: Text('Leads')),
          ),
          GoRoute(
            path: '/support',
            builder: (_, _) => const Scaffold(body: Text('Support')),
          ),
        ],
      );
      return ProviderScope(
        retry: noProviderRetry,
        overrides: [
          analyticsRepositoryProvider.overrideWithValue(_FakeAnalytics()),
          capabilitiesProvider.overrideWithValue(
            _caps(const [Perm.analyticsView]),
          ),
        ],
        child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
      );
    }

    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('BI tab: builder + honest empty + BI section notice', (
      tester,
    ) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();
      expect(find.text('Dashboard builder'), findsOneWidget);
      expect(find.text('No data in this view'), findsOneWidget);
      expect(find.textContaining('live in the BI section'), findsOneWidget);
    });

    testWidgets('Market tab: TAM validation, then labelled estimate', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Market'));
      await tester.pumpAndSettle();
      expect(find.text('TAM / SAM / SOM estimator'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Calculate estimate'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Calculate estimate'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter accounts'), findsOneWidget);
    });

    testWidgets('B2B and Comms tabs state exact blockers', (tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();
      await tester.tap(find.text('B2B'));
      await tester.pumpAndSettle();
      expect(
        find.text('RFQs, quotations, proposals, POs, suppliers'),
        findsOneWidget,
      );
      await tester.tap(find.text('Comms'));
      await tester.pumpAndSettle();
      expect(find.textContaining('never sent without'), findsOneWidget);
      expect(find.textContaining('human or AI'), findsOneWidget);
    });
  });
}
