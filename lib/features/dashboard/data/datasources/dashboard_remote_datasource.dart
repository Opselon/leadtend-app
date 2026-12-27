/// The customer dashboard aggregates existing customer-scoped endpoints
/// (orders, billing, bookings, profile); it has no endpoint of its own.
abstract final class DashboardRemoteDataSource {
  static const endpoints = <String>[
    '/api/v1/orders',
    '/api/v1/customer/billing',
    '/api/v1/customer/bookings',
    '/api/v1/customer/profile',
  ];
}
