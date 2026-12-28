// Public API of the `crm_email_domain_checks` bounded
// context (staff email domain checks: operator-recorded
// SPF/DKIM/DMARC status, server checklist, record and
// delete). Cross-feature code imports this barrel only.
export 'domain/entities/email_domain_check.dart';
export 'domain/repositories/email_domain_checks_repository.dart';
export 'domain/usecases/email_domain_check_usecases.dart';
export 'presentation/controllers/email_domain_checks_controller.dart';
export 'presentation/pages/email_domain_checks_page.dart';
