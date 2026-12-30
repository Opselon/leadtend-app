// Public API of the `customer_onboarding` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/onboarding.dart';
export 'domain/repositories/customer_onboarding_repository.dart';
export 'presentation/controllers/customer_onboarding_controller.dart';
export 'presentation/pages/customer_onboarding_page.dart';
