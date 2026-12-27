// Public API of the `crm_pipeline` bounded context (opportunities +
// pipeline stages). Cross-feature code imports this barrel only.
export 'domain/entities/pipeline.dart';
export 'domain/repositories/pipeline_repository.dart';
export 'domain/usecases/pipeline_usecases.dart';
export 'presentation/controllers/pipeline_controller.dart';
export 'presentation/pages/opportunity_detail_page.dart';
export 'presentation/pages/pipeline_page.dart';
