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

/// One follow-up task (`TaskResponse`). `version` is the server's
/// optimistic-concurrency counter; the app does not send it back
/// (ApiClient has no per-request header support yet), so PATCH
/// relies on the server treating `If-Match` as optional.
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
  String? get assigneeUserId => fields.str('assignee_user_id');
  int? get version => fields.integer('version');
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => fields.date('updated_at');
  DateTime? get deletedAt => fields.date('deleted_at');
  bool get isOpen => completedAt == null;
  bool get isOverdue =>
      isOpen && dueAt != null && dueAt!.isBefore(DateTime.now());
}

/// Wire keys for `TrashItemResponse.entity_type` (ADR 0045).
abstract final class TrashEntityType {
  static const lead = 'lead';
  static const account = 'account';
  static const contact = 'contact';
  static const task = 'task';
  static const known = [lead, account, contact, task];

  static String label(String entityType) => switch (entityType) {
    lead => 'Lead',
    account => 'Account',
    contact => 'Contact',
    task => 'Task',
    _ => entityType,
  };
}

/// One soft-deleted record (`TrashItemResponse`): returned by
/// DELETE task and listed by `GET /api/v1/trash`. `restoreUntil`
/// is the server's undo deadline; after it restore answers 409.
final class TrashItem {
  const TrashItem(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String get entityType => fields.str('entity_type') ?? '';
  String get label => fields.str('label') ?? TrashEntityType.label(entityType);
  DateTime? get deletedAt => fields.date('deleted_at');
  String? get deletedBy => fields.str('deleted_by');
  DateTime? get restoreUntil => fields.date('restore_until');
  int? get version => fields.integer('version');

  /// True once the server-reported restore deadline has passed.
  /// Unknown deadline stays restorable here; the server decides.
  bool get restoreExpired {
    final until = restoreUntil;
    return until != null && until.isBefore(DateTime.now());
  }
}

/// One `GET /api/v1/trash` page (newest deletion first) with the
/// server-configured restore window echoed back, never hardcoded.
final class TrashPage {
  const TrashPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
    this.restoreWindowDays,
  });
  final List<TrashItem> items;
  final int total;
  final int limit;
  final int offset;
  final int? restoreWindowDays;
  bool get hasMore => offset + items.length < total;
}

/// Legal acceptance evidence for one user
/// (`GET /api/v1/admin/users/{id}/evidence`). Platform-admin only
/// server-side; every read is audited. Rows are verbatim server
/// records (acceptances / account events / marketing events).
final class LegalEvidence {
  const LegalEvidence({
    required this.userId,
    this.acceptances = const [],
    this.events = const [],
    this.marketingEvents = const [],
  });
  final String userId;
  final List<JsonRecord> acceptances;
  final List<JsonRecord> events;
  final List<JsonRecord> marketingEvents;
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

// --- Booking catalog depth (wave 56) --------------------------------
// Backend contract (booking_catalog.rs + booking_waitlist.rs +
// booking_admin.rs, rbac_guard.rs): reads need bookings.view plus the
// platform workspace server-side; catalog writes need bookings.manage
// plus platform-admin; complete/no-show need bookings.manage plus the
// platform workspace. Responses are flat (no data envelope): hosts,
// event types and busy blocks are bare JSON arrays, waitlist is
// {items,total,limit,offset}, stats is one flat object. Host sync
// credentials are write-only server-side and are never sent by this
// app: an edit omits sync_url/caldav_password (absent = keep) and
// round-trips sync_provider/caldav_username verbatim so saving an
// unrelated field can never unlink calendar sync. Waitlist names and
// emails are visitor PII: live-only, never cached.

/// Slug rule mirrored from the server `validate_booking_slug`.
bool isValidBookingSlug(String raw) {
  final slug = raw.trim();
  if (slug.length < 2 || slug.length > 64) return false;
  if (slug.endsWith('-') || slug.contains('--')) return false;
  final first = slug.codeUnitAt(0);
  final firstOk =
      (first >= 0x61 && first <= 0x7a) || (first >= 0x30 && first <= 0x39);
  if (!firstOk) return false;
  for (final unit in slug.codeUnits) {
    final ok =
        (unit >= 0x61 && unit <= 0x7a) ||
        (unit >= 0x30 && unit <= 0x39) ||
        unit == 0x2d;
    if (!ok) return false;
  }
  return true;
}

/// Queue quick-decision result (`ApprovalDecisionResponse`,
/// wave 82): kind/id/status echoed by the server and `sent`
/// always false — approving from the queue never sends.
final class ApprovalQueueDecision {
  const ApprovalQueueDecision({
    required this.kind,
    required this.id,
    required this.status,
    required this.sent,
  });
  final String kind;
  final String id;
  final String status;
  final bool sent;
}

/// Host calendar-sync outcome (`BookingSyncResultDto`, wave 82).
/// `syncStatus` is `ok`, `failed` or `not_configured`; the last
/// two still arrive as HTTP 200 — honest outcomes, not errors —
/// and `lastSyncedAt` only advances on `ok`.
final class BookingHostSyncResult {
  const BookingHostSyncResult({
    required this.hostId,
    required this.syncProvider,
    required this.syncStatus,
    required this.busyBlocks,
    this.syncDetail,
    this.lastSyncedAt,
  });
  final String hostId;
  final String syncProvider;
  final String syncStatus;
  final String? syncDetail;
  final int busyBlocks;
  final DateTime? lastSyncedAt;
}

/// Rotated host ICS feed credential (`BookingFeedTokenDto`,
/// wave 80). The feed URL embeds the plaintext token and is
/// returned exactly once by the server (only its hash is
/// stored); it must never be cached, logged or persisted —
/// show it once, then drop it.
final class BookingFeedToken {
  const BookingFeedToken({required this.hostId, required this.feedUrl});
  final String hostId;
  final String feedUrl;
}

/// One booking host (`BookingHostDto`).
final class BookingHost {
  const BookingHost({
    required this.id,
    required this.slug,
    required this.displayName,
    required this.timezone,
    required this.workingHours,
    required this.enabled,
    required this.sortOrder,
    required this.syncProvider,
    required this.syncStatus,
    required this.busyBlockCount,
    this.email,
    this.syncDetail,
    this.syncUrlConfigured = false,
    this.caldavUsername,
    this.caldavPasswordConfigured = false,
    this.lastSyncedAt,
    this.feedConfigured = false,
  });

