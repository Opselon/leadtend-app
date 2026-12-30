import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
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

  /// Export/erasure capabilities + pending request (wave 57,
  /// requires `data.export`).
  Future<Result<DataRightsStatus>> dataRightsStatus();

  /// Download the export bundle bytes (`own`|`workspace`,
  /// `json`|`csv`). Step-up required server-side; bytes are handed
  /// to the share sheet only, never cached or logged.
  Future<Result<List<int>>> exportData(String scope, String format);

  /// Request account/workspace erasure with the exact confirmation
  /// phrase. Step-up required server-side.
  Future<Result<ErasureRequest>> createErasureRequest(
    String kind,
    String confirmation,
    String? reason,
  );

  /// Cancel a pending erasure request. Step-up required.
  Future<Result<ErasureRequest>> cancelErasureRequest(String id);

  /// Execute a pending erasure request after cooling-off. The
  /// server refuses earlier; its message surfaces verbatim.
  Future<Result<ErasureRequest>> executeErasureRequest(String id);

  /// Fresh password-or-TOTP proof (`POST /api/v1/auth/step-up`);
  /// sent once, never stored.
  Future<Result<void>> stepUp({String? password, String? code});
}
