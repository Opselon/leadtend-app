// Public API of the `crm_outreach` bounded context (outreach
// planner: queue, first batch, suppressions, settings — planning
// never sends). Cross-feature code imports this barrel only.
export 'domain/entities/outreach.dart';
export 'domain/repositories/outreach_repository.dart';
export 'presentation/controllers/outreach_controller.dart';
export 'presentation/pages/outreach_page.dart';
