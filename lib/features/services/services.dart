// Public API of the `services` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/service.dart';
export 'domain/repositories/services_repository.dart';
export 'domain/usecases/services_usecases.dart';
export 'presentation/controllers/services_controller.dart';
export 'presentation/pages/service_detail_page.dart';
export 'presentation/pages/services_page.dart';
