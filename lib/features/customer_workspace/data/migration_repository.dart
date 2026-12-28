import 'dart:convert';

import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Business-migration + contacts/invoices endpoints (ADR 0050).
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
