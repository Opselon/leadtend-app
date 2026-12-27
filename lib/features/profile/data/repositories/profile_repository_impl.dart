import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:leadtend_app/features/profile/data/models/profile_models.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';

final class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._remote);
  final ProfileRemoteDataSource _remote;

  @override
  Future<Result<CustomerProfile>> profile() async {
    final result = await _remote.profile();
    return result.fold((json) => Ok(ProfileModels.profile(json)), Err.new);
  }

  @override
  Future<Result<CustomerProfile>> update(ProfileInput input) async {
    final result = await _remote.update(input.toJson());
    return result.fold((json) => Ok(ProfileModels.profile(json)), Err.new);
  }
}
