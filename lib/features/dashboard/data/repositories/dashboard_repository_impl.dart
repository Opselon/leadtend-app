import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/billing/domain/repositories/billing_repository.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/customer_dashboard.dart';
import 'package:leadtend_app/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:leadtend_app/features/dashboard/domain/usecases/build_customer_dashboard.dart';
import 'package:leadtend_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';

/// Aggregates customer-scoped repositories. Orders are required; billing,
/// bookings and profile degrade honestly (null) when the session lacks
/// that permission instead of failing the whole dashboard.
///
/// Offline (issue #14): orders/billing/bookings may come from the
/// per-account cache; the dashboard is then stale as a whole, labelled
/// with the oldest component fetch time. Profile is never cached
/// (personal data), so it simply degrades to null offline.
final class DashboardRepositoryImpl implements DashboardRepository {
  const DashboardRepositoryImpl({
    required this._orders,
    required this._billing,
    required this._bookings,
    required this._profile,
  });

  final OrdersRepository _orders;
  final BillingRepository _billing;
  final BookingsRepository _bookings;
  final ProfileRepository _profile;

  @override
  Future<Result<Cached<CustomerDashboard>>> dashboard() async {
    final ordersResult = await _orders.list(limit: 200);
    final orders = ordersResult.valueOrNull;
    if (orders == null) return Err(ordersResult.failureOrNull!);
    final billing = await _billing.billing();
    final bookings = await _bookings.myBookings();
    final profile = await _profile.profile();
    final dashboard = BuildCustomerDashboard.call(
      orders: orders.value.items,
      billing: billing.valueOrNull?.value,
      bookings: bookings.valueOrNull?.value.items ?? const [],
      profile: profile.valueOrNull,
    );
    final components = <Cached<Object?>>[
      orders,
      if (billing.valueOrNull != null) billing.valueOrNull!,
      if (bookings.valueOrNull != null) bookings.valueOrNull!,
    ];
    final stale = components.where((c) => c.isStale).toList();
    if (stale.isEmpty) return Ok(Cached.fresh(dashboard));
    final oldest = stale
        .map((c) => c.fetchedAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return Ok(Cached.stale(dashboard, fetchedAt: oldest));
  }
}
