import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';

/// Staff sender-profiles port (4 backend operations). Exact
/// rbac_guard keys: list `sender_profiles.view`;
/// create/update/delete `sender_profiles.manage`. The UI
/// mirrors the keys and fetches nothing without
/// `sender_profiles.view`. Staff data is never cached
/// offline. Profiles are display identity only, never
/// credentials, and nothing here sends a message.
abstract interface class SenderProfilesRepository {
  /// Profiles for the workspace (`{items}` envelope,
  /// unpaginated, server-ordered by channel, default first,
  /// then display name). [channel] filters server-side; an
  /// unknown channel answers with the server message
  /// verbatim.
  Future<Result<List<SenderProfile>>> list({String? channel});

  /// Creates a profile (201). A duplicate handle on the same
  /// channel answers 409 with the server message verbatim.
  /// Marking an active profile default clears the previous
  /// default for that channel on the server.
  Future<Result<SenderProfile>> create(SenderProfileInput input);

  /// Updates a profile (PATCH, full replace). A missing id
  /// answers 404 verbatim.
  Future<Result<SenderProfile>> update(String id, SenderProfileInput input);

  /// Deletes one profile by id (204).
  Future<Result<void>> delete(String id);
}
