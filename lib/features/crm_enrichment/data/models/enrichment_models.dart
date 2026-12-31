import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';

/// Anti-corruption mappers: OpenAPI DTOs -> domain entities.
/// Object endpoints wrap the read model in `{data: {...}}`
/// (object-response envelope); list endpoints return `{items, total}`
/// (list-response envelope, no limit/offset echo). Missing fields stay
/// null; nothing is invented.
abstract final class EnrichmentModels {
  static JsonMap _data(JsonMap json) {
    final data = json['data'];
    return data is Map ? asJsonMap(data) : json;
  }

  static EnrichmentJobCounts jobCounts(JsonMap json) => EnrichmentJobCounts(
    queued: json.integer('queued') ?? 0,
    running: json.integer('running') ?? 0,
    succeeded: json.integer('succeeded') ?? 0,
    failed: json.integer('failed') ?? 0,
    skipped: json.integer('skipped') ?? 0,
    cancelled: json.integer('cancelled') ?? 0,
  );

  static EnrichmentRun run(JsonMap json) {
    final data = _data(json);
    return EnrichmentRun(
      id: data.str('id') ?? '',
      kind: data.str('kind'),
      status: data.str('status') ?? '',
      leadsConsidered: data.integer('leads_considered') ?? 0,
      jobsEnqueued: data.integer('jobs_enqueued') ?? 0,
      skippedNoWebsite: data.integer('skipped_no_website') ?? 0,
      skippedAlreadyInFlight: data.integer('skipped_already_in_flight') ?? 0,
      competitorEdgesInserted: data.integer('competitor_edges_inserted') ?? 0,
      requestedBy: data.str('requested_by'),
      createdAt: data.date('created_at'),
      startedAt: data.date('started_at'),
      finishedAt: data.date('finished_at'),
      jobs: data['jobs'] is Map ? jobCounts(data.nested('jobs')) : null,
    );
  }

  static EnrichmentCoverage coverage(JsonMap json) {
    final data = _data(json);
    final latest = data['latest_run'];
    return EnrichmentCoverage(
      leadsTotal: data.integer('leads_total') ?? 0,
      leadsWithWebsite: data.integer('leads_with_website') ?? 0,
      leadsWithoutWebsite: data.integer('leads_without_website') ?? 0,
      leadsAuditedSuccessfully: data.integer('leads_audited_successfully') ?? 0,
      leadsWithFailedAttempt: data.integer('leads_with_failed_attempt') ?? 0,
      leadsWithSkippedAttempt: data.integer('leads_with_skipped_attempt') ?? 0,
      leadsNeverAttempted: data.integer('leads_never_attempted') ?? 0,
      jobs: jobCounts(data.nested('jobs')),
      decisionMakersTotal: data.integer('decision_makers_total') ?? 0,
      leadsWithDecisionMaker: data.integer('leads_with_decision_maker') ?? 0,
      competitorEdges: data.integer('competitor_edges') ?? 0,
      basis: data.str('basis') ?? '',
      latestRun: latest is Map ? run(asJsonMap(latest)) : null,
    );
  }

  static DecisionMaker decisionMaker(JsonMap json) => DecisionMaker(
    id: json.str('id') ?? '',
    leadId: json.str('lead_id') ?? '',
    contactId: json.str('contact_id'),
    fullName: json.str('full_name') ?? '',
    role: json.str('role') ?? '',
    sourceUrl: json.str('source_url') ?? '',
    source: json.str('source') ?? '',
    evidence: json.str('evidence'),
    confidence: json.integer('confidence'),
    collectedAt: json.date('collected_at'),
    businessName: json.str('business_name'),
  );

  static Page<DecisionMaker> decisionMakerPage(
    JsonMap json, {
    required int limit,
    required int offset,
  }) => Page(
    items: json.nestedList('items').map(decisionMaker).toList(),
    total: json.integer('total') ?? 0,
    limit: limit,
    offset: offset,
  );

  static EdgeNode _node(JsonMap json) => EdgeNode(
    type: json.str('type') ?? '',
    id: json.str('id') ?? '',
    label: json.str('label') ?? '',
  );

  static RelationshipEdge edge(JsonMap json) => RelationshipEdge(
    id: json.str('id') ?? '',
    type: json.str('type') ?? '',
    source: _node(json.nested('source')),
    target: _node(json.nested('target')),
    label: json.str('label'),
    evidence: json.str('evidence'),
    confidence: json.integer('confidence'),
    sourceUrl: json.str('source_url'),
    sourceRecord: json.str('source_record'),
  );

  static Page<RelationshipEdge> edgePage(
    JsonMap json, {
    required int limit,
    required int offset,
  }) => Page(
    items: json.nestedList('items').map(edge).toList(),
    total: json.integer('total') ?? 0,
    limit: limit,
    offset: offset,
  );

  static JsonMap generateEdgesBody(int? maxEdges) => {'max_edges': ?maxEdges};

  static GenerateEdgesResult generateEdgesResult(JsonMap json) {
    final data = _data(json);
    return GenerateEdgesResult(
      candidates: data.integer('candidates') ?? 0,
      inserted: data.integer('inserted') ?? 0,
      competitorEdgesTotal: data.integer('competitor_edges_total') ?? 0,
      basis: data.str('basis') ?? '',
    );
  }

  static WebsiteAudit? _audit(Object? value) {
    if (value is! Map) return null;
    final json = asJsonMap(value);
    return WebsiteAudit(
      id: json.str('id') ?? '',
      leadId: json.str('lead_id') ?? '',
      jobId: json.str('job_id'),
      runId: json.str('run_id'),
      requestedUrl: json.str('requested_url') ?? '',
      finalUrl: json.str('final_url'),
      httpStatus: json.integer('http_status'),
      outcome: json.str('outcome') ?? '',
      failureReason: json.str('failure_reason'),
      failureDetail: json.str('failure_detail'),
      robotsStatus: json.str('robots_status') ?? '',
      signals: json.nested('signals'),
      responseBytes: json.integer('response_bytes'),
      durationMs: json.integer('duration_ms'),
      fetchedAt: json.date('fetched_at'),
    );
  }

  static LeadAudit leadAudit(JsonMap json) {
    final data = _data(json);
    final attempts = data.nested('attempts');
    return LeadAudit(
      leadId: data.str('lead_id') ?? '',
      latestSuccessfulAudit: _audit(data['latest_successful_audit']),
      latestAttempt: _audit(data['latest_attempt']),
      attemptsSucceeded: attempts.integer('succeeded') ?? 0,
      attemptsFailed: attempts.integer('failed') ?? 0,
      attemptsSkipped: attempts.integer('skipped') ?? 0,
      decisionMakers: data
          .nestedList('decision_makers')
          .map(decisionMaker)
          .toList(),
    );
  }

  static JsonMap createRunBody({List<String>? leadIds, int? limit}) => {
    'lead_ids': ?leadIds,
    'limit': ?limit,
  };
}
