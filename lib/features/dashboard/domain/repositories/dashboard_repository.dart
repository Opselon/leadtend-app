import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/customer_dashboard.dart';

abstract interface class DashboardRepository {
  /// Derived from own orders/billing/bookings; stale (labelled) when
  /// any component came from the offline cache.
  Future<Result<Cached<CustomerDashboard>>> dashboard();
}
