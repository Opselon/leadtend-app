import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class ProfileRemoteDataSource {
  const ProfileRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> profile() => _api.getMap('/api/v1/customer/profile');

  Future<Result<JsonMap>> update(JsonMap body) =>
      _api.putMap('/api/v1/customer/profile', body: body);
}
