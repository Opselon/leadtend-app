// Public API of the `crm_growth` bounded context (contact triage,
// saved segments, sender profiles). Cross-feature code imports this
// barrel only.
export 'domain/entities/growth.dart';
export 'domain/repositories/growth_repository.dart';
export 'domain/usecases/growth_usecases.dart';
export 'presentation/controllers/growth_controller.dart';
export 'presentation/pages/growth_detail_pages.dart';
export 'presentation/pages/growth_page.dart';
