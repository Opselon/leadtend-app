// Public API of the `crm_sender_profiles` bounded context
// (staff sender display-identity profiles per channel).
// Cross-feature code imports this barrel only.
export 'domain/entities/sender_profile.dart';
export 'domain/repositories/sender_profiles_repository.dart';
export 'domain/usecases/sender_profile_usecases.dart';
export 'presentation/controllers/sender_profiles_controller.dart';
export 'presentation/pages/sender_profiles_page.dart';