  final String id;
  final String slug;
  final String displayName;
  final String? email;
  final String timezone;
  final String workingHours;
  final bool enabled;
  final int sortOrder;

  /// `none` | `ics_feed` | `google_ics` | `caldav` (read-only here).
  final String syncProvider;

  /// `not_configured` | `ok` | `failed`.
  final String syncStatus;
  final String? syncDetail;
  final bool syncUrlConfigured;
  final String? caldavUsername;
  final bool caldavPasswordConfigured;
  final DateTime? lastSyncedAt;
  final bool feedConfigured;
  final int busyBlockCount;

  /// Exact create/update body keys (`BookingHostRequest`).
  /// `sync_url`/`caldav_password` are deliberately absent: absent
  /// keeps the stored credential server-side, so this app never
  /// holds or clears a calendar secret. `caldav_username` is sent
  /// verbatim because the server overwrites it with the body value.
  JsonMap toPayload() => {
    'slug': slug.trim(),
    'display_name': displayName.trim(),
    'email': (email == null || email!.trim().isEmpty) ? null : email!.trim(),
    'timezone': timezone.trim(),
    'working_hours': workingHours.trim(),
    'enabled': enabled,
    'sort_order': sortOrder,
    'sync_provider': syncProvider,
    'caldav_username': caldavUsername,
  };

  String? validate() {
    if (!isValidBookingSlug(slug)) {
      return 'slug must be 2-64 lowercase letters, digits and single hyphens';
    }
    if (displayName.trim().isEmpty || displayName.trim().length > 120) {
      return 'display_name must be 1-120 characters';
    }
    if (timezone.trim().isEmpty) return 'Timezone is required (IANA name).';
    if (workingHours.trim().isEmpty) {
      return 'Working hours are required (e.g. mon-fri:09:00-17:00).';
    }
    return null;
  }
}

/// One bookable event type of a host (`BookingEventTypeDto`). Null
/// numeric fields inherit the singleton booking settings server-side.
final class BookingEventType {
  const BookingEventType({
    required this.id,
    required this.hostId,
    required this.slug,
    required this.name,
    required this.durationMinutes,
    required this.enabled,
    required this.sortOrder,
    this.description,
    this.location,
    this.bufferMinutes,
    this.leadTimeHours,
    this.horizonDays,
    this.holdMinutes,
    this.reminderOffsetsMinutes,
  });

  final String id;
  final String hostId;
  final String slug;
  final String name;
  final String? description;
  final String? location;
  final int durationMinutes;
  final int? bufferMinutes;
  final int? leadTimeHours;
  final int? horizonDays;
  final int? holdMinutes;
  final List<int>? reminderOffsetsMinutes;
  final bool enabled;
  final int sortOrder;

  JsonMap toPayload() => {
    'host_id': hostId,
    'slug': slug.trim(),
    'name': name.trim(),
    'description': _blankToNull(description),
    'location': _blankToNull(location),
    'duration_minutes': durationMinutes,
    'buffer_minutes': bufferMinutes,
    'lead_time_hours': leadTimeHours,
    'horizon_days': horizonDays,
    'hold_minutes': holdMinutes,
    'reminder_offsets_minutes': reminderOffsetsMinutes,
    'enabled': enabled,
    'sort_order': sortOrder,
  };

  /// Client mirror of the server ranges (validate_config via
  /// duration/buffer/lead/horizon/hold, reminder offsets 5..43200,
  /// at most 5). The server re-validates; its message wins.
  String? validate() {
    if (hostId.isEmpty) return 'Choose a host first.';
    if (!isValidBookingSlug(slug)) {
      return 'slug must be 2-64 lowercase letters, digits and single hyphens';
    }
    if (name.trim().isEmpty || name.trim().length > 120) {
      return 'name must be 1-120 characters';
    }
    if (durationMinutes < 15 || durationMinutes > 240) {
      return 'duration_minutes must be between 15 and 240';
    }
    if (bufferMinutes != null && (bufferMinutes! < 0 || bufferMinutes! > 240)) {
      return 'buffer_minutes must be between 0 and 240';
    }
    if (leadTimeHours != null && (leadTimeHours! < 0 || leadTimeHours! > 720)) {
      return 'lead_time_hours must be between 0 and 720';
    }
    if (horizonDays != null && (horizonDays! < 1 || horizonDays! > 180)) {
      return 'horizon_days must be between 1 and 180';
    }
    if (holdMinutes != null && (holdMinutes! < 5 || holdMinutes! > 120)) {
      return 'hold_minutes must be between 5 and 120';
    }
    final offsets = reminderOffsetsMinutes;
    if (offsets != null) {
      if (offsets.length > 5) {
        return 'at most 5 reminder offsets are allowed';
      }
      for (final offset in offsets) {
        if (offset < 5 || offset > 43200) {
          return 'reminder offset $offset must be between 5 and 43200 minutes';
        }
      }
    }
    return null;
  }
}

String? _blankToNull(String? value) =>
    (value == null || value.trim().isEmpty) ? null : value.trim();

/// One busy block on a host calendar (`BookingBusyBlockDto`).
/// Only `manual` blocks can be deleted; synced blocks are managed
/// by calendar sync (server refuses with that message verbatim).
final class BookingBusyBlock {
  const BookingBusyBlock({
    required this.id,
    required this.hostId,
    required this.startsAt,
    required this.endsAt,
    required this.source,
    this.summary,
  });

