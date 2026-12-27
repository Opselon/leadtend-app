import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class OperationsRemoteDataSource {
  const OperationsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> approvalQueue(int limit, int offset) => _api.getMap(
        '/api/v1/approval-queue',
        query: {'limit': limit, 'offset': offset},
      );

  Future<Result<void>> approve(String kind, String id, String? note) =>
      _api.postVoid(
        '/api/v1/approval-queue/$kind/$id/approve',
        body: {if (note != null && note.isNotEmpty) 'note': note},
      );

  Future<Result<void>> reject(String kind, String id, String? note) =>
      _api.postVoid(
        '/api/v1/approval-queue/$kind/$id/reject',
        body: {if (note != null && note.isNotEmpty) 'note': note},
      );

  Future<Result<JsonMap>> tasks(bool onlyOpen, int limit, int offset) =>
      _api.getMap(
        '/api/v1/tasks',
        query: {'only_open': onlyOpen, 'limit': limit, 'offset': offset},
      );

  Future<Result<JsonMap>> createTask(JsonMap body) =>
      _api.postMap('/api/v1/tasks', body: body);

  Future<Result<JsonMap>> completeTask(String id) =>
      _api.postMap('/api/v1/tasks/$id/complete');

  Future<Result<JsonMap>> team() => _api.getMap('/api/v1/team');

  Future<Result<JsonMap>> auditLogs(int limit, int offset) => _api.getMap(
        '/api/v1/audit-logs',
        query: {'limit': limit, 'offset': offset},
      );

  Future<Result<JsonMap>> aiEngineStatus() =>
      _api.getMap('/api/v1/ai-engine/status');

  Future<Result<JsonMap>> adminBookings(
    String? status,
    int limit,
    int offset,
  ) =>
      _api.getMap(
        '/api/v1/bookings',
        query: {
          if (status != null && status.isNotEmpty) 'status': status,
          'limit': limit,
          'offset': offset,
        },
      );

  Future<Result<JsonMap>> adminInvoices(int limit, int offset) => _api.getMap(
        '/api/v1/invoices',
        query: {'limit': limit, 'offset': offset},
      );

  Future<Result<JsonMap>> pricingAdmin(int limit, int offset) => _api.getMap(
        '/api/v1/service-prices',
        query: {'limit': limit, 'offset': offset},
      );
}
