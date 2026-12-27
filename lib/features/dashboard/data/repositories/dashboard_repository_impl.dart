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
final class DashboardRepositoryImpl implements DashboardRepository {
  const DashboardRepositoryImpl({
    required OrdersRepository orders,
    required BillingRepository billing,
    required BookingsRepository bookings,
    required ProfileRepository profile,
  })  : _orders = orders,
        _billing = billing,
        _bookings = bookings,
        _profile = profile;

  final OrdersRepository _orders;
  final BillingRepository _billing;
  final BookingsRepository _bookings;
  final ProfileRepository _profile;

  @override
  Future<Result<CustomerDashboard>> dashboard() async {
    final ordersResult = await _orders.list(limit: 200);
    final ordersPage = ordersResult.valueOrNull;
    if (ordersPage == null) return Err(ordersResult.failureOrNull!);
    final billing = await _billing.billing();
    final bookings = await _bookings.myBookings();
    final profile = await _profile.profile();
    return Ok(
      BuildCustomerDashboard.call(
        orders: ordersPage.items,
        billing: billing.valueOrNull,
        bookings: bookings.valueOrNull?.items ?? const [],
        profile: profile.valueOrNull,
      ),
    );
  }
}
