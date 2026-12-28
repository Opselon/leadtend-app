// Public API of the `crm_email_templates` bounded context
// (staff email templates: list, create, edit, delete).
// Cross-feature code imports this barrel only.
export 'domain/entities/email_template.dart';
export 'domain/repositories/email_templates_repository.dart';
export 'domain/usecases/email_template_usecases.dart';
export 'presentation/controllers/email_templates_controller.dart';
export 'presentation/pages/email_templates_page.dart';
