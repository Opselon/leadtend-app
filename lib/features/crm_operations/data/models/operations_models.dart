import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/bookings/bookings.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';

abstract final class OperationsModels {
  static Page<ApprovalItem> approvals(JsonMap json) => Page(
        items: json
            .nestedList('items')
            .map((item) => ApprovalItem(JsonRecord(item)))
            .toList(growable: false),
        total: json.integer('total') ?? 0,
        limit: json.integer('limit') ?? 0,
        offset: json.integer('offset') ?? 0,
      );

  static ApprovalReview review(JsonMap json) =>
      ApprovalReview(JsonRecord(json));

  static List<ApprovalEvent> history(JsonMap json) => json
      .nestedList('items')
      .map((item) => ApprovalEvent(JsonRecord(item)))
      .toList(growable: false);

  static BulkApprovalResult bulkResult(JsonMap json) =>
      BulkApprovalResult(json);

  static ProposalEditResult proposalEdit(JsonMap json) =>
      ProposalEditResult(JsonRecord(json));

  static ApprovalAging aging(JsonMap json) => ApprovalAging(json);

  static Page<CrmTask> tasks(JsonMap json) => Page(
        items: json
            .nestedList('items')
            .map((item) => CrmTask(JsonRecord(item)))
            .toList(growable: false),
        total: json.integer('total') ?? 0,
        limit: json.integer('limit') ?? 0,
        offset: json.integer('offset') ?? 0,
      );

  static CrmTask task(JsonMap json) {
    final nested = json.nested('task');
    return CrmTask(JsonRecord(nested.isEmpty ? json : nested));
  }

  static List<JsonRecord> team(JsonMap json) =>
      json.nestedList('members').map(JsonRecord.new).toList(growable: false);

  static Page<JsonRecord> records(JsonMap json) => Page(
        items: json
            .nestedList('items')
            .map(JsonRecord.new)
            .toList(growable: false),
        total: json.integer('total') ?? 0,
        limit: json.integer('limit') ?? 0,
        offset: json.integer('offset') ?? 0,
      );

  static Page<Booking> bookings(JsonMap json) => Page(
        items: json
            .nestedList('items')
            .map((item) => Booking(JsonRecord(item)))
            .toList(growable: false),
        total: json.integer('total') ?? 0,
        limit: json.integer('limit') ?? 0,
        offset: json.integer('offset') ?? 0,
      );
}
