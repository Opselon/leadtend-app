import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';

abstract interface class ProfileRepository {
  Future<Result<CustomerProfile>> profile();
  Future<Result<CustomerProfile>> update(ProfileInput input);
}
