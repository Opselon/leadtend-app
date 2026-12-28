// Public API of the `crm_bi` bounded context (BI dashboards/reports,
// KPI engine, usage analytics — contract issue #58).
// Cross-feature code imports this barrel only.
export 'domain/entities/bi.dart';
export 'domain/repositories/bi_repository.dart';
export 'presentation/controllers/bi_controller.dart';
export 'presentation/pages/bi_page.dart';
