import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class BillingRemoteDataSource {
  const BillingRemoteDataSource(this._api);
  final ApiClient _api;
  Future<Result<JsonMap>> billing() => _api.getMap('/api/v1/customer/billing');
}
