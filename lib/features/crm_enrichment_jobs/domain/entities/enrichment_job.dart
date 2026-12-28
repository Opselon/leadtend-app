/// Enrichment-jobs domain (wave 31): the durable
/// enrichment/verification queue (`prospecting.enrichment_jobs`).
/// Jobs are staff workspace records; the workers that drain the
/// queue run server-side only. Nothing here is cached on device.
library;

/// Job kinds accepted by the backend (`ENRICHMENT_KINDS`, also the
/// table CHECK constraint). At most one queued/running job of a
/// kind may exist per lead (unique partial index -> 409).
const enrichmentJobKinds = [
  'provenance_verification',
  'contact_verification',
  'website_audit',
  'service_matching',
  'duplicate_review',
  'analysis',
];

/// Statuses a job row can actually hold (table CHECK constraint).
/// The patch endpoint's enum also lists `skipped`, but the table
/// rejects it, so the app never offers it as a patch target; a
/// `skipped` value returned by the server would still render
/// verbatim.
const enrichmentJobStatuses = [
  'queued',
  'running',
  'succeeded',
  'failed',
  'cancelled',
];

/// One queue row. [businessName] is joined in by the list endpoint
/// only; create/patch responses return the bare row without it.
final class EnrichmentJob {
  const EnrichmentJob({
    required this.id,
    required this.workspaceId,
    required this.leadId,
    this.businessName,
    required this.kind,
    required this.status,
    required this.priority,
    required this.attempts,
    this.lastError,
    this.requestedBy,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String workspaceId;
  final String leadId;
  final String? businessName;
  final String kind;
  final String status;

  /// -100..100; the list is ordered priority DESC, created_at ASC.
  final int priority;

  /// Incremented server-side each time the job is patched to
  /// `running`.
  final int attempts;
  final String? lastError;
  final String? requestedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  EnrichmentJob withBusinessName(String? name) => EnrichmentJob(
    id: id,
    workspaceId: workspaceId,
    leadId: leadId,
    businessName: businessName ?? name,
    kind: kind,
    status: status,
    priority: priority,
    attempts: attempts,
    lastError: lastError,
    requestedBy: requestedBy,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

/// One page of the queue plus the unpaginated server total.
final class EnrichmentJobPage {
  const EnrichmentJobPage({required this.jobs, required this.total});
  final List<EnrichmentJob> jobs;
  final int total;
}

/// Create inputs (`CreateEnrichmentJobRequest`). [priority] is
/// always sent explicitly (server default 0, range -100..100).
final class EnrichmentJobInput {
  const EnrichmentJobInput({
    required this.leadId,
    required this.kind,
    this.priority = 0,
  });
  final String leadId;
  final String kind;
  final int priority;
}

/// Patch inputs (`PatchEnrichmentJobRequest`). The server applies
/// COALESCE: an omitted/null field keeps the stored value, so
/// [lastError] can be set but never cleared through this endpoint.
/// Only fields the user actually changed are sent.
final class EnrichmentJobPatch {
  const EnrichmentJobPatch({this.status, this.lastError});
  final String? status;
  final String? lastError;

  bool get isEmpty => status == null && lastError == null;
}
