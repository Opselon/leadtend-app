import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';

final _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

bool isUuid(String value) => _uuid.hasMatch(value.trim());

/// Mirrors the backend validation for create: lead_id must be a
/// UUID, kind must be one of [enrichmentJobKinds], priority must
/// be between -100 and 100 (the server answers 422 otherwise).
/// Returns an error message, or null when the input is sendable.
String? validateEnrichmentJobInput(EnrichmentJobInput input) {
  if (!isUuid(input.leadId)) return 'lead_id must be a valid UUID';
  if (!enrichmentJobKinds.contains(input.kind)) {
    return 'kind must be one of: ${enrichmentJobKinds.join(', ')}';
  }
  if (input.priority < -100 || input.priority > 100) {
    return 'priority must be between -100 and 100';
  }
  return null;
}

/// Builds the patch for [job] from the dialog values, sending only
/// what actually changed: a status equal to the current one and
/// an empty/unchanged last_error are omitted (COALESCE would keep
/// the stored value anyway, and last_error cannot be cleared).
/// Returns an error message via [validateEnrichmentJobPatch] when
/// the target status is not patchable.
EnrichmentJobPatch buildEnrichmentJobPatch(
  EnrichmentJob job, {
  required String status,
  required String lastError,
}) {
  final error = lastError.trim();
  return EnrichmentJobPatch(
    status: status == job.status ? null : status,
    lastError: error.isEmpty || error == (job.lastError ?? '') ? null : error,
  );
}

String? validateEnrichmentJobPatch(EnrichmentJobPatch patch) {
  if (patch.status != null && !enrichmentJobStatuses.contains(patch.status)) {
    return 'status must be one of: ${enrichmentJobStatuses.join(', ')}';
  }
  if (patch.isEmpty) return 'Nothing changed.';
  return null;
}

/// Client-side search over the already-loaded page(s): business
/// name, kind, status, ids and last_error, case-insensitively.
/// The status filter itself is server-side; this never pretends
/// to search jobs that are not loaded.
List<EnrichmentJob> filterEnrichmentJobs(
  List<EnrichmentJob> jobs, {
  String query = '',
}) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return jobs;
  return jobs.where((job) {
    return (job.businessName?.toLowerCase().contains(needle) ?? false) ||
        job.kind.toLowerCase().contains(needle) ||
        job.status.toLowerCase().contains(needle) ||
        job.id.toLowerCase().contains(needle) ||
        job.leadId.toLowerCase().contains(needle) ||
        (job.lastError?.toLowerCase().contains(needle) ?? false);
  }).toList();
}
