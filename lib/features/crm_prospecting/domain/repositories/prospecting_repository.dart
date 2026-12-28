import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';

/// Staff prospecting port (5 backend operations). Exact
/// rbac_guard keys: search + place details `prospecting.search`,
/// save `prospecting.save`, history `prospecting.history.view`;
/// provider status has no rbac_guard entry (authenticated member).
/// The UI mirrors the keys and fetches nothing without them.
/// Provider results are transient and never cached offline.
abstract interface class ProspectingRepository {
  Future<Result<ProviderStatus>> providerStatus();
  Future<Result<ProspectingSearchPage>> search(ProspectingSearchInput input);
  Future<Result<PlaceSummary>> placeDetails(String placeId);

  /// Saves a prospect as a lead (201). [segment] null = server
  /// derives from the website presence. [notes] is only sent when
  /// non-empty; the server additionally requires the internal
  /// lead-field permission for notes and answers 403 otherwise.
  /// Saving the same place twice in one workspace answers 409.
  Future<Result<SavedProspectLead>> save(
    PlaceSummary place, {
    required String provider,
    String? segment,
    String? notes,
  });

  /// Recent searches, newest first. [limit] is clamped server-side
  /// to 1..200 (default 50); the envelope is `{items}` only, with
  /// no total — a full page is the only "maybe more" signal.
  Future<Result<List<SearchHistoryEntry>>> history({int limit = 50});
}
