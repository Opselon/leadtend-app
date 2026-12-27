import 'package:leadtend_app/features/orders/domain/entities/order.dart';

/// Analytics derived ONLY from the customer's own orders. Pure Dart.
final class OrderAnalytics {
  const OrderAnalytics({
    required this.totalOrders,
    required this.paidOrders,
    required this.openOrders,
    required this.totalSpendMinor,
    required this.paidSpendMinor,
    required this.byStatus,
    required this.spendByMonth,
  });

  final int totalOrders;
  final int paidOrders;
  final int openOrders;
  final int totalSpendMinor;
  final int paidSpendMinor;
  final Map<String, int> byStatus;

  /// Last 6 calendar months, oldest first: (label, minor units).
  final List<(String, int)> spendByMonth;
}

abstract final class DeriveOrderAnalytics {
  static OrderAnalytics call(List<Order> orders, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final byStatus = <String, int>{};
    var paid = 0;
    var open = 0;
    var totalSpend = 0;
    var paidSpend = 0;
    final months = <(int, int), int>{};
    for (final order in orders) {
      final status = order.status ?? 'unknown';
      byStatus[status] = (byStatus[status] ?? 0) + 1;
      final total = order.totalMinor ?? 0;
      if (status != 'cancelled' && status != 'canceled') {
        totalSpend += total;
      }
      if (order.isPaid) {
        paid++;
        paidSpend += total;
      } else if (status != 'cancelled' && status != 'canceled') {
        open++;
      }
      final created = order.createdAt;
      if (created != null && status != 'cancelled' && status != 'canceled') {
        final key = (created.year, created.month);
        months[key] = (months[key] ?? 0) + total;
      }
    }
    const monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final spendByMonth = <(String, int)>[];
    for (var i = 5; i >= 0; i--) {
      final month = DateTime(reference.year, reference.month - i);
      spendByMonth.add(
        (
          monthNames[month.month - 1],
          months[(month.year, month.month)] ?? 0,
        ),
      );
    }
    return OrderAnalytics(
      totalOrders: orders.length,
      paidOrders: paid,
      openOrders: open,
      totalSpendMinor: totalSpend,
      paidSpendMinor: paidSpend,
      byStatus: byStatus,
      spendByMonth: spendByMonth,
    );
  }
}
