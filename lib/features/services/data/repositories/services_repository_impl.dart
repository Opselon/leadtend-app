import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/services/data/datasources/services_remote_datasource.dart';
import 'package:leadtend_app/features/services/data/models/service_models.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/repositories/services_repository.dart';

final class ServicesRepositoryImpl implements ServicesRepository {
  const ServicesRepositoryImpl(this._remote);
  final ServicesRemoteDataSource _remote;

  @override
  Future<Result<Page<ServiceOffering>>> catalog({
    int limit = 200,
    int offset = 0,
  }) async {
    final result = await _remote.catalog(limit, offset);
    return result.fold((json) => Ok(ServiceModels.page(json)), Err.new);
  }

  @override
  Future<Result<ServicePlans>> plans(String serviceCode) async {
    final result = await _remote.plans(serviceCode);
    return result.fold((json) => Ok(ServiceModels.plans(json)), Err.new);
  }
}
