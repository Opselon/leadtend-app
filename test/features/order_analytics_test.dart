// Test fixtures only — never shipped as app data.
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/usecases/orders_usecases.dart';

Order fixtureOrder({
  required String status,
  required int totalMinor,
  required DateTime createdAt,
  String? paymentStatus,
}) =>
    Order(
      JsonRecord({
        'id': 'fixture-$status-$totalMinor',
        'status': status,
        'total_minor': totalMinor,
        'created_at': createdAt.toUtc().toIso8601String(),
        if (paymentStatus != null) 'payment_status': paymentStatus,
      }),
    );

void main() {
  test('derives analytics from own orders only', () {
    final now = DateTime(2026, 12, 27);
    final analytics = DeriveOrderAnalytics.call(
      [
        fixtureOrder(
          status: 'completed',
          totalMinor: 59000,
          createdAt: DateTime(2026, 12, 2),
          paymentStatus: 'paid',
        ),
        fixtureOrder(
          status: 'submitted',
          totalMinor: 29000,
          createdAt: DateTime(2026, 11, 15),
        ),
        fixtureOrder(
          status: 'cancelled',
          totalMinor: 99900,
          createdAt: DateTime(2026, 12, 20),
        ),
      ],
      now: now,
    );
    expect(analytics.totalOrders, 3);
    expect(analytics.paidOrders, 1);
    expect(analytics.openOrders, 1);
    expect(analytics.totalSpendMinor, 88000);
    expect(analytics.paidSpendMinor, 59000);
    expect(analytics.byStatus['cancelled'], 1);
    expect(analytics.spendByMonth.length, 6);
    expect(analytics.spendByMonth.last, ('Dec', 59000));
    expect(analytics.spendByMonth[4], ('Nov', 29000));
  });

  test('empty orders produce honest zeros', () {
    final analytics = DeriveOrderAnalytics.call(const []);
    expect(analytics.totalOrders, 0);
    expect(analytics.totalSpendMinor, 0);
    expect(analytics.spendByMonth.every((m) => m.$2 == 0), isTrue);
  });
}
