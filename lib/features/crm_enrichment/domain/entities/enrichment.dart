/// Enrichment domain (wave 26): workspace website-audit coverage,
/// decision makers evidenced on leads' own websites, relationship
/// edges from stored records, per-lead audits and enrichment runs.
/// Runs enqueue jobs that drain asynchronously — a created run is
/// never proof that audits completed.
final class EnrichmentJobCounts {
  const EnrichmentJobCounts({
    required this.queued,
    required this.running,
    required this.succeeded,
    required this.failed,
    required this.skipped,
    required this.cancelled,
  });
  final int queued;
  final int running;
  final int succeeded;
  final int failed;
  final int skipped;
  final int cancelled;

  int get total => queued + running + succeeded + failed + skipped + cancelled;
}

/// One `prospecting.enrichment_runs` row. [jobs] is present on the
/// create/get-run responses; the coverage `latest_run` row has no
/// per-status job counts, so it stays null there.
final class EnrichmentRun {
  const EnrichmentRun({
    required this.id,
    required this.status,
    required this.leadsConsidered,
    required this.jobsEnqueued,
    required this.skippedNoWebsite,
    required this.skippedAlreadyInFlight,
    required this.competitorEdgesInserted,
    this.kind,
    this.requestedBy,
    this.createdAt,
    this.startedAt,
    this.finishedAt,
    this.jobs,
  });
  final String id;
  final String? kind;

  /// queued | running | completed (server-owned vocabulary).
  final String status;
  final int leadsConsidered;
  final int jobsEnqueued;
  final int skippedNoWebsite;
  final int skippedAlreadyInFlight;
  final int competitorEdgesInserted;
  final String? requestedBy;
  final DateTime? createdAt;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final EnrichmentJobCounts? jobs;
}

final class EnrichmentCoverage {
  const EnrichmentCoverage({
    required this.leadsTotal,
    required this.leadsWithWebsite,
    required this.leadsWithoutWebsite,
    required this.leadsAuditedSuccessfully,
    required this.leadsWithFailedAttempt,
    required this.leadsWithSkippedAttempt,
    required this.leadsNeverAttempted,
    required this.jobs,
    required this.decisionMakersTotal,
    required this.leadsWithDecisionMaker,
    required this.competitorEdges,
    required this.basis,
    this.latestRun,
  });
  final int leadsTotal;
  final int leadsWithWebsite;
  final int leadsWithoutWebsite;
  final int leadsAuditedSuccessfully;
  final int leadsWithFailedAttempt;
  final int leadsWithSkippedAttempt;
  final int leadsNeverAttempted;
  final EnrichmentJobCounts jobs;
  final int decisionMakersTotal;
  final int leadsWithDecisionMaker;
  final int competitorEdges;

  /// Server explanation of exactly what was counted, shown verbatim.
  final String basis;
  final EnrichmentRun? latestRun;
}

/// A decision maker evidenced on the lead's own website (or added
/// manually). [businessName] is joined by the list endpoint only.
final class DecisionMaker {
  const DecisionMaker({
    required this.id,
    required this.leadId,
    required this.fullName,
    required this.role,
    required this.sourceUrl,
    required this.source,
    this.contactId,
    this.evidence,
    this.confidence,
    this.collectedAt,
    this.businessName,
  });
  final String id;
  final String leadId;
  final String? contactId;
  final String fullName;
  final String role;
  final String sourceUrl;

  /// public_website | manual.
  final String source;
  final String? evidence;

  /// 0..100 when recorded.
  final int? confidence;
  final DateTime? collectedAt;
  final String? businessName;
}

final class EdgeNode {
  const EdgeNode({required this.type, required this.id, required this.label});
  final String type;
  final String id;
  final String label;
}

/// One stored relationship. [evidence] says why it exists; the
/// client never invents edges.
final class RelationshipEdge {
  const RelationshipEdge({
    required this.id,
    required this.type,
    required this.source,
    required this.target,
    this.label,
    this.evidence,
    this.confidence,
    this.sourceUrl,
    this.sourceRecord,
  });
  final String id;
  final String type;
  final EdgeNode source;
  final EdgeNode target;
  final String? label;
  final String? evidence;
  final int? confidence;
  final String? sourceUrl;
  final String? sourceRecord;
}

abstract final class EdgeTypes {
  static const all = [
    'competitor',
    'decision_maker',
    'works_at',
    'opportunity_for_lead',
    'opportunity_for_account',
    'lead_account',
  ];
}

/// Result of one competitor-edge generation pass, shown verbatim.
final class GenerateEdgesResult {
  const GenerateEdgesResult({
    required this.candidates,
    required this.inserted,
    required this.competitorEdgesTotal,
    required this.basis,
  });
  final int candidates;
  final int inserted;
  final int competitorEdgesTotal;
  final String basis;
}

/// One append-only website-audit attempt.
final class WebsiteAudit {
  const WebsiteAudit({
    required this.id,
    required this.leadId,
    required this.requestedUrl,
    required this.outcome,
    required this.robotsStatus,
    required this.signals,
    this.jobId,
    this.runId,
    this.finalUrl,
    this.httpStatus,
    this.failureReason,
    this.failureDetail,
    this.responseBytes,
    this.durationMs,
    this.fetchedAt,
  });
  final String id;
  final String leadId;
  final String? jobId;
  final String? runId;
  final String requestedUrl;
  final String? finalUrl;
  final int? httpStatus;

  /// succeeded | failed | skipped.
  final String outcome;
  final String? failureReason;
  final String? failureDetail;

  /// allowed | disallowed | not_found | unavailable | not_checked.
  final String robotsStatus;

  /// Server-recorded signal object, rendered as recorded.
  final Map<String, Object?> signals;
  final int? responseBytes;
  final int? durationMs;
  final DateTime? fetchedAt;
}

final class LeadAudit {
  const LeadAudit({
    required this.leadId,
    required this.attemptsSucceeded,
    required this.attemptsFailed,
    required this.attemptsSkipped,
    required this.decisionMakers,
    this.latestSuccessfulAudit,
    this.latestAttempt,
  });
  final String leadId;
  final WebsiteAudit? latestSuccessfulAudit;
  final WebsiteAudit? latestAttempt;
  final int attemptsSucceeded;
  final int attemptsFailed;
  final int attemptsSkipped;
  final List<DecisionMaker> decisionMakers;

  bool get hasAnyAttempt => latestAttempt != null;
}
