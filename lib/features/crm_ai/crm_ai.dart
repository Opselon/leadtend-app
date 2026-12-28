// Public API of the `crm_ai` bounded context (AI Engine status,
// runs and suggestions; lead-analysis coverage/batches; provider
// status and usage). Cross-feature code imports this barrel only.
export 'domain/entities/ai.dart';
export 'domain/repositories/ai_repository.dart';
export 'presentation/controllers/ai_controller.dart';
export 'presentation/pages/ai_page.dart';
