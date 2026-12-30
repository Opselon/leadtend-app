import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';

/// CRM completeness port (10 backend operations, wave 61).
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
  Future<Result<CrmExportFile>> export({
    required String entityType,
    required String format,
    bool includeCustomFields = true,
  });

  /// Export ledger page: own exports, or the workspace's when
  /// `crm.export` is held at all scope.
  Future<Result<Page<CrmExportRecord>>> exports({
    int limit = 50,
    int offset = 0,
  });
}
