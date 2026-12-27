import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class OperationsRemoteDataSource {
  const OperationsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> approvalQueue(
    String? kind,
    int limit,
    int offset,
  ) =>
      _api.getMap(
        '/api/v1/approval-queue',
        query: {
          if (kind != null && kind.isNotEmpty) 'kind': kind,
          'limit': limit,
          'offset': offset,
        },
      );

  Future<Result<JsonMap>> approvalReview(String kind, String id) =>
      _api.getMap('/api/v1/approval-center/$kind/$id');

  Future<Result<JsonMap>> approvalHistory(String kind, String id) =>
      _api.getMap('/api/v1/approval-center/$kind/$id/history');

  // Approval-center decisions take {note} (ApprovalDecisionNoteRequest)
  // and return the full review payload. Approval never sends anything.
  Future<Result<JsonMap>> approve(String kind, String id, String? note) =>
      _api.postMap(
        '/api/v1/approval-center/$kind/$id/approve',
        body: {if (note != null && note.isNotEmpty) 'note': note},
      );

  Future<Result<JsonMap>> reject(String kind, String id, String? note) =>
      _api.postMap(
        '/api/v1/approval-center/$kind/$id/reject',
        body: {if (note != null && note.isNotEmpty) 'note': note},
      );

  Future<Result<JsonMap>> bulkApprove(JsonMap body) =>
      _api.postMap('/api/v1/approval-center/bulk-approve', body: body);

  Future<Result<JsonMap>> bulkReject(JsonMap body) =>
      _api.postMap('/api/v1/approval-center/bulk-reject', body: body);

  Future<Result<JsonMap>> editMessageDraft(String id, JsonMap body) =>
      _api.patchMap('/api/v1/approval-center/message_draft/$id', body: body);

  Future<Result<JsonMap>> editProposalDraft(String id, JsonMap body) =>
      _api.patchMap('/api/v1/approval-center/proposal_draft/$id', body: body);

  Future<Result<JsonMap>> approvalAging() =>
      _api.getMap('/api/v1/analytics/approval-aging');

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
