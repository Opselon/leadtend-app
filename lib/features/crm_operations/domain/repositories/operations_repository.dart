import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';

abstract interface class OperationsRepository {
  /// `GET /api/v1/approval-queue` — kind filters server-side; status and
  /// search have no server parameters.
  Future<Result<Page<ApprovalItem>>> approvalQueue({
    String? kind,
    int limit = 50,
    int offset = 0,
  });

  /// `GET /api/v1/approval-center/{kind}/{id}` — full review payload.
  Future<Result<ApprovalReview>> approvalReview(String kind, String id);

  /// `GET /api/v1/approval-center/{kind}/{id}/history` — append-only
  /// edit/approve/reject audit events with diffs.
  Future<Result<List<ApprovalEvent>>> approvalHistory(
    String kind,
    String id,
  );

  /// `POST /api/v1/approval-center/{kind}/{id}/approve`. Internal only:
  /// approval never sends anything (`sent: false` in the response).
  Future<Result<ApprovalReview>> approve(
    String kind,
    String id, {
    String? note,
  });

  /// `POST /api/v1/approval-center/{kind}/{id}/reject` with optional note.
  Future<Result<ApprovalReview>> reject(
    String kind,
    String id, {
    String? note,
  });

  /// `POST /api/v1/approval-center/bulk-approve` — per-item results;
  /// failures do not roll back successes. Never sends anything.
  Future<Result<BulkApprovalResult>> bulkApprove(
    List<ApprovalRef> items, {
    String? note,
  });

  /// `POST /api/v1/approval-center/bulk-reject` — per-item results.
  Future<Result<BulkApprovalResult>> bulkReject(
    List<ApprovalRef> items, {
    String? note,
  });

  /// `PATCH /api/v1/approval-center/message_draft/{id}` — guardrail-checked
  /// server-side; a pricing-guardrail violation returns 422.
  Future<Result<ApprovalReview>> editMessageDraft(
    String id, {
    required String body,
    String? subject,
  });

  /// `PATCH /api/v1/approval-center/proposal_draft/{id}` — creates a new
  /// proposal version awaiting approval (201); guardrail-checked.
  Future<Result<ProposalEditResult>> editProposalDraft(
    String id, {
    required String title,
    required JsonMap content,
    required String pricingNote,
  });

  /// `GET /api/v1/analytics/approval-aging` — queue aging summary.
  Future<Result<ApprovalAging>> approvalAging();

  Future<Result<Page<CrmTask>>> tasks({
    bool onlyOpen = true,
    int limit = 100,
    int offset = 0,
  });
  Future<Result<CrmTask>> createTask({
    required String title,
    required DateTime dueAt,
    String? notes,
    String? leadId,
  });
  Future<Result<void>> completeTask(String id);
  Future<Result<List<JsonRecord>>> team();
  Future<Result<Page<JsonRecord>>> auditLogs({int limit = 50, int offset = 0});
  Future<Result<JsonMap>> aiEngineStatus();
  Future<Result<Page<Booking>>> adminBookings({
    String? status,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Page<JsonRecord>>> adminInvoices({
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Page<JsonRecord>>> pricingAdmin({
    int limit = 100,
    int offset = 0,
  });
}
