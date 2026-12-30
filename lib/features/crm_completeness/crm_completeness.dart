// Public API of the `crm_completeness` bounded context
// (staff custom fields, unified record timeline, list export
// + ledger). Cross-feature code imports this barrel only.
export 'domain/entities/crm_completeness.dart';
export 'domain/repositories/crm_completeness_repository.dart';
export 'domain/usecases/crm_completeness_usecases.dart';
export 'presentation/controllers/crm_completeness_controller.dart';
export 'presentation/pages/crm_completeness_page.dart';
export 'presentation/widgets/record_sections.dart';
