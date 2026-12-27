import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:leadtend_app/features/profile/data/models/profile_models.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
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

  @override
  Future<Result<IdentityList>> identities() async {
    final result = await _remote.identities();
    return result.fold(
      (json) => Ok(AccountSecurityModels.identities(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> unlinkIdentity(String provider) =>
      _remote.unlinkIdentity(provider);

  @override
  Future<Result<ConsentStatus>> consent() async {
    final result = await _remote.consent();
    return result.fold(
      (json) => Ok(AccountSecurityModels.consent(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ConsentStatus>> recordConsent() async {
    final result = await _remote.recordConsent(const {
      'accept_terms': true,
      'accept_privacy': true,
      'accept_license': true,
      'accept_marketing': false,
      'source': 'account_settings',
    });
    return result.fold(
      (json) => Ok(AccountSecurityModels.consent(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ConsentStatus>> recordMarketingConsent(bool granted) async {
    final result = await _remote.recordMarketingConsent(granted);
    return result.fold(
      (json) => Ok(AccountSecurityModels.consent(json)),
      Err.new,
    );
  }
}
