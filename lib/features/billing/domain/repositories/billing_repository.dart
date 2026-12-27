import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';

abstract interface class BillingRepository {
  Future<Result<Billing>> billing();
}
