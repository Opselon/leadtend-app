import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/billing/domain/repositories/billing_repository.dart';

final class GetBillingUseCase {
  const GetBillingUseCase(this._repository);
  final BillingRepository _repository;
  Future<Result<Billing>> call() => _repository.billing();
}
