import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/usecases/orders_usecases.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';

/// One real milestone in the customer's plan / work-done timeline.
/// Derived only from backend records (orders, bookings, invoices,
/// payments, profile). A dedicated customer work-plan endpoint does not
/// exist yet; see the tracked backend-gap issue in the repository.
final class WorkMilestone {
  const WorkMilestone({
    required this.title,
    required this.detail,
    required this.at,
    required this.kind,
    this.status,
  });
  final String title;
  final String detail;
  final DateTime at;

  /// order | booking | invoice | payment | profile
  final String kind;
  final String? status;
}

final class CustomerDashboard {
  const CustomerDashboard({
    required this.orders,
    required this.analytics,
    required this.billing,
    required this.bookings,
    required this.profile,
    required this.timeline,
    this.upcoming = const [],
  });
  final List<Order> orders;
  final OrderAnalytics analytics;
  final Billing? billing;
  final List<Booking> bookings;
  final CustomerProfile? profile;
  final List<WorkMilestone> timeline;

  /// Upcoming bookings, soonest first. Computed once by
  /// BuildCustomerDashboard — previously a getter that filtered and
  /// sorted on every widget build that touched it.
  final List<Booking> upcoming;
}
