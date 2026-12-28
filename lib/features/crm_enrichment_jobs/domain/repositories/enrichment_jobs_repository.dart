import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';

/// Staff enrichment-jobs port (3 backend operations). Exact
/// rbac_guard keys: list `enrichment_jobs.view`; create and patch
/// `enrichment_jobs.manage`. The UI mirrors the keys and fetches
/// nothing without `enrichment_jobs.view`. Staff data is never
/// cached offline.
abstract interface class EnrichmentJobsRepository {
  /// One page of the queue (`{items,total}` envelope), ordered
  /// priority DESC, created_at ASC server-side. [status] filters
  /// server-side; null means all statuses.
  Future<Result<EnrichmentJobPage>> list({
    String? status,
    int limit = 50,
    int offset = 0,
  });

  /// Queues a job (201, `{data}` envelope). Unknown/out-of-scope
  /// lead, a second in-flight job of the same kind for the lead
  /// (409), an unknown kind or an out-of-range priority (422)
  /// answer with the server message verbatim.
  Future<Result<EnrichmentJob>> create(EnrichmentJobInput input);

  /// Patches status and/or last_error (200, `{data}` envelope).
  /// COALESCE semantics: omitted fields keep stored values, so
  /// last_error cannot be cleared here. Patching to `running`
  /// increments attempts server-side. Unknown id answers 404.
  Future<Result<EnrichmentJob>> patch(String id, EnrichmentJobPatch patch);
}