  final String id;
  final String hostId;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String source;
  final String? summary;

  bool get isManual => source == 'manual';
}

/// One staff waitlist row (`BookingWaitlistDto`, token fields are
/// never present in the staff list). Name/email are visitor PII.
final class BookingWaitlistEntry {
  const BookingWaitlistEntry({
    required this.id,
    required this.status,
    required this.name,
    required this.email,
    this.hostSlug,
    this.hostName,
    this.eventTypeSlug,
    this.eventTypeName,
    this.desiredStart,
    this.position,
    this.offeredSlotStart,
    this.offeredSlotEnd,
    this.offerExpiresAt,
    this.createdAt,
  });

  final String id;

  /// waiting | offered | converted | declined | expired | cancelled.
  final String status;
  final String? hostSlug;
  final String? hostName;
  final String? eventTypeSlug;
  final String? eventTypeName;
  final DateTime? desiredStart;
  final String name;
  final String email;
  final int? position;
  final DateTime? offeredSlotStart;
  final DateTime? offeredSlotEnd;
  final DateTime? offerExpiresAt;
  final DateTime? createdAt;
}

/// Staff booking statistics (`BookingStatsDto`). `noShowRate` is
/// null until at least one booking is attendance-marked — the UI
/// shows that honestly instead of an invented 0%.
final class BookingStats {
  const BookingStats({
    required this.byStatus,
    required this.completed,
    required this.noShow,
    required this.waitlistWaiting,
    required this.waitlistOffered,
    required this.waitlistConverted,
    required this.remindersScheduled,
    required this.remindersSent,
    required this.remindersFailed,
    required this.hosts,
    required this.eventTypes,
    this.noShowRate,
  });

  final List<({String status, int count})> byStatus;
  final int completed;
  final int noShow;
  final double? noShowRate;
  final int waitlistWaiting;
  final int waitlistOffered;
  final int waitlistConverted;
  final int remindersScheduled;
  final int remindersSent;
  final int remindersFailed;
  final int hosts;
  final int eventTypes;
}

// --- Staff invoices (wave 39) ---------------------------------------
// Backend contract (pricing_invoices.rs + rbac_guard.rs): reads need
// payments.view, writes payments.manage. PUT and PATCH both take the
// full InvoiceInput and both only edit drafts (order-linked invoices
// are refused server-side); DELETE is draft-only too. Status moves
// follow invoice_transition_allowed; paid/void are terminal through
// the generic endpoint. Send rotates the share token, moves draft ->
// sent and reports {invoice, shareable_url, email_status}; print
// returns a text/html document, never a PDF.

/// One staff invoice row/detail (`sales.invoices` + line items).
final class AdminInvoice {
  const AdminInvoice(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String? get number => fields.str('number');
  String? get customerName => fields.str('customer_name');
  String? get customerEmail => fields.str('customer_email');
  String? get customerCompany => fields.str('customer_company');
  String? get customerAddress => fields.str('customer_address');
  String? get currency => fields.str('currency');
  String? get status => fields.str('status');
  int? get subtotalMinor => fields.integer('subtotal_minor');
  int get discountPercent => fields.integer('discount_percent') ?? 0;
  int get taxPercent => fields.integer('tax_percent') ?? 0;
  int? get totalMinor => fields.integer('total_minor');
  String? get issueDate => fields.str('issue_date');
  String? get dueDate => fields.str('due_date');
  DateTime? get paidAt => fields.date('paid_at');
  DateTime? get sentAt => fields.date('sent_at');
  String? get notes => fields.str('notes');
  String? get paddlePriceId => fields.str('paddle_price_id');
  String? get moonpayPaylinkId => fields.str('moonpay_paylink_id');
  String? get moonpayPaylinkUrl => fields.str('moonpay_paylink_url');
  DateTime? get createdAt => record.createdAt;
  List<JsonMap> get items => fields.nestedList('items');

  bool get isDraft => status == 'draft';
  bool get isVoid => status == 'void';

  /// Full-input snapshot of this invoice, used to resend the exact
  /// record on PATCH (the server accepts no partial body) and to
  /// prefill the edit form. Provider ids round-trip verbatim so an
  /// edit never silently unlinks checkout.
  InvoiceInput toInput({String? notes}) => InvoiceInput(
    number: number,
    customerName: customerName ?? '',
    customerEmail: customerEmail,
    customerCompany: customerCompany,
    customerAddress: customerAddress,
    discountPercent: discountPercent,
    taxPercent: taxPercent,
    dueDate: dueDate,
    notes: notes ?? this.notes,
    paddlePriceId: paddlePriceId,
    moonpayPaylinkId: moonpayPaylinkId,
    moonpayPaylinkUrl: moonpayPaylinkUrl,
    items: [
      for (final item in items)
        InvoiceLineInput(
          description: item.str('description') ?? '',
          quantity: item.decimal('quantity') ?? 1,
          unitAmountMinor: item.integer('unit_amount_minor') ?? 0,
          serviceCode: item.str('service_code'),
        ),
    ],
  );
}

/// One line of InvoiceInput.items (1-100 server-side).
final class InvoiceLineInput {
  const InvoiceLineInput({
    required this.description,
    this.quantity = 1,
    required this.unitAmountMinor,
    this.serviceCode,
  });
  final String description;

  /// At most 2 decimals (stored numeric(12,2) server-side).
  final double quantity;
  final int unitAmountMinor;
  final String? serviceCode;
}

/// Full InvoiceInput body shared by create/PUT/PATCH. The invoice
/// number is honored on create only; updates ignore it server-side.
final class InvoiceInput {
  const InvoiceInput({
    this.number,
    required this.customerName,
    this.customerEmail,
    this.customerCompany,
    this.customerAddress,
    this.discountPercent = 0,
    this.taxPercent = 0,
    this.dueDate,
    this.notes,
    this.paddlePriceId,
    this.moonpayPaylinkId,
    this.moonpayPaylinkUrl,
    required this.items,
  });
  final String? number;
  final String customerName;
  final String? customerEmail;
  final String? customerCompany;
  final String? customerAddress;
  final int discountPercent;
  final int taxPercent;

