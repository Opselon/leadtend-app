import 'package:leadtend_app/core/domain/json_record.dart';

/// Server business-migration contract models (backend ADR 0051):
/// importable entities with template columns and the per-row
/// preview/commit report. Pure Dart; parsing tolerates missing
/// fields with honest defaults, never invented values.

/// One importable entity from `GET /migration/entities`.
final class MigrationEntity {
  const MigrationEntity({
    required this.entity,
    required this.label,
    required this.columns,
    required this.requiredColumns,
    required this.dedup,
    required this.currentRows,
  });

  factory MigrationEntity.fromJson(JsonMap json) => MigrationEntity(
    entity: json.str('entity') ?? '',
    label: json.str('label') ?? json.str('entity') ?? '',
    columns: json.stringList('columns'),
    requiredColumns: json.stringList('required_columns'),
    dedup: json.str('dedup') ?? '',
    currentRows: json.integer('current_rows') ?? 0,
  );

  final String entity;
  final String label;
  final List<String> columns;
  final List<String> requiredColumns;
  final String dedup;
  final int currentRows;

  /// CSV template (header row) the user can fill in a spreadsheet.
  String get templateCsv => '${columns.join(',')}\n';
}

/// Per-row import classification from preview/commit.
final class MigrationRowReport {
  const MigrationRowReport({
    required this.row,
    required this.action,
    required this.matchedBy,
    required this.errors,
  });

  factory MigrationRowReport.fromJson(JsonMap json) => MigrationRowReport(
    row: json.integer('row') ?? 0,
    action: json.str('action') ?? 'error',
    matchedBy: json.str('matched_by'),
    errors: json.stringList('errors'),
  );

  final int row;

  /// create | update | skip | error
  final String action;
  final String? matchedBy;
  final List<String> errors;
}

/// Preview/commit report. Counts are exact for the whole file.
final class MigrationReport {
  const MigrationReport({
    required this.jobId,
    required this.entity,
    required this.totalRows,
    required this.createRows,
    required this.updateRows,
    required this.skipRows,
    required this.errorRows,
    required this.unknownColumns,
    required this.rows,
    required this.rowsTruncated,
  });

  factory MigrationReport.fromJson(JsonMap json) => MigrationReport(
    jobId: json.str('job_id'),
    entity: json.str('entity') ?? '',
    totalRows: json.integer('total_rows') ?? 0,
    createRows: json.integer('create_rows') ?? 0,
    updateRows: json.integer('update_rows') ?? 0,
    skipRows: json.integer('skip_rows') ?? 0,
    errorRows: json.integer('error_rows') ?? 0,
    unknownColumns: json.stringList('unknown_columns'),
    rows: [
      for (final row in json.nestedList('rows'))
        MigrationRowReport.fromJson(row),
    ],
    rowsTruncated: json.boolean('rows_truncated') ?? false,
  );

  final String? jobId;
  final String entity;
  final int totalRows;
  final int createRows;
  final int updateRows;
  final int skipRows;
  final int errorRows;
  final List<String> unknownColumns;
  final List<MigrationRowReport> rows;
  final bool rowsTruncated;

  bool get hasErrors => errorRows > 0;
  int get applicableRows => createRows + updateRows;
}

/// Items of a `{items,total,limit,offset}` envelope.
List<JsonMap> itemsOf(Object? raw) {
  final map = raw is Map ? raw.cast<String, Object?>() : <String, Object?>{};
  final items = map['items'];
  if (items is! List) return const [];
  return [
    for (final item in items)
      if (item is Map) item.cast<String, Object?>(),
  ];
}
