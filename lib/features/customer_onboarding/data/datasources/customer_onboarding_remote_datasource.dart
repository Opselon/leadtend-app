import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Customer onboarding endpoints (wave 63). Flat JSON envelopes,
/// no step-up. OTP codes travel only in verify bodies and are
/// never logged or stored by the client.
final class CustomerOnboardingRemoteDataSource {
  const CustomerOnboardingRemoteDataSource(this._api);
  final ApiClient _api;

  static const _base = '/api/v1/customer/onboarding';

  Future<Result<JsonMap>> state() => _api.getMap(_base);

  Future<Result<JsonMap>> requestEmailOtp() =>
      _api.postMap('$_base/email-otp/request');

  Future<Result<JsonMap>> verifyEmailOtp(String code) =>
      _api.postMap('$_base/email-otp/verify', body: {'code': code});

  Future<Result<JsonMap>> setPhone(String phone) =>
      _api.putMap('$_base/phone', body: {'phone': phone});

  Future<Result<JsonMap>> requestPhoneOtp() =>
      _api.postMap('$_base/phone-otp/request');

  Future<Result<JsonMap>> verifyPhoneOtp(String code) =>
      _api.postMap('$_base/phone-otp/verify', body: {'code': code});

  Future<Result<JsonMap>> lookupBusiness(JsonMap body) =>
      _api.postMap('$_base/business/lookup', body: body);

  Future<Result<JsonMap>> claimBusiness(JsonMap body) =>
      _api.postMap('$_base/business/claim', body: body);

  Future<Result<JsonMap>> saveNeeds(JsonMap body) =>
      _api.putMap('$_base/needs', body: body);
}
