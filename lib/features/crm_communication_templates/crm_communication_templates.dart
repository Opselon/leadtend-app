// Public API of the `crm_communication_templates` bounded
// context (staff communication templates: list and create,
// record-only). Cross-feature code imports this barrel only.
export 'domain/entities/communication_template.dart';
export 'domain/repositories/communication_templates_repository.dart';
export 'domain/usecases/communication_template_usecases.dart';
export 'presentation/controllers/communication_templates_controller.dart';
export 'presentation/pages/communication_templates_page.dart';