  /// `YYYY-MM-DD` or null.
  final String? dueDate;
  final String? notes;
  final String? paddlePriceId;
  final String? moonpayPaylinkId;
  final String? moonpayPaylinkUrl;
  final List<InvoiceLineInput> items;

  /// Client mirror of the server validation, only to avoid obviously
  /// invalid submissions; the server message still surfaces verbatim.
  String? validate() {
    if (customerName.trim().isEmpty) return 'Customer name is required.';
    if (items.isEmpty || items.length > 100) {
      return 'Add between 1 and 100 line items.';
    }
    if (discountPercent < 0 ||
        discountPercent > 100 ||
        taxPercent < 0 ||
        taxPercent > 100) {
      return 'Discount and tax percent must be 0-100.';
    }
    for (final item in items) {
      if (item.description.trim().isEmpty) {
        return 'Every line item needs a description.';
      }
      if (item.quantity <= 0 || item.unitAmountMinor < 0) {
        return 'Line quantity must be positive and amount non-negative.';
      }
    }
    final due = dueDate?.trim();
    if (due != null &&
        due.isNotEmpty &&
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(due)) {
      return 'Due date must be YYYY-MM-DD.';
    }
    return null;
  }
}

/// Result of `POST /invoices/{id}/send`: the updated invoice, the
/// freshly rotated share link (shown once, never cached) and the
/// server-reported email outcome (`sent`, `not_configured`,
/// `no_customer_email`, `failed`, ...).
final class InvoiceSendResult {
  const InvoiceSendResult(this.fields);
  final JsonMap fields;
  AdminInvoice get invoice =>
      AdminInvoice(JsonRecord(fields.nested('invoice')));
  String? get shareableUrl => fields.str('shareable_url');
  String? get emailStatus => fields.str('email_status');
}

/// Legal next statuses, mirroring `invoice_transition_allowed`
/// exactly (same-status is a server no-op and is not offered).
List<String> allowedInvoiceStatuses(String? from) => switch (from) {
  'draft' => const ['sent', 'unpaid', 'paid', 'void'],
  'sent' => const ['unpaid', 'overdue', 'paid', 'void'],
  'unpaid' => const ['sent', 'overdue', 'paid', 'void'],
  'overdue' => const ['sent', 'unpaid', 'paid', 'void'],
  _ => const [],
};

// --- Staff payments + contracts picker (wave 40) ---------------------
// Backend contract (wave6.rs + payments.rs + rbac_guard.rs):
// recorded payments read payments.view / write payments.manage;
// the checkout ledger + unreconciled events additionally require
// platform-admin server-side, so non-platform staff honestly get
// 403 there. Contracts list (contracts.view) is only the picker
// for recording a payment this wave; create/patch is next wave.

abstract final class PaymentStatus {
  static const recorded = 'recorded';
  static const pending = 'pending';
  static const failed = 'failed';
  static const refunded = 'refunded';
  static const known = [recorded, pending, failed, refunded];
}

/// One `sales.payments` row. `amount_usd` is whole USD.
final class AdminPayment {
  const AdminPayment(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String? get contractId => fields.str('contract_id');
  String? get opportunityId => fields.str('opportunity_id');
  int? get amountUsd => fields.integer('amount_usd');
  String? get status => fields.str('status');
  DateTime? get paidAt => fields.date('paid_at');
  String? get method => fields.str('method');
  String? get reference => fields.str('reference');
  String? get notes => fields.str('notes');
  DateTime? get createdAt => record.createdAt;
}

/// CreatePaymentRequest body. Null optionals are omitted on the
/// wire so server defaults apply (status recorded, paid_at now).
final class PaymentInput {
  const PaymentInput({
    required this.contractId,
    required this.amountUsd,
    this.opportunityId,
    this.status,
    this.paidAt,
    this.method,
    this.reference,
    this.notes,
  });
  final String contractId;

  /// Whole USD, must be > 0 (server-validated).
  final int amountUsd;
  final String? opportunityId;

  /// recorded|pending|failed|refunded; null = server default.
  final String? status;
  final DateTime? paidAt;
  final String? method;
  final String? reference;
  final String? notes;

  String? validate() {
    if (contractId.trim().isEmpty) return 'Pick a contract.';
    if (amountUsd <= 0) return 'Amount must be greater than 0 USD.';
    if (status != null && !PaymentStatus.known.contains(status)) {
      return 'Status must be recorded, pending, failed or refunded.';
    }
    return null;
  }
}

abstract final class ContractStatus {
  static const draft = 'draft';
  static const active = 'active';
  static const completed = 'completed';
  static const cancelled = 'cancelled';
  static const expired = 'expired';
  static const known = [draft, active, completed, cancelled, expired];
}

abstract final class ContractPricingModel {
  static const known = [
    'fixed',
    'subscription',
    'retainer',
    'performance',
    'revenue_share',
    'custom',
  ];
}

/// CreateContractRequest / PatchContractRequest body (wave 41).
/// Null optionals are omitted on the wire. Create requires title,
/// whole-USD value and at least one of opportunity/lead/account
/// (schema description); patch sends only provided fields, so
/// clearing a field back to null is not offered.
final class ContractInput {
  const ContractInput({
    this.title,
    this.contractValueUsd,
    this.status,
    this.pricingModel,
    this.serviceCode,
    this.startsOn,
    this.endsOn,
    this.notes,
    this.opportunityId,
    this.proposalId,
    this.leadId,
    this.accountId,
  });
  final String? title;

  /// Whole USD (server-validated).
  final int? contractValueUsd;
  final String? status;
  final String? pricingModel;
  final String? serviceCode;

