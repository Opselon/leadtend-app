import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/customer_onboarding/domain/entities/onboarding.dart';

/// Customer onboarding port (wave 63). Reads need
/// `customer.onboarding.view`; every mutation needs
/// `customer.onboarding.manage` (no step-up), all enforced
/// server-side. Nothing here is cached: email/phone are live-only
/// PII and every state shown is the server's.
abstract interface class CustomerOnboardingRepository {
  /// Full onboarding state + engine (requires
  /// `customer.onboarding.view`).
  Future<Result<OnboardingState>> state();

  /// Ask the server to email a 6-digit code. The code is never
  /// returned; an already-verified account answers
  /// `already_verified`.
  Future<Result<OtpRequestResult>> requestEmailOtp();

  /// Verify the emailed code. Server errors (`invalid code`,
  /// `code expired or not requested`, rate limit) surface verbatim.
  Future<Result<OtpVerifyResult>> verifyEmailOtp(String code);

  /// Store the phone number (7–15 digits, international). The
  /// answer carries the honest SMS provider state.
  Future<Result<PhoneUpdateResult>> setPhone(String phone);

  /// Ask for an SMS code. The server never fakes delivery:
  /// `not_configured` / `provider_not_integrated` are honest
  /// outcomes, not errors.
  Future<Result<OtpRequestResult>> requestPhoneOtp();

  /// Verify an SMS code (only meaningful once a provider is
  /// integrated server-side).
  Future<Result<OtpVerifyResult>> verifyPhoneOtp(String code);

  /// Exact-match public business candidates ("Is this your
  /// business?"), at most 5.
  Future<Result<BusinessLookupResult>> lookupBusiness(
    BusinessLookupInput input,
  );

  /// Claim a candidate (resend the matching lookup fields; the
  /// server re-matches and 403s otherwise) or file a manual claim
  /// (business name required). Always lands `pending`.
  Future<Result<ClaimResult>> claimBusiness(ClaimBusinessInput input);

  /// Save goals/needs/timeframe; returns the full refreshed state
  /// with engine offers.
  Future<Result<OnboardingState>> saveNeeds(NeedsInput input);
}
