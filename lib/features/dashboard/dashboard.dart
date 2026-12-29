// Public API of the `dashboard` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/app_notification.dart';
export 'domain/entities/customer_dashboard.dart';
export 'domain/repositories/dashboard_repository.dart';
export 'domain/repositories/notifications_repository.dart';
export 'domain/usecases/build_customer_dashboard.dart';
export 'presentation/controllers/dashboard_controller.dart';
export 'presentation/controllers/notifications_controller.dart';
export 'presentation/pages/customer_dashboard_page.dart';
