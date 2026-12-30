import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/customer_onboarding/data/datasources/customer_onboarding_remote_datasource.dart';
import 'package:leadtend_app/features/customer_onboarding/data/models/customer_onboarding_models.dart';
import 'package:leadtend_app/features/customer_onboarding/domain/entities/onboarding.dart';
import 'package:leadtend_app/features/customer_onboarding/domain/repositories/customer_onboarding_repository.dart';

final class CustomerOnboardingRepositoryImpl
    implements CustomerOnboardingRepository {
  const CustomerOnboardingRepositoryImpl(this._remote);
  final CustomerOnboardingRemoteDataSource _remote;

  /// Trimmed non-empty value or null (bodies omit absent fields;
  /// the server rejects unknown fields).
  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<Result<OnboardingState>> state() async {
    final result = await _remote.state();
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.state(json)),
      Err.new,
    );
  }

  @override
  Future<Result<OtpRequestResult>> requestEmailOtp() async {
    final result = await _remote.requestEmailOtp();
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.otpRequest(json)),
      Err.new,
    );
  }

  @override
  Future<Result<OtpVerifyResult>> verifyEmailOtp(String code) async {
    final result = await _remote.verifyEmailOtp(code.trim());
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.otpVerify(json)),
      Err.new,
    );
  }

  @override
  Future<Result<PhoneUpdateResult>> setPhone(String phone) async {
    final result = await _remote.setPhone(phone.trim());
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.phoneUpdate(json)),
      Err.new,
    );
  }

  @override
  Future<Result<OtpRequestResult>> requestPhoneOtp() async {
    final result = await _remote.requestPhoneOtp();
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.otpRequest(json)),
      Err.new,
    );
  }

  @override
  Future<Result<OtpVerifyResult>> verifyPhoneOtp(String code) async {
    final result = await _remote.verifyPhoneOtp(code.trim());
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.otpVerify(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BusinessLookupResult>> lookupBusiness(
    BusinessLookupInput input,
  ) async {
    final body = <String, Object?>{
      'phone': ?_clean(input.phone),
      'website': ?_clean(input.website),
      'business_name': ?_clean(input.businessName),
      'city': ?_clean(input.city),
    };
    final result = await _remote.lookupBusiness(body);
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.lookup(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ClaimResult>> claimBusiness(ClaimBusinessInput input) async {
    final body = <String, Object?>{
      'lead_id': ?_clean(input.leadId),
      'business_name': ?_clean(input.businessName),
      'phone': ?_clean(input.phone),
      'website': ?_clean(input.website),
      'city': ?_clean(input.city),
      'country': ?_clean(input.country),
      'category': ?_clean(input.category),
    };
    final result = await _remote.claimBusiness(body);
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.claim(json)),
      Err.new,
    );
  }

  @override
  Future<Result<OnboardingState>> saveNeeds(NeedsInput input) async {
    // goals/needs are required arrays server-side; timeframe is
    // only sent when chosen. source/invite_reference echo the
    // stored values: omitting source would reset it to
    // self_service and silently drop a support-invite fast track.
    final body = <String, Object?>{
      'goals': input.goals,
      'needs': input.needs,
      'timeframe': ?_clean(input.timeframe),
      if (input.source != null &&
          OnboardingRules.sources.contains(input.source))
        'source': input.source,
      'invite_reference': ?_clean(input.inviteReference),
    };
    final result = await _remote.saveNeeds(body);
    return result.fold(
      (json) => Ok(CustomerOnboardingModels.state(json)),
      Err.new,
    );
  }
}
