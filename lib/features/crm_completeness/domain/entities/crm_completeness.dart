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
