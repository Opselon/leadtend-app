import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';

/// Anti-corruption mappers: enrichment-job DTOs -> domain
/// entities. Verified against the backend source: list rows are
/// `to_jsonb(job)` plus a joined `business_name`; create/patch
/// return the bare row inside `{data}`. Missing fields stay
/// null/empty; nothing is invented.
abstract final class EnrichmentJobModels {
  static EnrichmentJob job(JsonMap json) => EnrichmentJob(
    id: json.str('id') ?? '',
    workspaceId: json.str('workspace_id') ?? '',
    leadId: json.str('lead_id') ?? '',
    businessName: json.str('business_name'),
    kind: json.str('kind') ?? '',
    status: json.str('status') ?? '',
    priority: json.integer('priority') ?? 0,
    attempts: json.integer('attempts') ?? 0,
    lastError: json.str('last_error'),
    requestedBy: json.str('requested_by'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static EnrichmentJobPage page(JsonMap json) {
    final jobs = json.nestedList('items').map(job).toList();
    return EnrichmentJobPage(
      jobs: jobs,
      total: json.integer('total') ?? jobs.length,
    );
  }

  static EnrichmentJob dataJob(JsonMap json) => job(json.nested('data'));

  /// Exact request keys only; priority is always sent explicitly.
  static JsonMap createBody(EnrichmentJobInput input) => {
    'lead_id': input.leadId.trim(),
    'kind': input.kind,
    'priority': input.priority,
  };

  /// Only changed fields: the server COALESCEs omitted fields
  /// with the stored values.
  static JsonMap patchBody(EnrichmentJobPatch patch) => {
    if (patch.status != null) 'status': patch.status,
    if (patch.lastError != null) 'last_error': patch.lastError,
  };
}
