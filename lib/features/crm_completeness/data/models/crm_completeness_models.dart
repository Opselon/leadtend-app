import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';

/// Anti-corruption mappers: CRM completeness DTOs -> domain
/// entities, and editor inputs -> exact request bodies.
/// Missing fields stay null/empty; nothing is invented. A
/// `{data}` wrapper, if one ever appears around a bare row, is
/// unwrapped tolerantly.
abstract final class CrmCompletenessModels {
  static CustomFieldDefinition definition(JsonMap json) =>
      CustomFieldDefinition(
        id: json.str('id') ?? '',
        workspaceId: json.str('workspace_id') ?? '',
        entityType: json.str('entity_type') ?? '',
        key: json.str('key') ?? '',
        label: json.str('label') ?? '',
        fieldType: json.str('field_type') ?? '',
        options: json.stringList('options'),
        required: json.boolean('required') ?? false,
        helpText: json.str('help_text'),
        position: json.integer('position') ?? 0,
        archivedAt: json.date('archived_at'),
        createdAt: json.date('created_at'),
        updatedAt: json.date('updated_at'),
      );

  static List<CustomFieldDefinition> definitions(JsonMap json) =>
      json.nestedList('items').map(definition).toList();

  static CustomFieldDefinition definitionRow(JsonMap json) {
    final data = json.nested('data');
    return definition(data.str('id') != null ? data : json);
  }

  /// Exact `CreateCustomFieldRequest` keys. Options are sent
  /// only for select types (the server rejects them
  /// otherwise); empty help text is explicit null; position
  /// is omitted when unset (server default 0).
  static JsonMap createBody(CreateCustomFieldInput input) {
    final help = input.helpText?.trim() ?? '';
    return {
      'entity_type': input.entityType,
      'key': input.key.trim(),
      'label': input.label.trim(),
      'field_type': input.fieldType,
      if (input.fieldType == 'select' || input.fieldType == 'multi_select')
        'options': input.options,
      'required': input.required,
      'help_text': help.isEmpty ? null : help,
      'position': ?input.position,
    };
  }

  /// Exact `PatchCustomFieldRequest` keys; every field is
  /// present because presence is write intent.
  static JsonMap patchBody(PatchCustomFieldInput input) => {
    'label': input.label.trim(),
    'options': ?input.options,
    'required': input.required,
    'help_text': input.helpText.trim(),
    'position': input.position,
  };

  static CustomFieldValues values(JsonMap json) => CustomFieldValues(
    entityType: json.str('entity_type') ?? '',
    entityId: json.str('entity_id') ?? '',
    values: json.nested('values'),
    definitions: json.nestedList('definitions').map(definition).toList(),
  );

  /// Exact `PutCustomFieldValuesRequest` body: the complete
  /// value set, nulls included so clears are explicit.
  static JsonMap putValuesBody(
    String entityType,
    String entityId,
    Map<String, Object?> values,
  ) => {'entity_type': entityType, 'entity_id': entityId, 'values': values};

  static CrmTimelineEntry timelineEntry(JsonMap json) => CrmTimelineEntry(
    id: json.str('id') ?? '',
    kind: json.str('kind') ?? '',
    title: json.str('title') ?? '',
    detail: json.str('detail'),
    actorUserId: json.str('actor_user_id'),
    occurredAt: json.date('occurred_at'),
  );

  static Page<CrmTimelineEntry> timelinePage(JsonMap json) => Page(
    items: json.nestedList('items').map(timelineEntry).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// Exact `CrmExportRequest` keys for a whole-list export.
  /// Filters/ids are omitted (server defaults), never sent as
  /// invented empties; `view_id` is sent only when the user
  /// picked a saved view (wave 62).
  static JsonMap exportBody({
    required String entityType,
    required String format,
    required bool includeCustomFields,
    String? viewId,
  }) => {
    'entity_type': entityType,
    'format': format,
    'include_custom_fields': includeCustomFields,
    'view_id': ?viewId,
  };

  /// Builds the export file from the download response: the
  /// filename comes from `content-disposition` when the
  /// server sent one, rows/truncated from the `x-export-*`
  /// headers (null when absent, never guessed).
  static CrmExportFile exportFile(
    ({List<int> bytes, Map<String, String> headers}) response, {
    required String entityType,
    required String format,
  }) {
    final disposition = response.headers['content-disposition'] ?? '';
    final filename = RegExp(r'filename="?([^";]+)"?')
        .firstMatch(disposition)
        ?.group(1)
        ?.trim();
    final truncated = response.headers['x-export-truncated'];
    return CrmExportFile(
      bytes: response.bytes,
      filename: (filename == null || filename.isEmpty)
          ? 'leadtend-${entityType}s-export.$format'
          : filename,
      format: format,
      rows: int.tryParse(response.headers['x-export-rows'] ?? ''),
      truncated: truncated == null ? null : truncated == 'true',
    );
  }

  static CrmExportRecord exportRecord(JsonMap json) => CrmExportRecord(
    id: json.str('id') ?? '',
    userId: json.str('user_id') ?? '',
    entityType: json.str('entity_type') ?? '',
    format: json.str('format') ?? '',
    fieldGroups: json.stringList('field_groups'),
    rowCount: json.integer('row_count') ?? 0,
    byteCount: json.integer('byte_count') ?? 0,
    truncated: json.boolean('truncated') ?? false,
    sha256: json.str('sha256') ?? '',
    createdAt: json.date('created_at'),
  );

  static Page<CrmExportRecord> exportsPage(JsonMap json) => Page(
    items: json.nestedList('items').map(exportRecord).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static SavedView savedView(JsonMap json) => SavedView(
    id: json.str('id') ?? '',
    workspaceId: json.str('workspace_id') ?? '',
    ownerUserId: json.str('owner_user_id') ?? '',
    entityType: json.str('entity_type') ?? '',
    name: json.str('name') ?? '',
    visibility: json.str('visibility') ?? 'private',
    isDefault: json.boolean('is_default') ?? false,
    filters: json.nested('filters'),
    columns: json.stringList('columns'),
    sort: json.nested('sort'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static List<SavedView> savedViews(JsonMap json) =>
      json.nestedList('items').map(savedView).toList();

  static SavedView savedViewRow(JsonMap json) {
    final data = json.nested('data');
    return savedView(data.str('id') != null ? data : json);
  }

  /// Exact `CreateSavedViewRequest` keys. Filters/columns/
  /// sort are sent explicitly (empty means no filters, no
  /// pinned columns, no sort — the server stores them as-is).
  static JsonMap createViewBody(CreateSavedViewInput input) => {
    'entity_type': input.entityType,
    'name': input.name.trim(),
    'visibility': input.visibility,
    'is_default': input.isDefault,
    'filters': input.filters,
    'columns': input.columns,
    'sort': input.sort,
  };

  /// Exact `PatchSavedViewRequest` keys; every field is
  /// present because presence is write intent.
  static JsonMap patchViewBody(PatchSavedViewInput input) => {
    'name': input.name.trim(),
    'visibility': input.visibility,
    'is_default': input.isDefault,
    'filters': input.filters,
    'columns': input.columns,
    'sort': input.sort,
  };
}
