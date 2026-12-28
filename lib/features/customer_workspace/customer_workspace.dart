// Public API of the `customer_workspace` bounded context (the
// customer's own business profile, accounting, inventory, marketing
// and KPIs). Cross-feature code imports this barrel only.
export 'domain/entities/workspace.dart';
export 'domain/migration.dart';
export 'domain/repositories/customer_workspace_repository.dart';
export 'presentation/controllers/workspace_controller.dart';
export 'presentation/pages/accounting_page.dart';
export 'presentation/pages/business_page.dart';
export 'presentation/pages/contacts_invoices_page.dart';
export 'presentation/pages/migration_page.dart';
export 'presentation/pages/hub_page.dart';
export 'presentation/pages/inventory_page.dart';
export 'presentation/pages/kpi_section.dart';
export 'presentation/pages/marketing_page.dart';
export 'presentation/pages/migration_page.dart';
export 'presentation/pages/ops_documents_page.dart';
export 'presentation/pages/ops_pages.dart';
export 'presentation/widgets/workspace_widgets.dart';
