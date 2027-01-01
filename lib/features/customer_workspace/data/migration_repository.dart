import 'dart:convert';

import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Business-migration + contacts/invoices endpoints (ADR 0052).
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

  /// One own contact, fetched fresh for the detail dialog
  /// (`customer.contacts.view`); never a stale list row.
  Future<Result<JsonMap>> contact(String id) =>
      _api.getMap('$_base/contacts/$id');

  Future<Result<JsonMap>> createContact(JsonMap body) =>
      _api.postMap('$_base/contacts', body: body);

  /// Full replace of one own contact
  /// (`customer.contacts.manage`, no step-up): omitted fields are
  /// erased server-side, so callers seed the form from the fresh
  /// single-contact GET and send the complete record.
  Future<Result<JsonMap>> updateContact(String id, JsonMap body) =>
      _api.putMap('$_base/contacts/$id', body: body);

  Future<Result<void>> deleteContact(String id) =>
      _api.deleteVoid('$_base/contacts/$id');

  /// Own sales invoices (ADR 0054, `customer.invoices.view`).
  /// Server page size clamps to 100; [offset] pages through the
  /// server `total`. Overdue is derived server-side at read time.
  Future<Result<Object?>> invoices({
    String? status,
    String? query,
    int offset = 0,
  }) => _api.getRaw(
    '$_base/invoices',
    query: {
      'limit': 100,
      'offset': offset,
      'status': ?status,
      if (query != null && query.isNotEmpty) 'q': query,
    },
  );

  Future<Result<JsonMap>> invoiceSummary() =>
      _api.getMap('$_base/invoices/summary');

  /// One own invoice, fetched fresh before viewing/editing so an
  /// edit never starts from a stale list row
  /// (`customer.invoices.view`).
  Future<Result<JsonMap>> invoice(String id) =>
      _api.getMap('$_base/invoices/$id');

  Future<Result<JsonMap>> createInvoice(JsonMap body) =>
      _api.postMap('$_base/invoices', body: body);

  /// Full replace (`customer.invoices.manage`); the body is the
  /// exact `CustomerInvoiceInput` shape.
  Future<Result<JsonMap>> updateInvoice(String id, JsonMap body) =>
      _api.putMap('$_base/invoices/$id', body: body);

  Future<Result<void>> deleteInvoice(String id) =>
      _api.deleteVoid('$_base/invoices/$id');
}
