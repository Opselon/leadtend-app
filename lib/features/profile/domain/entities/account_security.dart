/// Pure-Dart account sign-in & privacy entities (wave 13).
///
/// Shapes verified against the backend OpenAPI (`IdentityListResponse`,
/// `IdentityDto`, `ConsentStatusResponse`) and the backend source
/// (`apps/api/src/features/legal.rs`, `auth_google.rs`). The backend is
/// the boundary: identities and consent rows are always the caller's own
/// (session + RLS), and unlinking the only credential is refused (409).
final class LinkedIdentity {
  const LinkedIdentity({
    required this.id,
    required this.provider,
    required this.issuer,
    this.email,
    this.displayName,
    this.createdAt,
    this.lastLoginAt,
  });

  final String id;

  /// Provider key, e.g. `google`.
  final String provider;
  final String issuer;
  final String? email;
  final String? displayName;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;
}

final class IdentityList {
  const IdentityList({required this.identities, required this.hasPassword});

  final List<LinkedIdentity> identities;

  /// Whether the account also has a password. Without one, the last
  /// linked identity is the only sign-in method and cannot be unlinked.
  final bool hasPassword;

  bool canUnlink(LinkedIdentity identity) =>
      hasPassword || identities.length > 1;
}

/// One append-only legal acceptance evidence row (caller's own).
final class ConsentAcceptance {
  const ConsentAcceptance({
    required this.documentKey,
    this.documentVersion,
    this.source,
    this.acceptedAt,
  });

  final String documentKey;
  final String? documentVersion;
  final String? source;
  final DateTime? acceptedAt;
}

final class ConsentStatus {
  const ConsentStatus({
    required this.currentVersion,
    required this.mandatoryDocuments,
    required this.missing,
    required this.consentCurrent,
    required this.acceptances,
    required this.marketingGranted,
    this.marketingSource,
    this.marketingUpdatedAt,
  });

  final String? currentVersion;
  final List<String> mandatoryDocuments;

  /// Mandatory document keys not yet accepted at the current version.
  final List<String> missing;
  final bool consentCurrent;
  final List<ConsentAcceptance> acceptances;
  final bool marketingGranted;
  final String? marketingSource;
  final DateTime? marketingUpdatedAt;
}
