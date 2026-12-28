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

/// One workspace member (`GET /api/v1/team` items, TeamMemberDto).
/// `role_id`/`role_key`/`role_name` are the authoritative RBAC
/// assignment; legacy `role` is the synced system value.
final class TeamMember {
  const TeamMember(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get userId => fields.str('user_id') ?? '';
  String get displayName =>
      fields.str('display_name') ?? fields.str('email') ?? 'Member';
  String? get email => fields.str('email');
  String? get roleId => fields.str('role_id');
  String? get roleKey => fields.str('role_key') ?? fields.str('role');
  String? get roleName => fields.str('role_name');
  DateTime? get createdAt => record.createdAt;
}

/// One workspace invitation (InvitationDto). The token is mailed by the
/// server and never returned; `emailDelivery` is present only on create
/// (`sent` / `not_configured` / `failed`).
final class TeamInvitation {
  const TeamInvitation(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get email => fields.str('email') ?? '';
  String? get roleName => fields.str('role_name');
  String? get roleKey => fields.str('role_key');
  String? get status => record.status;
  String? get emailDelivery => fields.str('email_delivery');
  DateTime? get expiresAt => fields.date('expires_at');
  bool get isPending => status == 'pending';
}

/// One granted permission inside a role (GrantedPermissionDto).
final class RoleGrant {
  const RoleGrant(this.fields);
  final JsonMap fields;
  String get key => fields.str('key') ?? '';
  String get scope => fields.str('scope') ?? 'all';
}

/// One workspace role (WorkspaceRoleDto). System roles are immutable
/// server-side; only custom roles can be edited or deleted.
final class WorkspaceRole {
  const WorkspaceRole(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get roleKey => fields.str('role_key') ?? '';
  String get displayName => fields.str('display_name') ?? roleKey;
  String? get description => fields.str('description');
  bool get isSystem => fields.boolean('is_system') ?? true;
  int get memberCount => fields.integer('member_count') ?? 0;
  List<RoleGrant> get permissions => fields
      .nestedList('permissions')
      .map(RoleGrant.new)
      .toList(growable: false);
}

/// One entry of `GET /api/v1/permissions/catalog`
/// (PermissionCatalogItemDto), as rendered by the role editor.
final class PermissionCatalogItem {
  const PermissionCatalogItem(this.fields);
  final JsonMap fields;
  String get key => fields.str('key') ?? '';
  String get label => fields.str('label') ?? key;
  String? get description => fields.str('description');
  String get category => fields.str('category') ?? 'Other';
  bool get sensitive => fields.boolean('sensitive') ?? false;
  List<String> get supportedScopes => fields.stringList('supported_scopes');
}

/// One approved pricing range (PricingRangeResponse). Generation may
/// only quote figures inside an active range; deactivating a range
/// makes the service unquotable server-side.
final class PricingRange {
  const PricingRange(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get serviceCode => fields.str('service_code') ?? '';
  int? get minUsd => fields.integer('min_usd');
  int? get maxUsd => fields.integer('max_usd');
  bool get isActive => fields.boolean('is_active') ?? false;
  String? get notes => fields.str('notes');
}

/// One `GET /api/v1/pricing-config` entry: every marketed service with
/// its quotable state. Used as the real service picker for creating
/// prices/ranges (no invented service list).
final class PricingConfigEntry {
  const PricingConfigEntry(this.fields);
  final JsonMap fields;
  String get serviceCode => fields.str('service_code') ?? '';
  String get serviceTitle => fields.str('service_title') ?? serviceCode;
  bool get quotable => fields.boolean('quotable') ?? false;
}

/// Write payload for a service price (PriceInput). Provider ids are
/// carried verbatim from the existing record on edit so a price change
/// never wipes Paddle/MoonPay linkage; null means not configured
/// (payments stay disabled until the owner configures them).
final class ServicePriceInput {
  const ServicePriceInput({
    this.serviceCode,
    required this.basePriceUsd,
    required this.discountPercent,
    required this.billingPeriod,
    required this.priceType,
    required this.isActive,
    required this.sortOrder,
    this.paddlePriceId,
    this.moonpayPaylinkId,
    this.moonpayPaylinkUrl,
    this.notes,
  });
  final String? serviceCode;
  final int basePriceUsd;
  final int discountPercent;

  /// `one_time` / `monthly` / `yearly` / `hourly` (server-validated).
  final String billingPeriod;

  /// `starting` / `fixed` (server-validated).
  final String priceType;
  final bool isActive;
  final int sortOrder;
  final String? paddlePriceId;
  final String? moonpayPaylinkId;
  final String? moonpayPaylinkUrl;
  final String? notes;
}

/// Admin booking availability settings (`BookingSettingsDto`,
/// `GET/PUT /api/v1/bookings/settings`). `configured=false` clears the
/// admin settings back to env/unconfigured on the server. Saving also
/// requires platform-admin server-side; the error surfaces verbatim.
final class BookingSettings {
  const BookingSettings({
    required this.configured,
    required this.enabled,
    required this.slotMinutes,
    required this.bufferMinutes,
    required this.leadTimeHours,
    required this.horizonDays,
    required this.holdMinutes,
    this.timezone,
    this.workingHours,
    this.effectiveSource,
  });

  final bool configured;
  final bool enabled;
  final String? timezone;

  /// e.g. `mon-fri:09:00-17:00;sat:10:00-14:00` (server-parsed).
  final String? workingHours;
  final int slotMinutes;
  final int bufferMinutes;
  final int leadTimeHours;
  final int horizonDays;
  final int holdMinutes;

  /// `admin` | `env` | null — where the live config comes from.
  final String? effectiveSource;

  /// Exact PUT body keys (BookingSettingsDto). `effective_source` is
  /// read-only output and is never sent back.
  JsonMap toPayload() => {
    'configured': configured,
    'enabled': enabled,
    'timezone': configured ? timezone : null,
    'working_hours': configured ? workingHours : null,
    'slot_minutes': slotMinutes,
    'buffer_minutes': bufferMinutes,
    'lead_time_hours': leadTimeHours,
    'horizon_days': horizonDays,
    'hold_minutes': holdMinutes,
  };

  /// Client mirror of the server `validate_config` ranges, checked
  /// only when configured (the server skips validation otherwise).
  /// Returns the first problem, or null. Timezone/working-hours syntax
  /// is validated by the server; its message surfaces verbatim.
  String? validate() {
    if (!configured) return null;
    if (timezone == null || timezone!.trim().isEmpty) {
      return 'Timezone is required (IANA name, e.g. Europe/Berlin).';
    }
    if (workingHours == null || workingHours!.trim().isEmpty) {
      return 'Working hours are required (e.g. mon-fri:09:00-17:00).';
    }
    if (slotMinutes < 15 || slotMinutes > 240) {
      return 'slot_minutes must be between 15 and 240';
    }
    if (bufferMinutes < 0 || bufferMinutes > 240) {
      return 'buffer_minutes must be between 0 and 240';
    }
    if (leadTimeHours < 0 || leadTimeHours > 720) {
      return 'lead_time_hours must be between 0 and 720';
    }
    if (horizonDays < 1 || horizonDays > 180) {
      return 'horizon_days must be between 1 and 180';
    }
    if (holdMinutes < 5 || holdMinutes > 120) {
      return 'hold_minutes must be between 5 and 120';
    }
    return null;
  }
}
