// Widget tests use fake data through providers — never the real API.
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/features/orders/domain/usecases/orders_usecases.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('empty dashboard state is honest', (tester) async {
    final analytics = DeriveOrderAnalytics.call(const []);
    await tester.pumpWidget(
      MaterialApp(
        theme: LtTheme.dark(),
        home: Scaffold(
          body: Column(
            children: [
              KpiCard(label: 'Total orders', value: '${analytics.totalOrders}'),
              const EmptyState(
                icon: Icons.rocket_launch_outlined,
                title: 'No orders yet',
                message: 'Browse services to start.',
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('No orders yet'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('status chip humanizes status', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: StatusChip(status: 'in_progress')),
      ),
    );
    expect(find.text('In progress'), findsOneWidget);
  });
}