  /// `YYYY-MM-DD` dates, sent verbatim.
  final String? startsOn;
  final String? endsOn;
  final String? notes;
  final String? opportunityId;
  final String? proposalId;
  final String? leadId;
  final String? accountId;

  static bool _isDate(String? v) =>
      v == null ||
      v.trim().isEmpty ||
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v.trim());

  String? validate({required bool create}) {
    if (create && (title == null || title!.trim().isEmpty)) {
      return 'Title is required.';
    }
    if (create && contractValueUsd == null) {
      return 'Contract value (whole USD) is required.';
    }
    if (contractValueUsd != null && contractValueUsd! < 0) {
      return 'Contract value cannot be negative.';
    }
    if (create &&
        [
          opportunityId,
          leadId,
          accountId,
        ].every((v) => v == null || v.trim().isEmpty)) {
      return 'Link the contract to an opportunity, lead or account ID.';
    }
    if (status != null && !ContractStatus.known.contains(status)) {
      return 'Status must be draft, active, completed, cancelled or expired.';
    }
    if (pricingModel != null &&
        !ContractPricingModel.known.contains(pricingModel)) {
      return 'Unknown pricing model.';
    }
    if (!_isDate(startsOn) || !_isDate(endsOn)) {
      return 'Dates must use YYYY-MM-DD.';
    }
    if (startsOn != null &&
        startsOn!.trim().isNotEmpty &&
        endsOn != null &&
        endsOn!.trim().isNotEmpty &&
        endsOn!.trim().compareTo(startsOn!.trim()) < 0) {
      return 'End date is before the start date.';
    }
    return null;
  }
}

/// One `sales.contracts` row (migration 0009 columns).
final class AdminContract {
  const AdminContract(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String? get title => fields.str('title');
  String? get status => fields.str('status');
  int? get contractValueUsd => fields.integer('contract_value_usd');
  String? get leadId => fields.str('lead_id');
  String? get accountId => fields.str('account_id');
  String? get opportunityId => fields.str('opportunity_id');
  String? get serviceCode => fields.str('service_code');
  String? get pricingModel => fields.str('pricing_model');
  String? get startsOn => fields.str('starts_on');
  String? get endsOn => fields.str('ends_on');
  String? get proposalId => fields.str('proposal_id');
  String? get signedAt => fields.str('signed_at');
  String? get notes => fields.str('notes');
  DateTime? get createdAt => record.createdAt;
}

abstract final class ConversationChannel {
  static const known = [
    'email',
    'whatsapp',
    'instagram',
    'telegram',
    'sms',
    'phone',
    'in_person',
    'other',
  ];
}

abstract final class ConversationStatus {
  static const known = ['open', 'closed', 'archived'];
}

abstract final class MessageDirection {
  static const known = ['inbound', 'outbound', 'internal_note'];
}

/// Recorded-message status. There is deliberately no `sent`:
/// the backend never sends anything (wave 42).
abstract final class MessageStatus {
  static const known = ['recorded', 'draft', 'approved', 'discarded'];
}

bool _isUuid(String value) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
).hasMatch(value.trim());

/// CreateConversationRequest body (wave 42). Channel is
/// required; at least one linked record (lead, account,
/// contact or opportunity UUID) is required server-side.
/// Null optionals are omitted on the wire.
final class ConversationInput {
  const ConversationInput({
    this.channel,
    this.subject,
    this.leadId,
    this.accountId,
    this.contactId,
    this.opportunityId,
  });
  final String? channel;
  final String? subject;
  final String? leadId;
  final String? accountId;
  final String? contactId;
  final String? opportunityId;

  String? validate() {
    if (channel == null || !ConversationChannel.known.contains(channel)) {
      return 'Choose a valid channel.';
    }
    final links = <String, String?>{
      'Lead': leadId,
      'Account': accountId,
      'Contact': contactId,
      'Opportunity': opportunityId,
    };
    if (links.values.every((v) => v == null || v.trim().isEmpty)) {
      return 'Link the conversation to a lead, account, '
          'contact or opportunity ID.';
    }
    for (final entry in links.entries) {
      final value = entry.value;
      if (value != null && value.trim().isNotEmpty && !_isUuid(value)) {
        return '${entry.key} ID must be a valid UUID.';
      }
    }
    return null;
  }
}

/// CreateMessageRequest body (wave 42). Record-only: the
/// backend stores the message and never sends it; approving
/// a message does not send it either. Direction and a
/// non-empty body are required; null optionals are omitted.
final class MessageInput {
  const MessageInput({
    this.direction,
    this.body,
    this.channel,
    this.subject,
    this.status,
  });
  final String? direction;
  final String? body;
  final String? channel;
  final String? subject;
  final String? status;

