import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';

abstract interface class ProfileRepository {
  Future<Result<CustomerProfile>> profile();
  Future<Result<CustomerProfile>> update(ProfileInput input);

  /// Caller's own linked external identities (e.g. Google).
  Future<Result<IdentityList>> identities();

  /// Unlink one provider. The backend refuses (409) when it is the
  /// only sign-in method; that message is surfaced verbatim.
  Future<Result<void>> unlinkIdentity(String provider);

  /// Caller's legal-consent status (requires `legal.consent.view`).
  Future<Result<ConsentStatus>> consent();

  /// Record acceptance of all mandatory documents at the current
  /// version (requires `legal.consent.record`; source is the real
  /// origin, `account_settings`).
  Future<Result<ConsentStatus>> recordConsent();

  /// Grant or withdraw marketing consent (append-only server-side).
  Future<Result<ConsentStatus>> recordMarketingConsent(bool granted);
}
