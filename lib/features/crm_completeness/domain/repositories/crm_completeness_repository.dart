import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';

/// CRM completeness port (16 backend operations, waves 61–62).
/// Exact rbac_guard keys: definitions list
/// `crm.custom_fields.view`; create/patch/archive/unarchive
/// `crm.custom_fields.manage` plus a fresh step-up server-side;
/// values read `crm.custom_fields.view` + entity view
/// (`leads.view`/`accounts.view`/`contacts.view`); values write
/// `crm.custom_fields.view` (guard floor) + entity update
/// (`leads.update`/`accounts.update`/`contacts.update`), no
/// step-up; timeline `crm.timeline.view` + entity view; export
/// and ledger `crm.export` (+ entity view for the download,
/// which is step-up gated). The UI mirrors the keys and fetches
/// nothing without them. Staff data is never cached offline.
abstract interface class CrmCompletenessRepository {
  /// Definitions, optionally filtered by entity type;
  /// archived ones only when [includeArchived] is true.
  Future<Result<List<CustomFieldDefinition>>> listDefinitions({
    String? entityType,
    bool includeArchived = false,
  });

  /// Creates a definition (201). A live field with the same
  /// key for the entity type answers 409 verbatim.
  Future<Result<CustomFieldDefinition>> createDefinition(
    CreateCustomFieldInput input,
  );

  /// Patches label/options/required/help/position; key, entity
  /// type and field type are immutable server-side.
  Future<Result<CustomFieldDefinition>> patchDefinition(
    String id,
    PatchCustomFieldInput input,
  );

  /// Archives a definition: values are kept, no new writes.
  Future<Result<CustomFieldDefinition>> archiveDefinition(String id);

  /// Restores an archived definition to live (409 when a live
  /// field with the same key already exists).
  Future<Result<CustomFieldDefinition>> unarchiveDefinition(String id);

  /// Stored values + live definitions for one record.
  Future<Result<CustomFieldValues>> values(String entityType, String entityId);

  /// Stores the complete value set for one record (PUT): a
  /// null value clears, required fields must be present and
  /// non-null, unknown/archived keys are rejected verbatim.
  Future<Result<CustomFieldValues>> putValues(
    String entityType,
    String entityId,
    Map<String, Object?> values,
  );

  /// Unified timeline page for one record, newest first.
  /// [kinds] is the backend's comma-separated kind filter;
  /// empty means all kinds.
  Future<Result<Page<CrmTimelineEntry>>> timeline(
    String entityType,
    String entityId, {
    List<String> kinds = const [],
    int limit = 50,
    int offset = 0,
  });

  /// Downloads one entity list as CSV or JSON. The file is
  /// permission-scoped server-side (assigned scope + lead
  /// field groups); truncation is reported, never silent.
  /// [viewId] resolves a saved view's filters server-side
  /// (the view must be shared or the caller's own, and match
  /// [entityType], or the server answers 404 verbatim).
  Future<Result<CrmExportFile>> export({
    required String entityType,
    required String format,
    bool includeCustomFields = true,
    String? viewId,
  });

  /// Export ledger page: own exports, or the workspace's when
  /// `crm.export` is held at all scope.
  Future<Result<Page<CrmExportRecord>>> exports({
    int limit = 50,
    int offset = 0,
  });

  /// Saved views visible to the caller: shared views plus own
  /// private views, optionally filtered by entity type
  /// (`crm.views.view`). No paging server-side; the per-owner
  /// cap is 50 per entity type.
  Future<Result<List<SavedView>>> listViews({String? entityType});

  /// Creates a saved view (201, `crm.views.manage`; shared
  /// views need manage at all scope). A duplicate name for
  /// this owner/entity answers 409 verbatim; the 50-view cap
  /// answers 422 verbatim.
  Future<Result<SavedView>> createView(CreateSavedViewInput input);

  /// One saved view (`crm.views.view`). Another user's
  /// private view answers 404 — existence is not revealed.
  Future<Result<SavedView>> getView(String id);

  /// Patches name/visibility/default/filters/columns/sort
  /// (`crm.views.manage`; shared writes need all scope).
  /// Entity type and owner are immutable server-side.
  Future<Result<SavedView>> patchView(String id, PatchSavedViewInput input);

  /// Deletes a saved view (204, `crm.views.manage`; shared
  /// views need all scope unless the caller owns a private
  /// one).
  Future<Result<void>> deleteView(String id);

  /// Makes the view the owner's default for its entity type
  /// (`crm.views.manage`, owner only — a shared view owned by
  /// someone else answers 403 verbatim). The owner's previous
  /// default for that entity type is cleared server-side.
  Future<Result<SavedView>> setDefaultView(String id);
}
