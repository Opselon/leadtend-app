// Public API of the `crm_dashboard` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/crm_dashboard.dart';
export 'domain/repositories/crm_dashboard_repository.dart';
export 'domain/usecases/crm_dashboard_usecases.dart';
export 'presentation/controllers/crm_dashboard_controller.dart';
export 'presentation/pages/crm_dashboard_page.dart';
