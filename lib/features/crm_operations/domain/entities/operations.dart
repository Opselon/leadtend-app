import 'package:leadtend_app/core/domain/json_record.dart';

/// Staff operations records: approvals, tasks, team, audit, AI status.
///
/// Approval invariant (server-enforced, mirrored here): approving a draft
/// only changes its internal status. Nothing is ever sent by approval —
/// every decision response carries `sent: false`.
abstract final class ApprovalKind {
  static const messageDraft = 'message_draft';
  static const proposalDraft = 'proposal_draft';
  static const known = [messageDraft, proposalDraft];
}

/// Identity of one approval item; kinds share the id space per endpoint.
final class ApprovalRef {
  const ApprovalRef(this.kind, this.id);
  final String kind;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is ApprovalRef && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => '$kind/$id';
}

/// One row of `GET /api/v1/approval-queue` (ApprovalQueueItemResponse).
final class ApprovalItem {
  const ApprovalItem(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get kind => fields.str('kind') ?? '';
  ApprovalRef get ref => ApprovalRef(kind, id);
  String get businessName => fields.str('business_name') ?? 'Lead';
  String? get title => fields.str('title');
  String? get excerpt => fields.str('excerpt');
  String? get leadId => fields.str('lead_id');
  String? get status => fields.str('status');
  String? get origin => fields.str('origin');
  String? get generationSource => fields.str('generation_source');
  int? get version => fields.integer('version');
  DateTime? get createdAt => record.createdAt;

  /// True while a human decision is still possible. Message drafts use
  /// `awaiting_approval`, proposal drafts use `draft`; anything else has
  /// already been decided server-side.
  bool get isDecidable =>
      status == 'awaiting_approval' || status == 'draft' || status == null;
}

/// Field-level change inside an approval history event (DiffFieldDto).
/// `before`/`after` are untyped JSON values from the server.
final class ApprovalDiffField {
  const ApprovalDiffField(this.fields);
  final JsonMap fields;
  String get field => fields.str('field') ?? '';
  Object? get before => fields['before'];
  Object? get after => fields['after'];
}

/// One append-only audit event (ApprovalEventResponse): edited, approved
/// or rejected, with the actor and field-level diffs.
final class ApprovalEvent {
  const ApprovalEvent(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get action => fields.str('action') ?? '';
  String? get note => fields.str('note');
  String? get actorUserId => fields.str('actor_user_id');
  DateTime? get createdAt => record.createdAt;
  List<ApprovalDiffField> get diff => fields
      .nestedList('diff')
      .map(ApprovalDiffField.new)
      .toList(growable: false);
}

/// Structured proposal body (ProposalContentDto), present on proposal
/// drafts inside the review payload's `content` object.
final class ProposalContent {
  const ProposalContent(this.fields);
  final JsonMap fields;

  bool get isEmpty => fields.isEmpty;
  String? get executiveSummary => fields.str('executive_summary');
  List<String> get observedNeeds => fields.stringList('observed_needs');
  List<String> get approach => fields.stringList('approach');
  List<String> get nextSteps => fields.stringList('next_steps');
  List<String> get unknowns => fields.stringList('unknowns');

  /// Service lines: slug/title/rationale/evidence/pricing_text plus the
  /// approved USD range when the server provides one.
  List<JsonMap> get services => fields.nestedList('services');

  /// Evidence citations: field/source/detail triples.
  List<JsonMap> get evidenceCitations =>
      fields.nestedList('evidence_citations');
}

/// Full review payload (ApprovalReviewResponse) from
/// `GET /api/v1/approval-center/{kind}/{id}`.
final class ApprovalReview {
  const ApprovalReview(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get kind => fields.str('kind') ?? '';
  ApprovalRef get ref => ApprovalRef(kind, id);
  String? get leadId => fields.str('lead_id');
  String get businessName => fields.str('business_name') ?? 'Lead';
  String? get status => fields.str('status');
  int? get version => fields.integer('version');
  String? get title => fields.str('title');
  String get body => fields.str('body') ?? '';
  String? get channel => fields.str('channel');
  String? get origin => fields.str('origin');
  String? get generationSource => fields.str('generation_source');
  String? get pricingNote => fields.str('pricing_note');

  /// Always false from the server: approval never sends anything.
  bool get sent => fields.boolean('sent') ?? false;
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => record.updatedAt;
  ProposalContent get content => ProposalContent(fields.nested('content'));
  List<ApprovalEvent> get history => fields
      .nestedList('history')
      .map((item) => ApprovalEvent(JsonRecord(item)))
      .toList(growable: false);

  bool get isProposal => kind == ApprovalKind.proposalDraft;
  bool get isDecidable =>
      status == 'awaiting_approval' || status == 'draft' || status == null;
}

/// Per-item outcome of a bulk decision (BulkApprovalResultDto). Failures
/// do not roll back successes server-side.
final class BulkApprovalItemResult {
  const BulkApprovalItemResult(this.fields);
  final JsonMap fields;
  String get kind => fields.str('kind') ?? '';
  String get id => fields.str('id') ?? '';
  ApprovalRef get ref => ApprovalRef(kind, id);
  bool get ok => fields.boolean('ok') ?? false;
  String? get status => fields.str('status');
  String? get error => fields.str('error');
}

/// Bulk approve/reject response (BulkApprovalResponse).
final class BulkApprovalResult {
  const BulkApprovalResult(this.fields);
  final JsonMap fields;
  List<BulkApprovalItemResult> get results => fields
      .nestedList('results')
      .map(BulkApprovalItemResult.new)
      .toList(growable: false);
  int get succeeded => fields.integer('succeeded') ?? 0;
  int get failed => fields.integer('failed') ?? 0;

  /// Always false from the server: approval never sends anything.
  bool get sent => fields.boolean('sent') ?? false;
}

/// Result of editing a proposal draft: the server creates a NEW version
/// (201 ProposalDraftResponse) awaiting approval, possibly with a new id.
final class ProposalEditResult {
  const ProposalEditResult(this.record);
  final JsonRecord record;
  String get id => record.id;
  int? get version => record.fields.integer('version');
  String? get status => record.fields.str('status');
}

/// Queue aging summary (ApprovalAgingResponse) from
/// `GET /api/v1/analytics/approval-aging`.
final class ApprovalAging {
  const ApprovalAging(this.fields);
  final JsonMap fields;
  int get awaitingMessageDrafts =>
      fields.integer('awaiting_message_drafts') ?? 0;
  int get awaitingProposalDrafts =>
      fields.integer('awaiting_proposal_drafts') ?? 0;
  int get underOneDay => fields.integer('under_1_day') ?? 0;
  int get days1To3 => fields.integer('days_1_to_3') ?? 0;
  int get days3To7 => fields.integer('days_3_to_7') ?? 0;
  int get over7Days => fields.integer('over_7_days') ?? 0;
  double? get medianWaitingHours => fields.decimal('median_waiting_hours');
  double? get oldestWaitingHours => fields.decimal('oldest_waiting_hours');
  int get awaitingTotal => awaitingMessageDrafts + awaitingProposalDrafts;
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
