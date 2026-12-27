import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/billing/data/datasources/billing_remote_datasource.dart';
import 'package:leadtend_app/features/billing/data/models/billing_models.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/billing/domain/repositories/billing_repository.dart';

final class BillingRepositoryImpl implements BillingRepository {
  const BillingRepositoryImpl(this._remote);
  final BillingRemoteDataSource _remote;

  @override
  Future<Result<Billing>> billing() async {
    final result = await _remote.billing();
    return result.fold((json) => Ok(BillingModels.billing(json)), Err.new);
  }
}
