// Public API of the `crm_leads` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/lead.dart';
export 'domain/entities/lead_lifecycle.dart';
export 'domain/entities/lead_subresources.dart';
export 'domain/repositories/leads_repository.dart';
export 'domain/usecases/leads_usecases.dart';
export 'presentation/controllers/leads_controller.dart';
export 'presentation/pages/lead_detail_page.dart';
export 'presentation/pages/leads_page.dart';
export 'presentation/widgets/lead_subresource_sections.dart';