  String? validate() {
    if (direction == null || !MessageDirection.known.contains(direction)) {
      return 'Choose a valid direction.';
    }
    if (body == null || body!.trim().isEmpty) {
      return 'Message body is required.';
    }
    if (channel != null && !ConversationChannel.known.contains(channel)) {
      return 'Choose a valid channel.';
    }
    if (status != null && !MessageStatus.known.contains(status)) {
      return 'Status must be recorded, draft, approved or discarded.';
    }
    return null;
  }
}

/// One conversation row (list adds `message_count`).
final class AdminConversation {
  const AdminConversation(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String? get leadId => fields.str('lead_id');
  String? get accountId => fields.str('account_id');
  String? get contactId => fields.str('contact_id');
  String? get opportunityId => fields.str('opportunity_id');
  String? get channel => fields.str('channel');
  String? get subject => fields.str('subject');
  String? get status => fields.str('status');
  DateTime? get lastMessageAt => fields.date('last_message_at');
  int? get messageCount => fields.integer('message_count');
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => record.updatedAt;
}

/// One recorded message row. Record-only: never sent.
final class ConversationMessage {
  const ConversationMessage(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String? get conversationId => fields.str('conversation_id');
  String? get templateId => fields.str('template_id');
  String? get direction => fields.str('direction');
  String? get channel => fields.str('channel');
  String? get subject => fields.str('subject');
  String? get body => fields.str('body');
  String? get status => fields.str('status');
  DateTime? get occurredAt => fields.date('occurred_at');
  String? get authorUserId => fields.str('author_user_id');
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => record.updatedAt;
}

abstract final class MeetingStatus {
  static const known = ['scheduled', 'completed', 'cancelled', 'no_show'];
}

abstract final class ProposalStatus {
  // Backend enum verbatim. There is deliberately no `sent`:
  // proposals are records only and nothing is ever sent by
  // creating or patching one (wave 43); `issued` only records
  // what happened outside the app.
  static const known = [
    'draft',
    'issued',
    'accepted',
    'rejected',
    'expired',
    'withdrawn',
  ];
}

/// CreateMeetingRequest / PatchMeetingRequest body (wave 43).
/// Title and starts_at are required; create additionally
/// requires at least one linked record (lead, account, contact
/// or opportunity UUID). Link ids exist only on create, not
/// patch. Null optionals are omitted on the wire, so clearing
/// a field back to null is not offered. Record-only: creating
/// or patching a meeting sends no invitation to anyone.
final class MeetingInput {
  const MeetingInput({
    this.title,
    this.startsAt,
    this.endsAt,
    this.status,
    this.location,
    this.notes,
    this.leadId,
    this.accountId,
    this.contactId,
    this.opportunityId,
  });
  final String? title;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String? status;
  final String? location;
  final String? notes;
  final String? leadId;
  final String? accountId;
  final String? contactId;
  final String? opportunityId;

  String? validate({required bool create}) {
    if (title == null || title!.trim().isEmpty) {
      return 'Title is required.';
    }
    if (startsAt == null) return 'Start date and time are required.';
    if (endsAt != null && endsAt!.isBefore(startsAt!)) {
      return 'End time is before the start time.';
    }
    if (status != null && !MeetingStatus.known.contains(status)) {
      return 'Status must be scheduled, completed, cancelled or no_show.';
    }
    if (create) {
      final links = <String, String?>{
        'Lead': leadId,
        'Account': accountId,
        'Contact': contactId,
        'Opportunity': opportunityId,
      };
      if (links.values.every((v) => v == null || v.trim().isEmpty)) {
        return 'Link the meeting to a lead, account, '
            'contact or opportunity ID.';
      }
      for (final entry in links.entries) {
        final value = entry.value;
        if (value != null && value.trim().isNotEmpty && !_isUuid(value)) {
          return '${entry.key} ID must be a valid UUID.';
        }
      }
    }
    return null;
  }
}

/// One `engagement.meetings` row (to_jsonb columns).
final class AdminMeeting {
  const AdminMeeting(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String? get leadId => fields.str('lead_id');
  String? get accountId => fields.str('account_id');
  String? get contactId => fields.str('contact_id');
  String? get opportunityId => fields.str('opportunity_id');
  String? get title => fields.str('title');
  DateTime? get startsAt => fields.date('starts_at');
  DateTime? get endsAt => fields.date('ends_at');
  String? get status => fields.str('status');
  String? get location => fields.str('location');
  String? get notes => fields.str('notes');
  String? get organizerUserId => fields.str('organizer_user_id');
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => record.updatedAt;
}

/// CreateProposalRequest / PatchProposalRequest body
/// (wave 43). Title is required; create additionally requires
/// at least one of opportunity, lead or account. `amount_usd`
/// is whole USD and stays omitted when not yet agreed. Link
/// ids exist only on create, not patch. Null optionals are
/// omitted on the wire. Record-only: creating or patching a
/// proposal sends nothing to anyone.
final class ProposalInput {
  const ProposalInput({
    this.title,
    this.serviceCode,
    this.amountUsd,
    this.status,
    this.validUntil,
    this.notes,
    this.opportunityId,
    this.leadId,
    this.accountId,
  });
  final String? title;
  final String? serviceCode;

  /// Whole USD; null = not yet agreed (omitted on the wire).
  final int? amountUsd;
  final String? status;

  /// `YYYY-MM-DD` date, sent verbatim.
  final String? validUntil;
  final String? notes;
  final String? opportunityId;
  final String? leadId;
  final String? accountId;

