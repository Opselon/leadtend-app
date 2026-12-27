import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class CrmDashboardRemoteDataSource {
  const CrmDashboardRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> summary() => _api.getMap('/api/v1/dashboard/summary');

  Future<Result<JsonMap>> pipeline() =>
      _api.getMap('/api/v1/dashboard/pipeline');
}
