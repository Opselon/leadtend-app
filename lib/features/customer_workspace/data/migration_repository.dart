import 'dart:convert';

import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Business-migration + contacts/invoices endpoints (ADR 0049).
/// Own data only; financial figures are never cached on device.
/// Import preview writes nothing server-side; commit returns the
/// same per-row report plus the audit job id.
class MigrationRepository {
  const MigrationRepository(this._api);
  final ApiClient _api;

  static const _base = '/api/v1/customer';

  Future<Result<JsonMap>> entities() =>
      _api.getMap('$_base/migration/entities');

  Future<Result<JsonMap>> preview({
    required String entity,
    required String format,
    required String mode,
    required String filename,
    required List<int> bytes,
  }) => _api.postMap(
    '$_base/migration/preview',
    body: _importBody(entity, format, mode, filename, bytes),
  );

  Future<Result<JsonMap>> importFile({
    required String entity,
    required String format,
    required String mode,
    required String filename,
    required List<int> bytes,
  }) => _api.postMap(
    '$_base/migration/import',
    body: _importBody(entity, format, mode, filename, bytes),
  );

  JsonMap _importBody(
    String entity,
    String format,
    String mode,
    String filename,
    List<int> bytes,
  ) => {
    'entity': entity,
    'format': format,
    'mode': mode,
    'filename': filename,
    'content_base64': base64Encode(bytes),
  };

  Future<Result<Object?>> jobs({String? entity, int limit = 20}) => _api.getRaw(
    '$_base/migration/jobs',
    query: {'limit': limit, 'entity': ?entity},
  );

  /// CSV export in import-template columns (re-imports cleanly).
  /// Authenticated binary GET: the session cookie must ride along.
  Future<Result<String>> exportCsv(String entity) async {
    final result = await _api.getBytes(
      '$_base/migration/export?entity=$entity',
      accept: 'text/csv',
    );
    return result.fold(
      (bytes) => Ok(utf8.decode(bytes)),
      (failure) => Err(failure),
    );
  }

  Future<Result<Object?>> contacts({String? kind, String? query}) =>
      _api.getRaw(
        '$_base/contacts',
        query: {
          'limit': 100,
          'kind': ?kind,
          if (query != null && query.isNotEmpty) 'q': query,
        },
      );

  Future<Result<JsonMap>> createContact(JsonMap body) =>
      _api.postMap('$_base/contacts', body: body);

  Future<Result<void>> deleteContact(String id) =>
      _api.deleteVoid('$_base/contacts/$id');

  Future<Result<Object?>> invoices({String? status, String? query}) =>
      _api.getRaw(
        '$_base/invoices',
        query: {
          'limit': 100,
          'status': ?status,
          if (query != null && query.isNotEmpty) 'q': query,
        },
      );

  Future<Result<JsonMap>> invoiceSummary() =>
      _api.getMap('$_base/invoices/summary');

  Future<Result<JsonMap>> createInvoice(JsonMap body) =>
      _api.postMap('$_base/invoices', body: body);

  Future<Result<void>> deleteInvoice(String id) =>
      _api.deleteVoid('$_base/invoices/$id');
}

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
