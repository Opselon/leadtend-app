import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/customer_dashboard.dart';

abstract interface class DashboardRepository {
  Future<Result<CustomerDashboard>> dashboard();
}
