import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/checkout_catalog_refunds.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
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
  Future<Result<List<ApprovalEvent>>> approvalHistory(String kind, String id);

  /// `POST /api/v1/approval-center/{kind}/{id}/approve`. Internal only:
  /// approval never sends anything (`sent: false` in the response).
  Future<Result<ApprovalReview>> approve(
    String kind,
    String id, {
    String? note,
  });

  /// `POST /api/v1/approval-center/{kind}/{id}/reject` with optional note.
  Future<Result<ApprovalReview>> reject(String kind, String id, {String? note});

  /// `POST /api/v1/approval-queue/{kind}/{id}/approve`
  /// (approvals.decide, no step-up) — quick triage
  /// decision from the queue row without opening the review
  /// page. Body field is `review_note` (not `note`); approval
  /// never sends (`sent: false` in the response).
  Future<Result<ApprovalQueueDecision>> queueApprove(
    String kind,
    String id, {
    String? reviewNote,
  });

  /// `POST /api/v1/approval-queue/{kind}/{id}/reject`
  /// (approvals.decide, no step-up) with optional
  /// `review_note`. Never sends anything.
  Future<Result<ApprovalQueueDecision>> queueReject(
    String kind,
    String id, {
    String? reviewNote,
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

  // --- Task detail/edit/trash + restore -----------------
  // GET task: tasks.view. PATCH: tasks.update. DELETE/restore
  // task: tasks.delete. GET trash: trash.view. Restore
  // lead/account/contact: leads/accounts/contacts.delete.

  /// `GET /api/v1/tasks/{id}` — fresh detail (tasks.view).
  Future<Result<CrmTask>> taskDetail(String id);

  /// `PATCH /api/v1/tasks/{id}` (tasks.update) with a body built
  /// by `buildTaskPatch` (only changed fields; omitted = unchanged
  /// server-side). No `If-Match` header is sent — ApiClient has no
  /// per-request header support and the server treats it optional.
  Future<Result<CrmTask>> updateTask(String id, JsonMap body);

  /// `DELETE /api/v1/tasks/{id}` (tasks.delete) — soft-deletes and
  /// returns the trash item with its server restore deadline.
  Future<Result<TrashItem>> deleteTask(String id);

  /// `GET /api/v1/trash` (trash.view), newest deletion first.
  Future<Result<TrashPage>> trash({
    String? entityType,
    int limit = 50,
    int offset = 0,
  });

  /// `POST /api/v1/{leads|accounts|contacts|tasks}/{id}/restore`,
  /// dispatched by [TrashItem.entityType]; the caller must hold
  /// that entity's delete permission. Returns the live entity
  /// record; an expired restore window answers 409 verbatim.
  Future<Result<JsonRecord>> restoreTrashItem(TrashItem item);
  Future<Result<List<JsonRecord>>> team();

  /// `GET /api/v1/admin/users/{id}/evidence` (legal.consent.view;
  /// handler additionally requires platform admin, read is
  /// audited server-side).
  Future<Result<LegalEvidence>> userEvidence(String userId);
  Future<Result<Page<JsonRecord>>> auditLogs({int limit = 50, int offset = 0});
  Future<Result<JsonMap>> aiEngineStatus();
  Future<Result<Page<Booking>>> adminBookings({
    String? status,
    int limit = 50,
    int offset = 0,
  });
  // --- Booking administration ---------------------------
  // Settings read: bookings.view. Settings save + transitions:
  // bookings.manage (settings save also needs platform-admin
  // server-side). Transitions mirror the server state machine:
  // pending -> confirmed/declined/cancelled, confirmed -> cancelled;
  // reschedule only pending/confirmed into a currently offered slot.

  /// `GET /api/v1/bookings/settings` (bookings.view).
  Future<Result<BookingSettings>> bookingSettings();

  /// `PUT /api/v1/bookings/settings` (bookings.manage).
  Future<Result<BookingSettings>> saveBookingSettings(BookingSettings settings);

  /// `POST /api/v1/bookings/{id}/confirm` (bookings.manage).
  Future<Result<Booking>> confirmBooking(String id);

  /// `POST /api/v1/bookings/{id}/decline` (bookings.manage).
  Future<Result<Booking>> declineBooking(String id);

  /// `POST /api/v1/bookings/{id}/cancel` (bookings.manage).
  Future<Result<Booking>> cancelAdminBooking(String id, {String? reason});

  /// `POST /api/v1/bookings/{id}/reschedule` (bookings.manage).
  Future<Result<Booking>> rescheduleAdminBooking(String id, DateTime slotStart);

  // --- Booking catalog depth ----------------------------
  // Reads bookings.view (+ platform workspace server-side); catalog
  // writes bookings.manage (+ platform-admin); complete/no-show
  // bookings.manage (+ platform workspace, confirmed only).

  /// `POST /api/v1/bookings/{id}/complete` (bookings.manage).
  Future<Result<Booking>> completeBooking(String id);

  /// `POST /api/v1/bookings/{id}/no-show` (bookings.manage).
  Future<Result<Booking>> noShowBooking(String id);

  /// `GET /api/v1/bookings/stats` (bookings.view).
  Future<Result<BookingStats>> bookingStats();

  /// `GET /api/v1/bookings/hosts` (bookings.view, bare array).
  Future<Result<List<BookingHost>>> bookingHosts();

  /// `POST /api/v1/bookings/hosts` (bookings.manage, 201).
  Future<Result<BookingHost>> createBookingHost(BookingHost host);

  /// `PUT /api/v1/bookings/hosts/{id}` (bookings.manage).
  Future<Result<BookingHost>> updateBookingHost(BookingHost host);

  /// `GET /api/v1/bookings/event-types` (bookings.view, bare array).
  Future<Result<List<BookingEventType>>> bookingEventTypes();

  /// `POST /api/v1/bookings/event-types` (bookings.manage, 201).
  Future<Result<BookingEventType>> createBookingEventType(
    BookingEventType eventType,
  );

  /// `PUT /api/v1/bookings/event-types/{id}` (bookings.manage).
  Future<Result<BookingEventType>> updateBookingEventType(
    BookingEventType eventType,
  );

  /// `POST /api/v1/bookings/hosts/{id}/feed-token`
  /// (bookings.manage + platform-admin server-side, no step-up.
  /// Creates or rotates the host ICS feed token: any
  /// previous feed URL stops working immediately and the new
  /// URL (embedding the plaintext token) is returned once only.
  /// There is no revoke endpoint; rotating again replaces it.
  Future<Result<BookingFeedToken>> rotateBookingHostFeedToken(String hostId);

  /// `POST /api/v1/bookings/hosts/{id}/sync` (bookings.manage
  /// + platform-admin server-side, no step-up, no body.
  /// Fetches the host's external calendar and
  /// replaces that provider's busy blocks; provider `none`
  /// returns `not_configured` and a fetch failure returns
  /// `failed` with the reason — both HTTP 200 outcomes.
  Future<Result<BookingHostSyncResult>> syncBookingHost(String hostId);

  /// `GET /api/v1/bookings/hosts/{id}/busy-blocks` (bookings.view).
  Future<Result<List<BookingBusyBlock>>> bookingBusyBlocks(String hostId);

  /// `POST /api/v1/bookings/hosts/{id}/busy-blocks` (bookings.manage).
  Future<Result<BookingBusyBlock>> createBookingBusyBlock(
    String hostId, {
    required DateTime startsAt,
    required DateTime endsAt,
    String? summary,
  });

  /// `DELETE /api/v1/bookings/hosts/{id}/busy-blocks/{block_id}`
  /// (bookings.manage, manual blocks only, 204).
  Future<Result<void>> deleteBookingBusyBlock(String hostId, String blockId);

  /// `GET /api/v1/bookings/waitlist` (bookings.view). Visitor PII:
  /// live-only, never cached.
  Future<Result<Page<BookingWaitlistEntry>>> bookingWaitlist({
    String? status,
    int limit = 50,
    int offset = 0,
  });

  // --- Staff invoices -----------------------------------
  // Reads payments.view, writes payments.manage (rbac_guard.rs).
  // PUT/PATCH take the full InvoiceInput and edit drafts only;
  // DELETE is draft-only; order-linked invoices are refused by the
  // server and its message surfaces verbatim. Send rotates the
  // share token; print returns the server HTML document.

  /// `GET /api/v1/invoices` (payments.view).
  Future<Result<Page<AdminInvoice>>> adminInvoices({
    int limit = 50,
    int offset = 0,
  });

  /// `GET /api/v1/invoices/{id}` (payments.view).
  Future<Result<AdminInvoice>> adminInvoice(String id);

  /// `POST /api/v1/invoices` (payments.manage), 201.
  Future<Result<AdminInvoice>> createAdminInvoice(InvoiceInput input);

  /// `PUT /api/v1/invoices/{id}` full replace, draft only
  /// (payments.manage). The number is ignored server-side.
  Future<Result<AdminInvoice>> replaceAdminInvoice(
    String id,
    InvoiceInput input,
  );

  /// `PATCH /api/v1/invoices/{id}` (payments.manage). The server
  /// routes PATCH to the same full-input update as PUT — there is
  /// no partial body — so callers resend the whole record.
  Future<Result<AdminInvoice>> patchAdminInvoice(String id, InvoiceInput input);

  /// `DELETE /api/v1/invoices/{id}`, draft only (payments.manage).
  Future<Result<void>> deleteAdminInvoice(String id);

  /// `GET /api/v1/invoices/{id}/print` (payments.view): the server
  /// HTML document as text. It is HTML, not a PDF.
  Future<Result<String>> printAdminInvoice(String id);

  /// `POST /api/v1/invoices/{id}/send` (payments.manage): rotates
  /// the share token, draft -> sent, emails the customer when SMTP
  /// is configured; the outcome is reported, never assumed.
  Future<Result<InvoiceSendResult>> sendAdminInvoice(String id);

  /// `POST /api/v1/invoices/{id}/status` with `{status}`
  /// (payments.manage); transitions are server-enforced.
  Future<Result<AdminInvoice>> setAdminInvoiceStatus(String id, String status);
  // --- Staff payments ------------------------------------
  // Recorded payments: payments.view reads, payments.manage writes.
  // Checkout ledger / unreconciled / reprocess additionally require
  // platform-admin server-side; non-platform staff get 403 and the
  // error surfaces verbatim. Contracts list is contracts.view and
  // is only the record-payment picker for now.

  /// `GET /api/v1/payments` (payments.view).
  Future<Result<Page<AdminPayment>>> adminPayments({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  });

  /// `POST /api/v1/payments` (payments.manage), 201 `{data: row}`.
  Future<Result<AdminPayment>> recordAdminPayment(PaymentInput input);

  /// `GET /api/v1/contracts` (contracts.view) — picker only.
  Future<Result<Page<AdminContract>>> adminContracts({
    String? status,
    int limit = 50,
    int offset = 0,
  });

  /// `POST /api/v1/contracts` (contracts.manage), 201 `{data: row}`.
  Future<Result<AdminContract>> createAdminContract(ContractInput input);

  /// `PATCH /api/v1/contracts/{id}` (contracts.manage), `{data: row}`.
  Future<Result<AdminContract>> patchAdminContract(
    String id,
    ContractInput input,
  );

  /// `GET /api/v1/conversations` (conversations.view).
  Future<Result<Page<AdminConversation>>> conversations({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  });

  /// `POST /api/v1/conversations` (conversations.manage),
  /// 201 `{data: row}`.
  Future<Result<AdminConversation>> createConversation(ConversationInput input);

  /// `GET /api/v1/conversations/{id}/messages`
  /// (conversations.view), newest first.
  Future<Result<Page<ConversationMessage>>> conversationMessages(
    String conversationId, {
    int limit = 50,
    int offset = 0,
  });

  /// `POST /api/v1/conversations/{id}/messages`
  /// (conversations.manage), 201 `{data: row}`. Record-only:
  /// the backend never sends the message.
  Future<Result<ConversationMessage>> recordConversationMessage(
    String conversationId,
    MessageInput input,
  );

  /// `GET /api/v1/meetings` (meetings.view).
  Future<Result<Page<AdminMeeting>>> meetings({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  });

  /// `POST /api/v1/meetings` (meetings.manage), 201
  /// `{data: row}`. Record-only: no invitation is sent.
  Future<Result<AdminMeeting>> createMeeting(MeetingInput input);

  /// `PATCH /api/v1/meetings/{id}` (meetings.manage),
  /// `{data: row}`. Only provided fields change.
  Future<Result<AdminMeeting>> patchMeeting(String id, MeetingInput input);

  /// `GET /api/v1/proposals` (proposals.view).
  Future<Result<Page<AdminProposal>>> proposals({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  });

  /// `POST /api/v1/proposals` (proposals.create), 201
  /// `{data: row}`. Record-only: nothing is sent.
  Future<Result<AdminProposal>> createProposal(ProposalInput input);

  /// `PATCH /api/v1/proposals/{id}` (proposals.update),
  /// `{data: row}`. Only provided fields change.
  Future<Result<AdminProposal>> patchProposal(String id, ProposalInput input);

  /// `GET /api/v1/payments/checkout` (payments.view + platform admin).
  Future<Result<CheckoutLedger>> checkoutLedger({
    int limit = 50,
    int offset = 0,
  });

  /// `GET /api/v1/payments/checkout/unreconciled`
  /// (payments.view + platform admin).
  Future<Result<Page<UnreconciledEvent>>> unreconciledEvents({
    int limit = 50,
    int offset = 0,
  });

  /// `POST .../unreconciled/{provider}/{event_id}/reprocess`, no
  /// body (payments.manage + platform admin). Idempotent server-side.
  Future<Result<ReprocessResult>> reprocessUnreconciled(
    String provider,
    String eventId,
  );

  /// `GET /api/v1/payments/checkout/catalog-sync`
  /// (payments.view + platform admin): provider sync/checkout
  /// configuration honesty, link counts, latest runs. Live-only.
  Future<Result<CatalogSyncStatus>> catalogSyncStatus();

  /// `POST /api/v1/payments/checkout/catalog-sync`
  /// (payments.manage + platform admin + fresh step-up).
  /// Dry-run validates only; a provider without keys answers
  /// a `disabled` run, never a faked success.
  Future<Result<CatalogSyncRunResult>> syncCatalog(CatalogSyncInput input);

  /// `GET /api/v1/payments/checkout/refunds` (payments.view +
  /// platform admin): latest 100 executions, newest first.
  Future<Result<List<RefundExecution>>> refundExecutions();

  /// `POST /api/v1/payments/checkout/refunds`
  /// (payments.manage + platform admin + fresh step-up).
  /// Idempotency-key replay returns the existing execution;
  /// reconciliation happens only via the provider webhook.
  Future<Result<RefundExecutionResult>> executeRefund(
    RefundExecutionInput input,
  );

  /// `POST /api/v1/payments/checkout/notices/dispatch`
  /// (payments.manage + platform admin + fresh step-up), no
  /// request body: dispatch due billing notices from the
  /// durable outbox (server-side limit 50, claim leases stop
  /// duplicates; SMTP-unconfigured rows stay queued). The
  /// outcome counts are live-only and never cached.
  Future<Result<BillingNoticeDispatchOutcome>> dispatchBillingNotices();

  Future<Result<Page<JsonRecord>>> pricingAdmin({
    int limit = 100,
    int offset = 0,
  });

  // --- Team & roles (issue #12) -------------------------------------
  // Reads: team.view (members), team.manage (invitations),
  // roles.view (roles). Writes: team.manage / roles.manage. The
  // server enforces delegation limits (grants subset of the actor,
  // owner-role and last-owner guards); errors surface verbatim.

  /// `GET /api/v1/team/invitations` (team.manage).
  Future<Result<List<TeamInvitation>>> invitations();

  /// `POST /api/v1/team/invitations` (team.manage). The token is
  /// mailed by the server, never returned; the response reports the
  /// mail outcome in `email_delivery`.
  Future<Result<TeamInvitation>> invite({
    required String email,
    String? roleId,
  });

  /// `POST /api/v1/team` (team.manage + fresh step-up): directly
  /// add a member. A brand-new email creates the account and
  /// needs [temporaryPassword]; an existing account is added
  /// as-is (owner/admin only server-side, password ignored).
  /// The server enforces delegation/owner boundaries; refusals
  /// surface verbatim.
  Future<Result<TeamMember>> addTeamMember({
    required String email,
    required String displayName,
    String? temporaryPassword,
    String? roleId,
  });

  /// `DELETE /api/v1/team/invitations/{id}` (team.manage).
  Future<Result<void>> revokeInvitation(String id);

  /// `PATCH /api/v1/team/{user_id}` with `{role_id}` (team.manage).
  Future<Result<TeamMember>> changeMemberRole(
    String userId, {
    required String roleId,
  });

  /// `DELETE /api/v1/team/{user_id}` (team.manage). Removes the
  /// workspace membership; the server refuses removing the last owner.
  Future<Result<void>> removeMember(String userId);

  /// `GET /api/v1/roles` (roles.view).
  Future<Result<List<WorkspaceRole>>> roles();

  /// `POST /api/v1/roles` (roles.manage). Grants must be a subset of
  /// the caller's own permissions (server-enforced).
  Future<Result<WorkspaceRole>> createRole({
    required String displayName,
    String? description,
    required List<RoleGrant> permissions,
  });

  /// `PATCH /api/v1/roles/{id}` (roles.manage). Custom roles only;
  /// `permissions` replaces the whole grant set when provided.
  Future<Result<WorkspaceRole>> updateRole(
    String id, {
    required String displayName,
    String? description,
    required List<RoleGrant> permissions,
  });

  /// `DELETE /api/v1/roles/{id}` (roles.manage). Custom roles only.
  Future<Result<void>> deleteRole(String id);

  /// `GET /api/v1/permissions/catalog` (authenticated). Fetched only
  /// when the role editor opens.
  Future<Result<List<PermissionCatalogItem>>> permissionCatalog();

  // --- Pricing admin (issue #12) ------------------------------------
  // Reads pricing.view, writes pricing.manage; the server also
  // requires the platform workspace/admin. Every write is audited
  // server-side; submitted orders keep their price snapshot.

  /// `GET /api/v1/pricing-tiers` (pricing.view).
  Future<Result<Page<JsonRecord>>> pricingTiers({
    int limit = 500,
    int offset = 0,
  });

  /// `PATCH /api/v1/pricing-tiers/{id}` (pricing.manage). The Basic
  /// tier price follows the published service price (server rule).
  Future<Result<JsonRecord>> updatePricingTier(
    String id, {
    required int priceUsd,
    required bool isActive,
    String? paddlePriceId,
    String? moonpayPaylinkId,
    String? moonpayPaylinkUrl,
  });

  /// `GET /api/v1/pricing-addons` (pricing.view).
  Future<Result<Page<JsonRecord>>> pricingAddons({
    int limit = 100,
    int offset = 0,
  });

  /// `PATCH /api/v1/pricing-addons/{key}` (pricing.manage).
  Future<Result<JsonRecord>> updatePricingAddon(
    String key, {
    required int pricePercent,
    required int minPriceUsd,
    required bool isActive,
  });

  /// `POST /api/v1/service-prices` (pricing.manage).
  Future<Result<JsonRecord>> createServicePrice(ServicePriceInput input);

  /// `PATCH /api/v1/service-prices/{id}` (pricing.manage).
  Future<Result<JsonRecord>> updateServicePrice(
    String id,
    ServicePriceInput input,
  );

  /// `DELETE /api/v1/service-prices/{id}` (pricing.manage).
  Future<Result<void>> deleteServicePrice(String id);

  /// `GET /api/v1/service-prices/{id}` (pricing.view + platform
  /// workspace): one price, fresh from the server — detail and
  /// edit start here, never from a stale list row. Live-only.
  Future<Result<JsonRecord>> servicePrice(String id);

  /// `PUT /api/v1/service-prices/{id}` (pricing.manage +
  /// platform admin + fresh step-up): full `PriceInput`
  /// replacement. A stale step-up answers `step_up_required`;
  /// call [stepUp] and retry once.
  Future<Result<JsonRecord>> replaceServicePrice(
    String id,
    ServicePriceInput input,
  );

  /// `GET /api/v1/pricing-config` (pricing.view): real service list
  /// with quotable state, used as the create picker.
  Future<Result<List<PricingConfigEntry>>> pricingConfig();

  /// `GET /api/v1/pricing-ranges` (pricing.view).
  Future<Result<List<PricingRange>>> pricingRanges();

  /// `POST /api/v1/pricing-ranges` (pricing.manage).
  Future<Result<PricingRange>> createPricingRange({
    required String serviceCode,
    required int minUsd,
    required int maxUsd,
    String? notes,
  });

  /// `PATCH /api/v1/pricing-ranges/{id}` with `{is_active}`
  /// (pricing.manage) — the only patch the API accepts.
  Future<Result<PricingRange>> setPricingRangeActive(
    String id, {
    required bool isActive,
  });

  /// `DELETE /api/v1/pricing-ranges/{id}` (pricing.manage).
  Future<Result<void>> deletePricingRange(String id);

  /// `GET /api/v1/pricing-ranges/{id}` (pricing.view): one
  /// approved range, fresh from the server. Live-only.
  Future<Result<PricingRange>> pricingRange(String id);

  /// `PUT /api/v1/pricing-ranges/{id}` (pricing.manage + fresh
  /// step-up): full `UpdatePricingRangeRequest` replacement and
  /// re-approval; `service_code` is immutable and absent, and a
  /// second active range for the service answers 409 verbatim.
  Future<Result<PricingRange>> replacePricingRange(
    String id, {
    required int minUsd,
    required int maxUsd,
    String? notes,
    required bool isActive,
  });

  /// `POST /api/v1/pricing-config/check` (`pricing.view`): check
  /// quote text against approved ranges. Nothing is sent or
  /// stored; violations come back verbatim.
  Future<Result<PricingCheckResult>> checkPricingText(String text);

  /// `GET /api/v1/services` (`services.view`): the marketed
  /// services catalog (pricing model types only, no prices).
  Future<Result<List<CatalogService>>> servicesCatalog();

  /// `GET /api/v1/mail-outbox` (mail.view + platform workspace
  /// server-side). Live-only: recipient addresses are PII and
  /// are never cached.
  Future<Result<MailOutboxPage>> mailOutbox({
    String? status,
    int limit = 30,
    int offset = 0,
  });

  /// `POST /api/v1/mail-outbox/dispatch` (mail.manage + platform
  /// + fresh step-up). A stale step-up answers 403 with code
  /// `step_up_required`; call [stepUp] and retry once.
  Future<Result<MailDispatchResult>> dispatchMail();

  /// `POST /api/v1/mail-outbox/{id}/retry` (same gates). Only
  /// failed/dead/not_configured rows with a stored body requeue;
  /// refusals are shown verbatim.
  Future<Result<MailOutboxItem>> retryMail(String id);

  /// `GET /api/v1/admin/erasure-requests` (`data.erasure.admin`
  /// + platform admin server-side). Latest 100, newest
  /// first. Live-only: subject ids/reasons are staff PII and are
  /// never cached.
  Future<Result<List<AdminErasureRequest>>> adminErasureRequests();

  /// `POST /api/v1/admin/erasure-requests` (same gates + fresh
  /// step-up). [confirmation] must be the exact server phrase
  /// `ERASE SUBJECT DATA` and [reason] is required (verified
  /// subject-request reference); refusals verbatim.
  Future<Result<AdminErasureRequest>> createAdminErasureRequest({
    required String kind,
    String? subjectUserId,
    String? workspaceId,
    required String confirmation,
    required String reason,
  });

  /// `POST /api/v1/admin/erasure-requests/{id}/execute` (same
  /// gates + step-up). Destructive and irreversible. [force]
  /// executes before cooling-off elapses and requires [reason];
  /// the server still refuses shared-workspace owners and
  /// non-pending requests verbatim.
  Future<Result<AdminErasureRequest>> executeAdminErasureRequest(
    String id, {
    bool force = false,
    String? reason,
  });

  /// `POST /api/v1/admin/erasure-requests/{id}/reject` (same
  /// gates + step-up). Only pending requests can be rejected.
  Future<Result<AdminErasureRequest>> rejectAdminErasureRequest(String id);

  /// `GET /api/v1/admin/dead-letter` (`usage.view` + platform
  /// admin server-side). Unavailable sources are named
  /// by the server and never reported as zero.
  Future<Result<DeadLetterSummary>> deadLetter();

  /// `GET /api/v1/admin/usage` (`usage.view` + platform admin
  /// server-side). Aggregates only; unmeasured
  /// dimensions are named by the server, never zero.
  Future<Result<PlatformUsage>> platformUsage({int days = 30});

  /// `GET /api/v1/observability/summary` (`observability.view`
  /// + platform workspace server-side). SLO windows, error
  /// budget, RED rows, gauges, alert history. Live-only.
  Future<Result<ObservabilitySummary>> observabilitySummary();

  /// `POST /api/v1/auth/step-up` with password or TOTP code.
  Future<Result<void>> stepUp({String? password, String? code});
}
