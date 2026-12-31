import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_insights/data/datasources/insights_remote_datasource.dart';
import 'package:leadtend_app/features/crm_insights/data/models/insights_models.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';
import 'package:leadtend_app/features/crm_insights/domain/repositories/insights_repository.dart';

/// No offline cache: staff search hits, revenue figures and graph
/// labels are never stored on device.
final class InsightsRepositoryImpl implements InsightsRepository {
  const InsightsRepositoryImpl(this._remote);
  final InsightsRemoteDataSource _remote;

  @override
  Future<Result<GlobalSearchResult>> globalSearch({
    required String query,
    int limit = 20,
  }) async => (await _remote.globalSearch(
    query,
    limit,
  )).fold((json) => Ok(InsightsModels.globalSearch(json)), Err.new);

  @override
  Future<Result<RevenueSummary>> revenueSummary() async =>
      (await _remote.revenueSummary()).fold(
        (json) => Ok(InsightsModels.revenueSummary(json)),
        Err.new,
      );

  @override
  Future<Result<UpcomingTasks>> upcomingTasks({int limit = 20}) async =>
      (await _remote.upcomingTasks(limit))
          .fold((json) => Ok(InsightsModels.upcomingTasks(json)), Err.new);

  @override
  Future<Result<GeoSummary>> geoSummary({int limit = 50}) async =>
      (await _remote.geoSummary(limit))
          .fold((json) => Ok(InsightsModels.geoSummary(json)), Err.new);

  @override
  Future<Result<RelationshipGraph>> relationshipGraph({
    int limit = 100,
  }) async =>
      (await _remote.relationshipGraph(limit))
          .fold((json) => Ok(InsightsModels.relationshipGraph(json)), Err.new);

  @override
  Future<Result<DiscoveryStatus>> discoveryStatus() async =>
      (await _remote.discoveryStatus()).fold(
        (json) => Ok(InsightsModels.discoveryStatus(json)),
        Err.new,
      );

  @override
  Future<Result<IntegrationsStatus>> integrationsStatus() async =>
      (await _remote.integrationsStatus()).fold(
        (json) => Ok(InsightsModels.integrationsStatus(json)),
        Err.new,
      );

  @override
  Future<Result<DiscoveryBudgetOverview>> discoveryBudget() async =>
      (await _remote.discoveryBudget()).fold(
        (json) => Ok(InsightsModels.discoveryBudget(json)),
        Err.new,
      );

  @override
  Future<Result<DiscoveryBudgetOverview>> updateDiscoveryBudget(
    String provider,
    DiscoveryBudgetInput input,
  ) async => (await _remote.updateDiscoveryBudget(
    provider,
    input,
  )).fold((json) => Ok(InsightsModels.discoveryBudget(json)), Err.new);

  @override
  Future<Result<DiscoveryCostLedger>> discoveryCostLedger({
    int limit = 50,
  }) async => (await _remote.discoveryCostLedger(limit))
      .fold((json) => Ok(InsightsModels.discoveryCostLedger(json)), Err.new);
}
