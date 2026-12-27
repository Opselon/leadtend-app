import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_dashboard/data/datasources/crm_dashboard_remote_datasource.dart';
import 'package:leadtend_app/features/crm_dashboard/data/models/crm_dashboard_models.dart';
import 'package:leadtend_app/features/crm_dashboard/domain/entities/crm_dashboard.dart';
import 'package:leadtend_app/features/crm_dashboard/domain/repositories/crm_dashboard_repository.dart';

final class CrmDashboardRepositoryImpl implements CrmDashboardRepository {
  const CrmDashboardRepositoryImpl(this._remote);
  final CrmDashboardRemoteDataSource _remote;

  @override
  Future<Result<CrmSummary>> summary() async {
    final result = await _remote.summary();
    return result.fold((json) => Ok(CrmDashboardModels.summary(json)), Err.new);
  }

  @override
  Future<Result<({List<PipelineColumn> columns, int pipelineValueUsd})>>
      pipeline() async {
    final result = await _remote.pipeline();
    return result.fold(
      (json) => Ok(CrmDashboardModels.pipeline(json)),
      Err.new,
    );
  }
}
