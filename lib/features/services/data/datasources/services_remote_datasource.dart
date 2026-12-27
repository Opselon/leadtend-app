import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class ServicesRemoteDataSource {
  const ServicesRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> catalog(int limit, int offset) => _api.getMap(
        '/api/v1/public/pricing',
        query: {'limit': limit, 'offset': offset},
      );

  Future<Result<JsonMap>> plans(String serviceCode) =>
      _api.getMap('/api/v1/public/services/$serviceCode/plans');
}
