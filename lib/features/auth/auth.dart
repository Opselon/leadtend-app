// Public API of the `auth` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/google_sign_in.dart';
export 'domain/entities/session.dart';
export 'domain/repositories/auth_repository.dart';
export 'domain/repositories/google_deep_link_source.dart';
export 'domain/usecases/auth_usecases.dart';
export 'presentation/controllers/auth_controller.dart';
export 'presentation/controllers/google_sign_in_controller.dart';
export 'presentation/pages/login_page.dart';
export 'presentation/pages/password_pages.dart';
export 'presentation/pages/register_page.dart';
export 'presentation/widgets/auth_widgets.dart';
