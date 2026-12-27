import 'package:leadtend_app/core/domain/json_record.dart';

/// Staff operations records: approvals, tasks, team, audit, AI status.
final class ApprovalItem {
  const ApprovalItem(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get kind => fields.str('kind') ?? '';
  String get businessName => fields.str('business_name') ?? 'Lead';
  String? get excerpt => fields.str('excerpt');
  String? get leadId => fields.str('lead_id');
  DateTime? get createdAt => record.createdAt;
}

final class CrmTask {
  const CrmTask(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get title => fields.str('title') ?? 'Task';
  String? get notes => fields.str('notes');
  DateTime? get dueAt => fields.date('due_at');
  DateTime? get completedAt => fields.date('completed_at');
  String? get leadId => fields.str('lead_id');
  bool get isOpen => completedAt == null;
  bool get isOverdue =>
      isOpen && dueAt != null && dueAt!.isBefore(DateTime.now());
}