  String? validate({required bool create}) {
    if (title == null || title!.trim().isEmpty) {
      return 'Title is required.';
    }
    if (amountUsd != null && amountUsd! < 0) {
      return 'Amount must be a whole USD value of 0 or more.';
    }
    if (status != null && !ProposalStatus.known.contains(status)) {
      return 'Status must be draft, issued, accepted, rejected, '
          'expired or withdrawn.';
    }
    if (validUntil != null &&
        validUntil!.trim().isNotEmpty &&
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(validUntil!.trim())) {
      return 'Valid-until date must use YYYY-MM-DD.';
    }
    if (create) {
      final links = <String, String?>{
        'Opportunity': opportunityId,
        'Lead': leadId,
        'Account': accountId,
      };
      if (links.values.every((v) => v == null || v.trim().isEmpty)) {
        return 'Link the proposal to an opportunity, lead or account ID.';
      }
      for (final entry in links.entries) {
        final value = entry.value;
        if (value != null && value.trim().isNotEmpty && !_isUuid(value)) {
          return '${entry.key} ID must be a valid UUID.';
        }
      }
    }
    return null;
  }
}

/// One `sales.proposals` row (to_jsonb columns).
final class AdminProposal {
  const AdminProposal(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  String get id => record.id;
  String? get opportunityId => fields.str('opportunity_id');
  String? get leadId => fields.str('lead_id');
  String? get accountId => fields.str('account_id');
  String? get serviceCode => fields.str('service_code');
  String? get title => fields.str('title');
  int? get amountUsd => fields.integer('amount_usd');
  String? get status => fields.str('status');
  String? get validUntil => fields.str('valid_until');
  String? get notes => fields.str('notes');
  String? get createdBy => fields.str('created_by');
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => record.updatedAt;
}

/// One platform checkout payment (Paddle/MoonPay ledger row).
/// Amounts are minor units in [currency].
final class CheckoutPayment {
  const CheckoutPayment(this.fields);
  final JsonMap fields;
  String? get provider => fields.str('provider');
  String? get providerPaymentId => fields.str('provider_payment_id');
  String? get planKey => fields.str('plan_key');
  String? get status => fields.str('status');
  int? get amountMinor => fields.integer('amount_minor');
  int? get refundedMinor => fields.integer('refunded_minor');
  String? get currency => fields.str('currency');
  String? get buyerEmail => fields.str('buyer_email');
  String? get orderId => fields.str('order_id');
  String? get invoiceId => fields.str('invoice_id');
  DateTime? get reconciledAt => fields.date('reconciled_at');
  String? get reconciliationNote => fields.str('reconciliation_note');
  DateTime? get createdAt => fields.date('created_at');
}

final class CheckoutSubscription {
  const CheckoutSubscription(this.fields);
  final JsonMap fields;
  String? get provider => fields.str('provider');
  String? get providerSubscriptionId => fields.str('provider_subscription_id');
  String? get planKey => fields.str('plan_key');
  String? get status => fields.str('status');
  String? get buyerEmail => fields.str('buyer_email');
  DateTime? get currentPeriodStart => fields.date('current_period_start');
  DateTime? get currentPeriodEnd => fields.date('current_period_end');
  DateTime? get nextBilledAt => fields.date('next_billed_at');
  DateTime? get cancelAt => fields.date('cancel_at');
  String? get orderId => fields.str('order_id');
  DateTime? get createdAt => fields.date('created_at');
}

/// `GET /api/v1/payments/checkout` (payments.view + platform admin).
final class CheckoutLedger {
  const CheckoutLedger(this.fields);
  final JsonMap fields;
  List<CheckoutPayment> get payments => fields
      .nestedList('payments')
      .map(CheckoutPayment.new)
      .toList(growable: false);
  List<CheckoutSubscription> get subscriptions => fields
      .nestedList('subscriptions')
      .map(CheckoutSubscription.new)
      .toList(growable: false);
  int get unreconciledCount => fields.integer('unreconciled_count') ?? 0;
  int get total => fields.integer('total') ?? 0;
}

/// One pending/unreconciled provider webhook event. The payload
/// stays server-side; reprocess replays it there.
final class UnreconciledEvent {
  const UnreconciledEvent(this.fields);
  final JsonMap fields;
  String? get provider => fields.str('provider');
  String? get eventId => fields.str('event_id');
  String? get eventType => fields.str('event_type');
  String? get reconciliationStatus => fields.str('reconciliation_status');
  String? get processingNote => fields.str('processing_note');
  DateTime? get occurredAt => fields.date('occurred_at');
  DateTime? get receivedAt => fields.date('received_at');
  DateTime? get processedAt => fields.date('processed_at');
  int? get reprocessCount => fields.integer('reprocess_count');
  DateTime? get lastReprocessedAt => fields.date('last_reprocessed_at');
}

/// Reprocess outcome; [reconciliation] is the server note verbatim.
final class ReprocessResult {
  const ReprocessResult(this.fields);
  final JsonMap fields;
  bool get ok => fields.boolean('ok') ?? false;
  String? get provider => fields.str('provider');
  String? get eventId => fields.str('event_id');
  String? get reconciliation => fields.str('reconciliation');
  String? get status => fields.str('status');
}

/// One guardrail violation from `POST /api/v1/pricing-config/check`
/// (wave 52): server `code` + `detail`, shown verbatim.
final class PricingViolation {
  const PricingViolation(this.fields);
  final JsonMap fields;
  String get code => fields.str('code') ?? '';
  String get detail => fields.str('detail') ?? '';
}

/// Result of the pricing guardrail check: `quotable_as_written`
/// is true only when every figure sits inside an approved range
/// (no approved range means no figures may be quoted).
final class PricingCheckResult {
  const PricingCheckResult(this.fields);
  final JsonMap fields;
  bool get quotableAsWritten => fields.boolean('quotable_as_written') ?? false;
  List<PricingViolation> get violations => fields
      .nestedList('violations')
      .map(PricingViolation.new)
      .toList(growable: false);
}

/// One marketed service from `GET /api/v1/services` (wave 52):
/// the reference catalog row (code/title/group/tagline/pricing
/// model types only — the backend deliberately has no price).
final class CatalogService {
  const CatalogService(this.fields);
  final JsonMap fields;
  String get code => fields.str('code') ?? '';
  String get title => fields.str('title') ?? code;
  String? get group => fields.str('service_group');
  String? get tagline => fields.str('tagline');
  List<String> get pricingModels => fields.stringList('pricing_models');
  List<String> get targetIndustries => fields.stringList('target_industries');
}

/// One transactional mail in the delivery ledger (wave 55).
/// The body is never exposed by the backend (it may carry a
/// single-use token); [recipientEmail] is staff-visible PII and
/// is never cached on device.
final class MailOutboxItem {
  const MailOutboxItem(this.fields);
  final JsonMap fields;
  String get id => fields.str('id') ?? '';
  String get kind => fields.str('kind') ?? '';
  String? get recipientEmail => fields.str('recipient_email');
  String get subject => fields.str('subject') ?? '';
  String get status => fields.str('status') ?? '';
  int get attempts => fields.integer('attempts') ?? 0;
  int get maxAttempts => fields.integer('max_attempts') ?? 0;
  DateTime? get nextAttemptAt => fields.date('next_attempt_at');
  String? get lastError => fields.str('last_error');
  String? get relatedType => fields.str('related_type');
  DateTime? get sentAt => fields.date('sent_at');
  DateTime? get createdAt => fields.date('created_at');

