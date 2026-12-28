import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_sender_profiles/data/datasources/sender_profiles_remote_datasource.dart';
import 'package:leadtend_app/features/crm_sender_profiles/data/models/sender_profile_models.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/repositories/sender_profiles_repository.dart';

final class SenderProfilesRepositoryImpl implements SenderProfilesRepository {
  const SenderProfilesRepositoryImpl(this._remote);
  final SenderProfilesRemoteDataSource _remote;

  @override
  Future<Result<List<SenderProfile>>> list({String? channel}) async {
    final result = await _remote.list(channel: channel);
    return result.fold((json) => Ok(SenderProfileModels.list(json)), Err.new);
  }

  @override
  Future<Result<SenderProfile>> create(SenderProfileInput input) async {
    final result = await _remote.create(SenderProfileModels.body(input));
    return result.fold((json) => Ok(SenderProfileModels.saved(json)), Err.new);
  }

  @override
  Future<Result<SenderProfile>> update(
    String id,
    SenderProfileInput input,
  ) async {
    final result = await _remote.update(id, SenderProfileModels.body(input));
    return result.fold((json) => Ok(SenderProfileModels.saved(json)), Err.new);
  }

  @override
  Future<Result<void>> delete(String id) => _remote.delete(id);
}
