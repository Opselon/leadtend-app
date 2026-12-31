import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/bookings/bookings.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/checkout_catalog_refunds.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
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

  static TrashItem trashItem(JsonMap json) => TrashItem(JsonRecord(json));

  static TrashPage trash(JsonMap json) => TrashPage(
    items: json
        .nestedList('items')
        .map((item) => TrashItem(JsonRecord(item)))
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
    restoreWindowDays: json.integer('restore_window_days'),
  );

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

  // Booking catalog depth: flat DTOs, lists are bare
  // arrays (parsed from the raw body, never an envelope guess).
  static BookingHost bookingHost(JsonMap json) => BookingHost(
    id: json.str('id') ?? '',
    slug: json.str('slug') ?? '',
    displayName: json.str('display_name') ?? '',
    email: json.str('email'),
    timezone: json.str('timezone') ?? '',
    workingHours: json.str('working_hours') ?? '',
    enabled: json.boolean('enabled') ?? false,
    sortOrder: json.integer('sort_order') ?? 0,
    syncProvider: json.str('sync_provider') ?? 'none',
    syncStatus: json.str('sync_status') ?? 'not_configured',
    syncDetail: json.str('sync_detail'),
    syncUrlConfigured: json.boolean('sync_url_configured') ?? false,
    caldavUsername: json.str('caldav_username'),
    caldavPasswordConfigured:
        json.boolean('caldav_password_configured') ?? false,
    lastSyncedAt: json.date('last_synced_at'),
    feedConfigured: json.boolean('feed_configured') ?? false,
    busyBlockCount: json.integer('busy_block_count') ?? 0,
  );

  static ApprovalQueueDecision approvalQueueDecision(JsonMap json) =>
      ApprovalQueueDecision(
        kind: json.str('kind') ?? '',
        id: json.str('id') ?? '',
        status: json.str('status') ?? '',
        sent: json.boolean('sent') ?? false,
      );

  static BookingHostSyncResult bookingHostSyncResult(JsonMap json) =>
      BookingHostSyncResult(
        hostId: json.str('host_id') ?? '',
        syncProvider: json.str('sync_provider') ?? 'none',
        syncStatus: json.str('sync_status') ?? '',
        syncDetail: json.str('sync_detail'),
        busyBlocks: json.integer('busy_blocks') ?? 0,
        lastSyncedAt: json.date('last_synced_at'),
      );

  static BookingFeedToken bookingFeedToken(JsonMap json) => BookingFeedToken(
    hostId: json.str('host_id') ?? '',
    feedUrl: json.str('feed_url') ?? '',
  );

  static List<BookingHost> bookingHosts(Object? raw) =>
      asJsonMapList(raw).map(bookingHost).toList(growable: false);

  static BookingEventType bookingEventType(JsonMap json) => BookingEventType(
    id: json.str('id') ?? '',
    hostId: json.str('host_id') ?? '',
    slug: json.str('slug') ?? '',
    name: json.str('name') ?? '',
    description: json.str('description'),
    location: json.str('location'),
    durationMinutes: json.integer('duration_minutes') ?? 0,
    bufferMinutes: json.integer('buffer_minutes'),
    leadTimeHours: json.integer('lead_time_hours'),
    horizonDays: json.integer('horizon_days'),
    holdMinutes: json.integer('hold_minutes'),
    reminderOffsetsMinutes: json['reminder_offsets_minutes'] is List
        ? [
            for (final value in json['reminder_offsets_minutes'] as List)
              if (value is num) value.toInt(),
          ]
        : null,
    enabled: json.boolean('enabled') ?? false,
    sortOrder: json.integer('sort_order') ?? 0,
  );

  static List<BookingEventType> bookingEventTypes(Object? raw) =>
      asJsonMapList(raw).map(bookingEventType).toList(growable: false);

  static BookingBusyBlock bookingBusyBlock(JsonMap json) => BookingBusyBlock(
    id: json.str('id') ?? '',
    hostId: json.str('host_id') ?? '',
    startsAt: json.date('starts_at'),
    endsAt: json.date('ends_at'),
    source: json.str('source') ?? '',
    summary: json.str('summary'),
  );

  static List<BookingBusyBlock> bookingBusyBlocks(Object? raw) =>
      asJsonMapList(raw).map(bookingBusyBlock).toList(growable: false);

  static Page<BookingWaitlistEntry> bookingWaitlist(JsonMap json) => Page(
    items: json
        .nestedList('items')
        .map(
          (item) => BookingWaitlistEntry(
            id: item.str('id') ?? '',
            status: item.str('status') ?? '',
            hostSlug: item.str('host_slug'),
            hostName: item.str('host_name'),
            eventTypeSlug: item.str('event_type_slug'),
            eventTypeName: item.str('event_type_name'),
            desiredStart: item.date('desired_start'),
            name: item.str('name') ?? '',
            email: item.str('email') ?? '',
            position: item.integer('position'),
            offeredSlotStart: item.date('offered_slot_start'),
            offeredSlotEnd: item.date('offered_slot_end'),
            offerExpiresAt: item.date('offer_expires_at'),
            createdAt: item.date('created_at'),
          ),
        )
        .toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static BookingStats bookingStats(JsonMap json) => BookingStats(
    byStatus: [
      for (final row in json.nestedList('by_status'))
        (status: row.str('status') ?? '', count: row.integer('count') ?? 0),
    ],
    completed: json.integer('completed') ?? 0,
    noShow: json.integer('no_show') ?? 0,
    noShowRate: json.decimal('no_show_rate'),
    waitlistWaiting: json.integer('waitlist_waiting') ?? 0,
    waitlistOffered: json.integer('waitlist_offered') ?? 0,
    waitlistConverted: json.integer('waitlist_converted') ?? 0,
    remindersScheduled: json.integer('reminders_scheduled') ?? 0,
    remindersSent: json.integer('reminders_sent') ?? 0,
    remindersFailed: json.integer('reminders_failed') ?? 0,
    hosts: json.integer('hosts') ?? 0,
    eventTypes: json.integer('event_types') ?? 0,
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

  /// object-response envelope `{data: row}`.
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

  /// object-response envelope `{data: row}`.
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

  /// object-response envelope `{data: row}`.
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

  /// object-response envelope `{data: row}`.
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

  /// object-response envelope `{data: row}`.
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

  /// object-response envelope `{data: row}`.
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

  static CatalogSyncStatus catalogSyncStatus(JsonMap json) =>
      CatalogSyncStatus(json);

  static CatalogSyncRunResult catalogSyncRun(JsonMap json) =>
      CatalogSyncRunResult(json);

  static List<RefundExecution> refundExecutions(JsonMap json) => json
      .nestedList('refunds')
      .map(RefundExecution.new)
      .toList(growable: false);

  static RefundExecutionResult refundExecution(JsonMap json) =>
      RefundExecutionResult(json);

  static BillingNoticeDispatchOutcome billingNoticeDispatch(JsonMap json) =>
      BillingNoticeDispatchOutcome(json);

  static List<AdminErasureRequest> adminErasureRequests(JsonMap json) => json
      .nestedList('items')
      .map(AdminErasureRequest.new)
      .toList(growable: false);

  /// Create/reject answer `{request: row}`; execute answers
  /// `{request: row, result: {...}}` — the row is the record.
  static AdminErasureRequest adminErasureRequest(JsonMap json) =>
      AdminErasureRequest(json.nested('request'));

  static DeadLetterSummary deadLetter(JsonMap json) => DeadLetterSummary(json);

  static PlatformUsage platformUsage(JsonMap json) => PlatformUsage(json);

  /// Observability summary mapper. Reason: tolerant parsing of the
  /// SLO/RED/alert payload; null window figures stay null (no data
  /// is never rendered as 100%). Dependencies: observability_summary
  /// domain entities + JsonMap accessors only.
  static ObservabilitySummary observabilitySummary(JsonMap json) {
    RedMetricRow red(JsonMap row) => RedMetricRow(
      name: row.str('name') ?? '',
      total: row.integer('total') ?? 0,
      errors: row.integer('errors') ?? 0,
      errorPercent: row.decimal('error_percent') ?? 0,
      avgMs: row.decimal('avg_ms') ?? 0,
      p95Ms: row.integer('p95_ms') ?? 0,
    );
    return ObservabilitySummary(
      sloTargetPercent: json.decimal('slo_target_percent') ?? 0,
      windows: json
          .nestedList('windows')
          .map(
            (row) => SloWindow(
              window: row.str('window') ?? '',
              requests: row.integer('requests') ?? 0,
              errors: row.integer('errors') ?? 0,
              availabilityPercent: row.decimal('availability_percent'),
              burnRate: row.decimal('burn_rate'),
              avgMs: row.decimal('avg_ms'),
            ),
          )
          .toList(growable: false),
      budgetRequests: json.integer('budget_requests') ?? 0,
      budgetErrors: json.integer('budget_errors') ?? 0,
      budgetAllowedErrors: json.decimal('budget_allowed_errors') ?? 0,
      budgetConsumedPercent: json.decimal('budget_consumed_percent') ?? 0,
      budgetRemainingPercent: json.decimal('budget_remaining_percent') ?? 0,
      routes: json.nestedList('routes').map(red).toList(growable: false),
      workers: json.nestedList('workers').map(red).toList(growable: false),
      providers: json.nestedList('providers').map(red).toList(growable: false),
      gauges: json
          .nestedList('gauges')
          .map(
            (row) => MetricGauge(
              name: row.str('name') ?? '',
              value: row.decimal('value') ?? 0,
            ),
          )
          .toList(growable: false),
      inFlight: json.integer('in_flight') ?? 0,
      rateLimitedTotal: json.integer('rate_limited_total') ?? 0,
      alerts: json
          .nestedList('alerts')
          .map(
            (row) => PlatformAlert(
              id: row.str('id') ?? '',
              kind: row.str('kind') ?? '',
              severity: row.str('severity') ?? '',
              title: row.str('title') ?? '',
              detail: row.str('detail') ?? '',
              measured: row.decimal('measured') ?? 0,
              status: row.str('status') ?? 'unknown',
              firstSeenAt: row.date('first_seen_at'),
              lastSeenAt: row.date('last_seen_at'),
              resolvedAt: row.date('resolved_at'),
            ),
          )
          .toList(growable: false),
      alertEmailConfigured: json.boolean('alert_email_configured') ?? false,
      alertWebhookConfigured: json.boolean('alert_webhook_configured') ?? false,
      smtpConfigured: json.boolean('smtp_configured') ?? false,
      evaluatorEnabled: json.boolean('evaluator_enabled') ?? false,
    );
  }
}
