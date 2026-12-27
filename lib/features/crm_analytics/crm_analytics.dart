// Public API of the `crm_analytics` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/analytics.dart';
export 'domain/repositories/analytics_repository.dart';
export 'domain/usecases/analytics_usecases.dart';
export 'presentation/controllers/analytics_controller.dart';
export 'presentation/pages/analytics_page.dart';
