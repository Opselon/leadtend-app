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
    items: json.nestedList('items').map(JsonRecord.new).toList(growable: false),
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

  static Booking booking(JsonMap json) => Booking(JsonRecord(json));

  static BookingSettings bookingSettings(JsonMap json) => BookingSettings(
    configured: json.boolean('configured') ?? false,
    enabled: json.boolean('enabled') ?? false,
    timezone: json.str('timezone'),
    workingHours: json.str('working_hours'),
    slotMinutes: json.integer('slot_minutes') ?? 0,
    bufferMinutes: json.integer('buffer_minutes') ?? 0,
    leadTimeHours: json.integer('lead_time_hours') ?? 0,
    horizonDays: json.integer('horizon_days') ?? 0,
    holdMinutes: json.integer('hold_minutes') ?? 0,
    effectiveSource: json.str('effective_source'),
  );

  static List<TeamMember> teamMembers(JsonMap json) => json
      .nestedList('members')
      .map((m) => TeamMember(JsonRecord(m)))
      .toList(growable: false);

  static TeamMember teamMember(JsonMap json) => TeamMember(JsonRecord(json));

  static List<TeamInvitation> invitations(JsonMap json) => json
      .nestedList('invitations')
      .map((i) => TeamInvitation(JsonRecord(i)))
      .toList(growable: false);

  static TeamInvitation invitation(JsonMap json) =>
      TeamInvitation(JsonRecord(json));

  static List<WorkspaceRole> roles(JsonMap json) => json
      .nestedList('roles')
      .map((r) => WorkspaceRole(JsonRecord(r)))
      .toList(growable: false);

  static WorkspaceRole role(JsonMap json) => WorkspaceRole(JsonRecord(json));

  static List<PermissionCatalogItem> permissionCatalog(JsonMap json) => json
      .nestedList('items')
      .map(PermissionCatalogItem.new)
      .toList(growable: false);

  static List<PricingRange> pricingRanges(JsonMap json) => json
      .nestedList('items')
      .map((r) => PricingRange(JsonRecord(r)))
      .toList(growable: false);

  static PricingRange pricingRange(JsonMap json) =>
      PricingRange(JsonRecord(json));

  static List<PricingConfigEntry> pricingConfig(JsonMap json) => json
      .nestedList('items')
      .map(PricingConfigEntry.new)
      .toList(growable: false);

  static PricingCheckResult pricingCheck(JsonMap json) =>
      PricingCheckResult(json);

  static MailOutboxPage mailOutbox(JsonMap json) => MailOutboxPage(
    items: json
        .nestedList('items')
        .map(MailOutboxItem.new)
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
    summary: MailOutboxSummary(json.nested('summary')),
  );

  static MailOutboxItem mailItem(JsonMap json) => MailOutboxItem(json);

  static MailDispatchResult mailDispatch(JsonMap json) =>
      MailDispatchResult(json);

  static List<CatalogService> servicesCatalog(JsonMap json) =>
      json.nestedList('items').map(CatalogService.new).toList(growable: false);

  static Page<AdminPayment> adminPayments(JsonMap json) => Page(
    items: json
        .nestedList('items')
        .map((item) => AdminPayment(JsonRecord(item)))
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// Wave6ObjectResponse `{data: row}`.
  static AdminPayment adminPayment(JsonMap json) =>
      AdminPayment(JsonRecord(json.nested('data')));

  static Page<AdminContract> adminContracts(JsonMap json) => Page(
    items: json
        .nestedList('items')
        .map((item) => AdminContract(JsonRecord(item)))
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// Wave6ObjectResponse `{data: row}`.
  static AdminContract adminContract(JsonMap json) =>
      AdminContract(JsonRecord(json.nested('data')));

  static Page<AdminConversation> conversations(JsonMap json) => Page(
    items: json
        .nestedList('items')
        .map((item) => AdminConversation(JsonRecord(item)))
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// Wave6ObjectResponse `{data: row}`.
  static AdminConversation conversation(JsonMap json) =>
      AdminConversation(JsonRecord(json.nested('data')));

  static Page<ConversationMessage> conversationMessages(JsonMap json) => Page(
    items: json
        .nestedList('items')
        .map((item) => ConversationMessage(JsonRecord(item)))
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// Wave6ObjectResponse `{data: row}`.
  static ConversationMessage conversationMessage(JsonMap json) =>
      ConversationMessage(JsonRecord(json.nested('data')));

  static Page<AdminMeeting> meetings(JsonMap json) => Page(
    items: json
        .nestedList('items')
        .map((item) => AdminMeeting(JsonRecord(item)))
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// Wave6ObjectResponse `{data: row}`.
  static AdminMeeting meeting(JsonMap json) =>
      AdminMeeting(JsonRecord(json.nested('data')));

  static Page<AdminProposal> proposals(JsonMap json) => Page(
    items: json
        .nestedList('items')
        .map((item) => AdminProposal(JsonRecord(item)))
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// Wave6ObjectResponse `{data: row}`.
  static AdminProposal proposal(JsonMap json) =>
      AdminProposal(JsonRecord(json.nested('data')));

  static CheckoutLedger checkoutLedger(JsonMap json) => CheckoutLedger(json);

  static Page<UnreconciledEvent> unreconciledEvents(JsonMap json) => Page(
    items: json
        .nestedList('events')
        .map(UnreconciledEvent.new)
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static ReprocessResult reprocessResult(JsonMap json) => ReprocessResult(json);
}
