import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/models/operations_models.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/repositories/operations_repository.dart';

final class OperationsRepositoryImpl implements OperationsRepository {
  const OperationsRepositoryImpl(this._remote);
  final OperationsRemoteDataSource _remote;

  @override
  Future<Result<Page<ApprovalItem>>> approvalQueue({
    String? kind,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.approvalQueue(kind, limit, offset);
    return result.fold(
      (json) => Ok(OperationsModels.approvals(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ApprovalReview>> approvalReview(
    String kind,
    String id,
  ) async {
    final result = await _remote.approvalReview(kind, id);
    return result.fold((json) => Ok(OperationsModels.review(json)), Err.new);
  }

  @override
  Future<Result<List<ApprovalEvent>>> approvalHistory(
    String kind,
    String id,
  ) async {
    final result = await _remote.approvalHistory(kind, id);
    return result.fold((json) => Ok(OperationsModels.history(json)), Err.new);
  }

  @override
  Future<Result<ApprovalReview>> approve(
    String kind,
    String id, {
    String? note,
  }) async {
    final result = await _remote.approve(kind, id, note?.trim());
    return result.fold((json) => Ok(OperationsModels.review(json)), Err.new);
  }

  @override
  Future<Result<ApprovalReview>> reject(
    String kind,
    String id, {
    String? note,
  }) async {
    final result = await _remote.reject(kind, id, note?.trim());
    return result.fold((json) => Ok(OperationsModels.review(json)), Err.new);
  }

  JsonMap _bulkBody(List<ApprovalRef> items, String? note) => {
        'items': [
          for (final item in items) {'kind': item.kind, 'id': item.id},
        ],
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      };

  @override
  Future<Result<BulkApprovalResult>> bulkApprove(
    List<ApprovalRef> items, {
    String? note,
  }) async {
    final result = await _remote.bulkApprove(_bulkBody(items, note));
    return result.fold(
      (json) => Ok(OperationsModels.bulkResult(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BulkApprovalResult>> bulkReject(
    List<ApprovalRef> items, {
    String? note,
  }) async {
    final result = await _remote.bulkReject(_bulkBody(items, note));
    return result.fold(
      (json) => Ok(OperationsModels.bulkResult(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ApprovalReview>> editMessageDraft(
    String id, {
    required String body,
    String? subject,
  }) async {
    final result = await _remote.editMessageDraft(id, {
      'body': body,
      if (subject != null && subject.trim().isNotEmpty)
        'subject': subject.trim(),
    });
    return result.fold((json) => Ok(OperationsModels.review(json)), Err.new);
  }

  @override
  Future<Result<ProposalEditResult>> editProposalDraft(
    String id, {
    required String title,
    required JsonMap content,
    required String pricingNote,
  }) async {
    final result = await _remote.editProposalDraft(id, {
      'title': title.trim(),
      'content': content,
      'pricing_note': pricingNote.trim(),
    });
    return result.fold(
      (json) => Ok(OperationsModels.proposalEdit(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ApprovalAging>> approvalAging() async {
    final result = await _remote.approvalAging();
    return result.fold((json) => Ok(OperationsModels.aging(json)), Err.new);
  }

  @override
  Future<Result<Page<CrmTask>>> tasks({
    bool onlyOpen = true,
    int limit = 100,
    int offset = 0,
  }) async {
    final result = await _remote.tasks(onlyOpen, limit, offset);
    return result.fold((json) => Ok(OperationsModels.tasks(json)), Err.new);
  }

  @override
  Future<Result<CrmTask>> createTask({
    required String title,
    required DateTime dueAt,
    String? notes,
    String? leadId,
  }) async {
    final result = await _remote.createTask({
      'title': title.trim(),
      'due_at': dueAt.toUtc().toIso8601String(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
    });
    return result.fold((json) => Ok(OperationsModels.task(json)), Err.new);
  }

  @override
  Future<Result<void>> completeTask(String id) async {
    final result = await _remote.completeTask(id);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<List<JsonRecord>>> team() async {
    final result = await _remote.team();
    return result.fold((json) => Ok(OperationsModels.team(json)), Err.new);
  }

  @override
  Future<Result<Page<JsonRecord>>> auditLogs({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.auditLogs(limit, offset);
    return result.fold((json) => Ok(OperationsModels.records(json)), Err.new);
  }

  @override
  Future<Result<JsonMap>> aiEngineStatus() => _remote.aiEngineStatus();

  @override
  Future<Result<Page<Booking>>> adminBookings({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.adminBookings(status, limit, offset);
    return result.fold(
      (json) => Ok(OperationsModels.bookings(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<JsonRecord>>> adminInvoices({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.adminInvoices(limit, offset);
    return result.fold((json) => Ok(OperationsModels.records(json)), Err.new);
  }

  @override
  Future<Result<Page<JsonRecord>>> pricingAdmin({
    int limit = 100,
    int offset = 0,
  }) async {
    final result = await _remote.pricingAdmin(limit, offset);
    return result.fold((json) => Ok(OperationsModels.records(json)), Err.new);
  }
}
