/// Pure-Dart data-rights entities (wave 57): self-service data
/// export and account/workspace erasure.
///
/// Shapes verified against the backend handler
/// (`apps/api/src/features/data_rights.rs`): flat status response,
/// `{request}` mutation responses, legal-hold preserved counts.
/// The backend is the boundary — permission scope, step-up,
/// cooling-off and legal hold are all enforced server-side; the
/// client only renders what the server reports.
final class LegalHoldCounts {
  const LegalHoldCounts({
    this.invoicesPreserved = 0,
    this.ordersPreserved = 0,
    this.legalAcceptancesPreserved = 0,
    this.paymentsPreserved = 0,
    this.auditEventsPreserved = 0,
  });

  /// Records kept (anonymized) after erasure for legal reasons.
  final int invoicesPreserved;
  final int ordersPreserved;
  final int legalAcceptancesPreserved;
  final int paymentsPreserved;
  final int auditEventsPreserved;

  int get total =>
      invoicesPreserved +
      ordersPreserved +
      legalAcceptancesPreserved +
      paymentsPreserved +
      auditEventsPreserved;
}

final class ErasureRequest {
  const ErasureRequest({
    required this.id,
    required this.kind,
    required this.status,
    this.reason,
    this.coolingOffUntil,
    this.createdAt,
  });

  final String id;

  /// `account` or `workspace`.
  final String kind;

  /// e.g. `pending`, `cancelled`, `executed`.
  final String status;
  final String? reason;

  /// Server timestamp; execution is refused before it elapses.
  final DateTime? coolingOffUntil;
  final DateTime? createdAt;

  bool get coolingOffElapsed =>
      coolingOffUntil != null && !DateTime.now().isBefore(coolingOffUntil!);
}

final class DataRightsStatus {
  const DataRightsStatus({
    required this.canOwn,
    required this.canWorkspace,
    required this.formats,
    required this.canRequestAccount,
    required this.canRequestWorkspace,
    required this.accountBlockedOwnsSharedWorkspace,
    required this.accountLegalHold,
    required this.workspaceLegalHold,
    this.sectionRowCap,
    this.workspaceSlug,
    this.coolingOffDays,
    this.pendingRequest,
  });

  /// Export capabilities.
  final bool canOwn;
  final bool canWorkspace;
  final List<String> formats;
  final int? sectionRowCap;

  /// Erasure capabilities.
  final bool canRequestAccount;
  final bool canRequestWorkspace;
  final String? workspaceSlug;
  final int? coolingOffDays;

  /// True when account erasure is blocked because the caller solely
  /// owns a workspace with other members.
  final bool accountBlockedOwnsSharedWorkspace;
  final ErasureRequest? pendingRequest;
  final LegalHoldCounts accountLegalHold;
  final LegalHoldCounts workspaceLegalHold;
}