  /// Server retry rule: only failed/dead/not_configured rows
  /// requeue (and only when the body was stored — the server
  /// answers 422 verbatim when it was not).
  bool get canRetry =>
      status == 'failed' || status == 'dead' || status == 'not_configured';
}

/// Per-status ledger counts plus the honest configuration state
/// that decides whether dispatch/retries can actually send.
final class MailOutboxSummary {
  const MailOutboxSummary(this.fields);
  final JsonMap fields;
  int get queued => fields.integer('queued') ?? 0;
  int get sending => fields.integer('sending') ?? 0;
  int get sent => fields.integer('sent') ?? 0;
  int get failed => fields.integer('failed') ?? 0;
  int get notConfigured => fields.integer('not_configured') ?? 0;
  int get dead => fields.integer('dead') ?? 0;
  bool get smtpConfigured => fields.boolean('smtp_configured') ?? false;
  bool get encryptionConfigured =>
      fields.boolean('encryption_configured') ?? false;
}

/// `GET /api/v1/mail-outbox` page (flat, no envelope):
/// `{items,total,limit,offset,summary}`.
final class MailOutboxPage {
  const MailOutboxPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
    required this.summary,
  });
  final List<MailOutboxItem> items;
  final int total;
  final int limit;
  final int offset;
  final MailOutboxSummary summary;
  bool get hasMore => offset + items.length < total;
}

/// `POST /api/v1/mail-outbox/dispatch` outcome: one bounded
/// pass over due mail, counts exactly as the server reports.
final class MailDispatchResult {
  const MailDispatchResult(this.fields);
  final JsonMap fields;
  int get claimed => fields.integer('claimed') ?? 0;
  int get sent => fields.integer('sent') ?? 0;
  int get failed => fields.integer('failed') ?? 0;
  int get notConfigured => fields.integer('not_configured') ?? 0;
  int get dead => fields.integer('dead') ?? 0;
}

/// One platform-admin erasure request row (`GET
/// /api/v1/admin/erasure-requests`, wave 74). Subject/workspace
/// ids and the reason are staff PII: live-only, never cached.
/// Legal-hold counts come from the server snapshot taken when
/// the request was created.
final class AdminErasureRequest {
  const AdminErasureRequest(this.fields);
  final JsonMap fields;
  String get id => fields.str('id') ?? '';
  String get kind => fields.str('kind') ?? '';
  String? get subjectUserId => fields.str('subject_user_id');
  String? get workspaceId => fields.str('workspace_id');
  String? get requestedBy => fields.str('requested_by');
  String get requestSource => fields.str('request_source') ?? '';
  String get status => fields.str('status') ?? '';
  String? get reason => fields.str('reason');
  DateTime? get coolingOffUntil => fields.date('cooling_off_until');
  JsonMap get legalHold => fields.nested('legal_hold');
  String? get lastError => fields.str('last_error');
  DateTime? get executedAt => fields.date('executed_at');
  DateTime? get cancelledAt => fields.date('cancelled_at');
  DateTime? get createdAt => fields.date('created_at');
  bool get isPending => status == 'pending';

  /// True once the server cooling-off instant has passed; only
  /// then may execute run without the admin force override.
  bool get coolingElapsed {
    final until = coolingOffUntil;
    return until != null && !until.isAfter(DateTime.now());
  }

  /// Non-zero legal-hold counts, humanized by the UI. Records
  /// under hold are preserved anonymized, never erased.
  List<(String, int)> get legalHoldCounts => [
    for (final entry in legalHold.entries)
      if (entry.value is num && (entry.value as num) > 0)
        (entry.key, (entry.value as num).toInt()),
  ];
}

/// Failed-work counts (`GET /api/v1/admin/dead-letter`, wave
/// 74). A source named in [unavailableSources] errored on the
/// server: its count is unknown and must never render as 0.
final class DeadLetterSummary {
  const DeadLetterSummary(this.fields);
  final JsonMap fields;
  int get outboxDead => fields.integer('outbox_dead') ?? 0;
  DateTime? get outboxOldestDeadAt => fields.date('outbox_oldest_dead_at');
  int get biReportRunsFailed7d =>
      fields.integer('bi_report_runs_failed_7d') ?? 0;
  int get analysisJobsFailed => fields.integer('analysis_jobs_failed') ?? 0;
  List<String> get unavailableSources =>
      fields.stringList('unavailable_sources');
  bool get outboxUnavailable => unavailableSources.contains('outbox');
  bool get biUnavailable => unavailableSources.contains('bi_report_runs');
  bool get analysisUnavailable => unavailableSources.contains('analysis_jobs');
}

/// Platform-admin usage totals (`GET /api/v1/admin/usage`,
/// wave 75): aggregates only, no tenant rows. [storageBytes]
/// is null when the server does not track byte size — unknown,
/// never zero; [missingDimensions] names what is not measured.
/// Live-only, never cached.
final class PlatformUsage {
  const PlatformUsage(this.fields);
  final JsonMap fields;
  int? get windowDays => fields.integer('window_days');
  DateTime? get since => fields.date('since');
  int? get workspaces => fields.integer('workspaces');
  int? get users => fields.integer('users');
  int? get activeUsers => fields.integer('active_users');
  int? get usageEvents => fields.integer('usage_events');
  int? get aiEvents => fields.integer('ai_events');
  int? get aiTokens => fields.integer('ai_tokens');
  int? get providerUnits => fields.integer('provider_units');
  int? get orders => fields.integer('orders');
  int? get ordersPaid => fields.integer('orders_paid');
  int? get leadsCreated => fields.integer('leads_created');
  int? get mediaAssets => fields.integer('media_assets');
  int? get storageBytes => fields.integer('storage_bytes');
  List<String> get missingDimensions => fields.stringList('missing_dimensions');
}
