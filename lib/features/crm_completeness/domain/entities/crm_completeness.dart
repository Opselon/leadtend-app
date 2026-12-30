/// CRM completeness domain (wave 61): typed custom fields,
/// unified record timeline and permission-scoped list export.
/// Mirrors the real backend contract (ADR 0060/0063): entity
/// types are lead/account/contact, definitions are workspace
/// schema (key/entity/type immutable, archive keeps values),
/// values are a complete typed set per record, the timeline is
/// newest-first, and export is a file download plus an
/// append-only ledger. Nothing here is cached on device; staff
/// record data never touches offline storage.
library;

/// Entity kinds carrying custom fields, timelines and export.
const crmEntityTypes = ['lead', 'account', 'contact'];

/// Custom-field value types accepted by the backend.
const customFieldTypes = [
  'text',
  'number',
  'boolean',
  'date',
  'select',
  'multi_select',
  'url',
  'email',
  'phone',
];

/// Timeline entry kinds accepted by the backend filter.
const crmTimelineKinds = [
  'activity',
  'task',
  'opportunity',
  'audit',
  'created',
];

/// One custom-field definition (bare row; also the
/// create/patch/archive/unarchive response).
final class CustomFieldDefinition {
  const CustomFieldDefinition({
    required this.id,
    required this.workspaceId,
    required this.entityType,
    required this.key,
    required this.label,
    required this.fieldType,
    required this.options,
    required this.required,
    this.helpText,
    required this.position,
    this.archivedAt,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String workspaceId;
  final String entityType;

  /// Immutable slug; the export header is `custom_<key>`.
  final String key;
  final String label;
  final String fieldType;

  /// Options for select types, empty otherwise.
  final List<String> options;
  final bool required;
  final String? helpText;
  final int position;
  final DateTime? archivedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get archived => archivedAt != null;
  bool get needsOptions => fieldType == 'select' || fieldType == 'multi_select';
}

/// Create inputs (`CreateCustomFieldRequest`). Key, entity type
/// and field type become immutable once stored.
final class CreateCustomFieldInput {
  const CreateCustomFieldInput({
    required this.entityType,
    required this.key,
    required this.label,
    required this.fieldType,
    this.options = const [],
    this.required = false,
    this.helpText,
    this.position,
  });
  final String entityType;
  final String key;
  final String label;
  final String fieldType;
  final List<String> options;
  final bool required;
  final String? helpText;
  final int? position;
}

/// Patch inputs (`PatchCustomFieldRequest`): presence is write
/// intent, so every field is sent explicitly by the editor —
/// clearing help text sends an empty string, which the server
/// stores trimmed (an omitted key would keep the old value).
final class PatchCustomFieldInput {
  const PatchCustomFieldInput({
    required this.label,
    this.options,
    required this.required,
    required this.helpText,
    required this.position,
  });
  final String label;

  /// Null omits the key (non-select types carry no options;
  /// the server keeps the stored list when omitted).
  final List<String>? options;
  final bool required;
  final String helpText;
  final int position;
}

/// Stored values plus the live definitions for one record.
/// [values] maps field key to the typed JSON value; only set
/// values are present.
final class CustomFieldValues {
  const CustomFieldValues({
    required this.entityType,
    required this.entityId,
    required this.values,
    required this.definitions,
  });
  final String entityType;
  final String entityId;
  final Map<String, Object?> values;
  final List<CustomFieldDefinition> definitions;
}

/// One unified-timeline entry, newest first.
final class CrmTimelineEntry {
  const CrmTimelineEntry({
    required this.id,
    required this.kind,
    required this.title,
    this.detail,
    this.actorUserId,
    this.occurredAt,
  });

  /// Stable synthetic id: `<source>:<row id>`.
  final String id;
  final String kind;
  final String title;
  final String? detail;
  final String? actorUserId;
  final DateTime? occurredAt;
}

/// One row of the append-only export ledger.
final class CrmExportRecord {
  const CrmExportRecord({
    required this.id,
    required this.userId,
    required this.entityType,
    required this.format,
    required this.fieldGroups,
    required this.rowCount,
    required this.byteCount,
    required this.truncated,
    required this.sha256,
    this.createdAt,
  });
  final String id;
  final String userId;
  final String entityType;
  final String format;

  /// Lead field groups included in the file (empty for
  /// accounts/contacts, which are gated wholesale).
  final List<String> fieldGroups;
  final int rowCount;
  final int byteCount;

  /// True when the server row cap cut the export short.
  final bool truncated;

  /// SHA-256 (hex) of the delivered file bytes.
  final String sha256;
  final DateTime? createdAt;
}

/// A downloaded export file, handed to the share sheet only.
/// [rows]/[truncated] come from the server's `x-export-*`
/// headers; null when the server did not send them.
final class CrmExportFile {
  const CrmExportFile({
    required this.bytes,
    required this.filename,
    required this.format,
    this.rows,
    this.truncated,
  });
  final List<int> bytes;
  final String filename;
  final String format;
  final int? rows;
  final bool? truncated;
}

/// Saved-view visibility values accepted by the backend.
const savedViewVisibilities = ['private', 'shared'];

/// Filter keys a saved view may carry per entity type — the
/// backend's exact allowlist (`view_filter_keys`). Every value
/// is a non-blank string of at most 200 chars, except
/// `do_not_contact`, which is a boolean.
const savedViewFilterKeys = <String, List<String>>{
  'lead': [
    'search',
    'status',
    'segment',
    'country',
    'city',
    'assigned_to',
    'do_not_contact',
    'tag_id',
  ],
  'account': ['search', 'industry', 'country', 'city'],
  'contact': ['search', 'account_id'],
};

/// Column keys a saved view may pin per entity type — the
/// backend's exact allowlist (`view_column_keys`); a
/// `custom_<key>` column is additionally accepted server-side.
const savedViewColumnKeys = <String, List<String>>{
  'lead': [
    'business_name',
    'segment',
    'status',
    'city',
    'country_code',
    'category',
    'rating',
    'review_count',
    'phone',
    'email',
    'website_url',
    'proposed_price_usd',
    'assigned_to',
    'do_not_contact',
    'created_at',
    'updated_at',
  ],
  'account': [
    'name',
    'domain',
    'industry',
    'city',
    'country_code',
    'created_at',
    'updated_at',
  ],
  'contact': [
    'full_name',
    'job_title',
    'account_id',
    'created_at',
    'updated_at',
  ],
};

/// Sort fields a saved view may carry per entity type — the
/// backend's exact allowlist (`view_sort_keys`); direction is
/// `asc` or `desc`.
const savedViewSortKeys = <String, List<String>>{
  'lead': ['priority_rank', 'created_at', 'updated_at', 'business_name'],
  'account': ['name', 'created_at', 'updated_at'],
  'contact': ['full_name', 'created_at', 'updated_at'],
};

/// One saved CRM list view (wave 62). Definitions carry no
/// record data: applying a view still runs through the
/// caller's record scope server-side, so sharing a view never
/// widens anyone's data access. A private view belongs to its
/// owner; another user's private view answers 404.
final class SavedView {
  const SavedView({
    required this.id,
    required this.workspaceId,
    required this.ownerUserId,
    required this.entityType,
    required this.name,
    required this.visibility,
    required this.isDefault,
    required this.filters,
    required this.columns,
    required this.sort,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String workspaceId;
  final String ownerUserId;
  final String entityType;
  final String name;

  /// `private` (owner only) or `shared` (whole workspace).
  final String visibility;

  /// The owner's default view for this entity type (at most
  /// one per owner and entity type, enforced server-side).
  final bool isDefault;

  /// Allowlisted filter object (see [savedViewFilterKeys]).
  final Map<String, Object?> filters;

  /// Pinned display columns (see [savedViewColumnKeys]).
  final List<String> columns;

  /// `{field, direction}` sort object; either key may be
  /// absent when the server stored an empty sort.
  final Map<String, Object?> sort;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get shared => visibility == 'shared';
  String? get sortField => sort['field'] as String?;
  String? get sortDirection => sort['direction'] as String?;
}

/// Create inputs (`CreateSavedViewRequest`). Shared views
/// need `crm.views.manage` at all scope server-side; private
/// views need own scope or better. At most 50 views per owner
/// and entity type.
final class CreateSavedViewInput {
  const CreateSavedViewInput({
    required this.entityType,
    required this.name,
    this.visibility = 'private',
    this.isDefault = false,
    this.filters = const {},
    this.columns = const [],
    this.sort = const {},
  });
  final String entityType;
  final String name;
  final String visibility;
  final bool isDefault;
  final Map<String, Object?> filters;
  final List<String> columns;
  final Map<String, Object?> sort;
}

/// Patch inputs (`PatchSavedViewRequest`): presence is write
/// intent, so the editor sends every field explicitly —
/// clearing filters/columns/sort sends the empty value, which
/// the server stores (an omitted key would keep the old one).
/// Entity type and owner are immutable server-side.
final class PatchSavedViewInput {
  const PatchSavedViewInput({
    required this.name,
    required this.visibility,
    required this.isDefault,
    required this.filters,
    required this.columns,
    required this.sort,
  });
  final String name;
  final String visibility;
  final bool isDefault;
  final Map<String, Object?> filters;
  final List<String> columns;
  final Map<String, Object?> sort;
}
