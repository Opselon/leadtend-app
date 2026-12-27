// Public API of the `crm_directory` bounded context (contacts +
// accounts). Cross-feature code imports this barrel only.
export 'domain/entities/directory.dart';
export 'domain/repositories/directory_repository.dart';
export 'domain/usecases/directory_usecases.dart';
export 'presentation/controllers/directory_controller.dart';
export 'presentation/pages/directory_detail_pages.dart';
export 'presentation/pages/directory_page.dart';
