/// Email-domain-check domain (wave 33): operator-recorded
/// SPF/DKIM/DMARC status per sending domain. The system never
/// changes DNS and never sends mail from here, and a recorded
/// status is not a live verification — it is what an operator
/// recorded. Nothing in this feature is cached on device.
library;

/// Statuses accepted by the backend for each protocol
/// (nullable on the wire; an omitted/null status is stored as
/// `unknown`). Unknown status values returned by the server
/// still render verbatim.
const emailDomainCheckStatuses = ['unknown', 'configured', 'missing', 'failed'];

/// One recorded email domain check (bare row: list `items`
/// entries and the record/upsert response).
/// [configuredCount] is the server-computed number of
/// protocols (0–3) recorded as `configured`. [checkedBy] and
/// [checkedAt] are set by the server only when at least one
/// status is not `unknown`.
final class EmailDomainCheck {
  const EmailDomainCheck({
    required this.id,
    required this.workspaceId,
    required this.domain,
    required this.spfStatus,
    required this.dkimStatus,
    required this.dmarcStatus,
    this.notes,
    this.checkedBy,
    this.checkedAt,
    required this.configuredCount,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String workspaceId;
  final String domain;
  final String spfStatus;
  final String dkimStatus;
  final String dmarcStatus;
  final String? notes;
  final String? checkedBy;
  final DateTime? checkedAt;
  final int configuredCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// The list response: recorded checks plus the server-owned
/// checklist, shown verbatim. There is no pagination on this
/// endpoint.
final class EmailDomainCheckList {
  const EmailDomainCheckList({required this.checks, required this.checklist});
  final List<EmailDomainCheck> checks;

  /// Checklist strings exactly as the server returned them.
  final List<String> checklist;
}

/// Record inputs (`EmailDomainCheckRequest`). Recording is an
/// upsert by workspace + lower-cased domain and a full
/// replace: a status left as `unknown` and empty notes
/// overwrite whatever was recorded before. All three statuses
/// are always sent; empty notes are sent as explicit null.
final class EmailDomainCheckInput {
  const EmailDomainCheckInput({
    required this.domain,
    this.spfStatus = 'unknown',
    this.dkimStatus = 'unknown',
    this.dmarcStatus = 'unknown',
    this.notes,
  });
  final String domain;
  final String spfStatus;
  final String dkimStatus;
  final String dmarcStatus;
  final String? notes;
}
