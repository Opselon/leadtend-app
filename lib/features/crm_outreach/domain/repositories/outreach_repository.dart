import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';

/// Staff outreach-planner port (9 backend operations). Reads are
/// gated by `outreach.view`, writes by `outreach.manage` in the
/// backend rbac_guard; the UI mirrors the same keys and fetches
/// nothing without them. Planning never sends. Staff data is never
/// cached offline.
abstract interface class OutreachRepository {
  Future<Result<OutreachQueuePage>> queue({
    String? status,
    String? plannedDate,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<OutreachQueueItem>> enqueue(EnqueueDraft draft);

  /// PatchOutreachItemRequest: done | skipped | cancelled.
  Future<Result<OutreachQueueItem>> setItemStatus(String id, String status);
  Future<Result<FirstBatch>> firstBatch();
  Future<Result<OutreachSettings>> settings();
  Future<Result<OutreachSettings>> updateSettings({
    required int dailyCap,
    required String windowStart,
    required String windowEnd,
  });
  Future<Result<Page<Suppression>>> suppressions({
    String? leadId,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Suppression>> createSuppression(SuppressionDraft draft);

  /// Removing a suppression does NOT auto-clear do_not_contact
  /// (backend contract) — the UI says so.
  Future<Result<void>> deleteSuppression(String id);
}
