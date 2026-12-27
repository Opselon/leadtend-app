import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_analytics/data/datasources/analytics_remote_datasource.dart';
import 'package:leadtend_app/features/crm_analytics/data/models/analytics_models.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';
import 'package:leadtend_app/features/crm_analytics/domain/repositories/analytics_repository.dart';

final class AnalyticsRepositoryImpl implements AnalyticsRepository {
  const AnalyticsRepositoryImpl(this._remote);
  final AnalyticsRemoteDataSource _remote;

  @override
  Future<Result<ExecutiveSummary>> executiveSummary() async {
    final result = await _remote.executiveSummary();
    return result.fold(
      (json) => Ok(AnalyticsModels.executiveSummary(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Coverage>> coverage() async {
    final result = await _remote.coverage();
    return result.fold((json) => Ok(AnalyticsModels.coverage(json)), Err.new);
  }

  @override
  Future<Result<List<FunnelRow>>> funnel({String dimension = 'status'}) async {
    final result = await _remote.funnel(dimension);
    return result.fold((json) => Ok(AnalyticsModels.funnel(json)), Err.new);
  }

  @override
  Future<Result<JsonMap>> revenue() async {
    final result = await _remote.revenue();
    return result.fold((json) => Ok(AnalyticsModels.revenue(json)), Err.new);
  }

  @override
  Future<Result<JsonMap>> approvalAging() => _remote.approvalAging();
}
