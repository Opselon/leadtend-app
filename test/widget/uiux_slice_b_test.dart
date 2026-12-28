// Slice B SaaS UI/UX: premium KPI/list components, real-data delta
// and sparkline affordances, states, and 2x text-scale safety.
// All figures here are test fixtures through widgets — never the API.
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/customer_dashboard_page.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {bool light = false, double textScale = 1}) {
  return MaterialApp(
    theme: light ? LtTheme.light() : LtTheme.dark(),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('spendDelta (real monthly series only)', () {
    test('last month vs previous month', () {
      final delta = spendDelta([('Nov', 10000), ('Dec', 12500)]);
      expect(delta, isNotNull);
      expect(delta!.label, '+25% vs Nov');
      expect(delta.direction, DeltaDirection.up);
      expect(delta.isGood, isTrue);
    });

    test('decline is down; flat is flat', () {
      expect(
        spendDelta([('Nov', 10000), ('Dec', 8000)])!.direction,
        DeltaDirection.down,
      );
      expect(
        spendDelta([('Nov', 10000), ('Dec', 10000)])!.direction,
        DeltaDirection.flat,
      );
    });

    test('missing or zero previous month invents nothing', () {
      expect(spendDelta(const []), isNull);
      expect(spendDelta([('Dec', 5000)]), isNull);
      expect(spendDelta([('Nov', 0), ('Dec', 5000)]), isNull);
    });
  });

  testWidgets('KpiCard shows delta, sparkline and semantics', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        KpiGrid(
          cards: [
            KpiCard(
              label: 'Order value',
              value: r'$1,250',
              hint: 'Excluding cancelled',
              icon: Icons.trending_up_outlined,
              delta: const KpiDelta(
                label: '+25% vs Nov',
                direction: DeltaDirection.up,
              ),
              sparkline: const [400, 650, 1250],
              sparklineLabel: 'Monthly order value, 3 months',
              onTap: () => taps++,
            ),
            const KpiCard(label: 'Orders', value: '3', hint: '1 open'),
          ],
        ),
      ),
    );
    expect(find.text('+25% vs Nov'), findsOneWidget);
    expect(find.byType(Sparkline), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'Order value: \$1,250')),
      findsOneWidget,
    );
    await tester.tap(find.text('Order value'));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delta chip states good/bad in words, not color only', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            DeltaChip(
              delta: KpiDelta(
                label: '+10% expenses',
                direction: DeltaDirection.up,
                goodWhenUp: false,
              ),
            ),
            DeltaChip(
              delta: KpiDelta(
                label: 'All settled',
                direction: DeltaDirection.flat,
              ),
            ),
          ],
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('+10% expenses, needs attention'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('All settled'), findsOneWidget);
  });

  testWidgets('sparkline needs a real series of two or more points', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            Sparkline(values: [42], semanticLabel: 'single'),
            Sparkline(values: [], semanticLabel: 'empty'),
            Sparkline(values: [1, 1, 1], semanticLabel: 'flat series'),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('single'), findsNothing);
    expect(find.bySemanticsLabel('empty'), findsNothing);
    expect(find.bySemanticsLabel('flat series'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LtListCard is a labeled >=56dp button row', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        LtListCard(
          icon: Icons.shopping_bag_outlined,
          title: 'Website design',
          subtitle: 'Growth plan · Dec 1, 2026',
          trailing: const PriceText(amount: r'$499'),
          onTap: () => taps++,
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('Website design. Growth plan · Dec 1, 2026'),
      findsOneWidget,
    );
    final size = tester.getSize(find.byType(LtListCard));
    expect(size.height, greaterThanOrEqualTo(56));
    await tester.tap(find.text('Website design'));
    expect(taps, 1);
  });

  testWidgets('action tile, price and progress meter semantics', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            LtActionTile(
              icon: Icons.business_center_outlined,
              label: 'My Business',
              hint: 'CRM, money & stock',
              onTap: () {},
            ),
            const PriceText(amount: r'$79', period: 'per month', large: true),
            const ProgressMeter(label: 'Profile completion', percent: 60),
            const ProgressMeter(label: 'Business profile', percent: null),
          ],
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('My Business. CRM, money & stock'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Profile completion: 60 percent'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Business profile: unknown'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('compact empty state and skeleton KPI grid render', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No invoices yet',
              message: 'Invoices for your orders will appear here.',
              compact: true,
            ),
            SkeletonKpiGrid(),
          ],
        ),
        light: true,
      ),
    );
    expect(find.text('No invoices yet'), findsOneWidget);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LtRefresh exposes pull-to-refresh semantics', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LtTheme.dark(),
        home: Scaffold(
          body: LtRefresh(
            onRefresh: () async {},
            child: ListView(children: const [Text('row')]),
          ),
        ),
      ),
    );
    final indicator = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    expect(indicator.semanticsLabel, 'Pull to refresh');
  });

  testWidgets('KPI grid and list cards survive 2x text on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            const SectionHeader(
              eyebrow: 'Customer home',
              title: 'Quick actions',
              subtitle: 'Everything for your plan, one tap away',
            ),
            const SizedBox(height: 12),
            KpiGrid(
              cards: [
                KpiCard(
                  label: 'Order value',
                  value: r'$12,500',
                  hint: 'Excluding cancelled orders',
                  icon: Icons.trending_up_outlined,
                  delta: const KpiDelta(
                    label: '+25% vs Nov',
                    direction: DeltaDirection.up,
                  ),
                  sparkline: const [400, 650, 1250],
                  sparklineLabel: 'Monthly order value',
                  onTap: () {},
                ),
                const KpiCard(
                  label: 'Profile completion',
                  value: '60%',
                  hint: 'Complete to order',
                  icon: Icons.person_outline,
                  footer: ProgressMeter(label: 'Completion', percent: 60),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LtListCard(
              icon: Icons.shopping_bag_outlined,
              title: 'A very long service name that wraps',
              subtitle: 'Growth plan · Payment pending · Dec 1, 2026',
              trailing: const StatusChip(status: 'in_progress'),
              onTap: () {},
            ),
          ],
        ),
        textScale: 2,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
