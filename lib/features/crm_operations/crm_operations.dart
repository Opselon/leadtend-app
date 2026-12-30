// Public API of the `crm_operations` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/operations.dart';
export 'domain/repositories/operations_repository.dart';
export 'domain/usecases/operations_usecases.dart';
export 'presentation/controllers/operations_controller.dart';
export 'presentation/pages/approval_center_tab.dart';
export 'presentation/pages/approval_detail_page.dart';
export 'presentation/pages/operations_page.dart';
export 'presentation/pages/task_detail_page.dart';
export 'presentation/pages/trash_tab.dart';
export 'presentation/widgets/approval_widgets.dart';
