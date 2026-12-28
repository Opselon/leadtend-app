// Public API of the `crm_prospecting` bounded context (places
// search, place details, save-as-lead, provider status, history).
// Cross-feature code imports this barrel only.
export 'domain/entities/prospecting.dart';
export 'domain/repositories/prospecting_repository.dart';
export 'domain/usecases/prospecting_usecases.dart';
export 'presentation/controllers/prospecting_controller.dart';
export 'presentation/pages/prospecting_page.dart';
