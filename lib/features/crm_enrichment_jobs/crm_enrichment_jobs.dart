// Public API of the `crm_enrichment_jobs` bounded context
// (staff enrichment/verification queue: list, queue, patch).
// Cross-feature code imports this barrel only.
export 'domain/entities/enrichment_job.dart';
export 'domain/repositories/enrichment_jobs_repository.dart';
export 'domain/usecases/enrichment_job_usecases.dart';
export 'presentation/controllers/enrichment_jobs_controller.dart';
export 'presentation/pages/enrichment_jobs_page.dart';
