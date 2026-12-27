import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class AnalyticsRemoteDataSource {
  const AnalyticsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> executiveSummary() =>
      _api.getMap('/api/v1/analytics/executive-summary');

  Future<Result<JsonMap>> coverage() =>
      _api.getMap('/api/v1/analytics/coverage');

  Future<Result<JsonMap>> funnel(String dimension) => _api.getMap(
        '/api/v1/analytics/funnel',
        query: {'dimension': dimension},
      );

  Future<Result<JsonMap>> revenue() => _api.getMap('/api/v1/revenue/analytics');

  Future<Result<JsonMap>> approvalAging() =>
      _api.getMap('/api/v1/analytics/approval-aging');
}
