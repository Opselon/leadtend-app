import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class OperationsRemoteDataSource {
  const OperationsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> approvalQueue(String? kind, int limit, int offset) =>
      _api.getMap(
        '/api/v1/approval-queue',
        query: {
          if (kind != null && kind.isNotEmpty) 'kind': kind,
          'limit': limit,
          'offset': offset,
        },
      );

  Future<Result<JsonMap>> approvalReview(String kind, String id) =>
      _api.getMap('/api/v1/approval-center/$kind/$id');

  Future<Result<JsonMap>> approvalHistory(String kind, String id) =>
      _api.getMap('/api/v1/approval-center/$kind/$id/history');

  // Approval-center decisions take {note} (ApprovalDecisionNoteRequest)
  // and return the full review payload. Approval never sends anything.
  Future<Result<JsonMap>> approve(String kind, String id, String? note) =>
      _api.postMap(
        '/api/v1/approval-center/$kind/$id/approve',
        body: {if (note != null && note.isNotEmpty) 'note': note},
      );

  Future<Result<JsonMap>> reject(String kind, String id, String? note) =>
      _api.postMap(
        '/api/v1/approval-center/$kind/$id/reject',
        body: {if (note != null && note.isNotEmpty) 'note': note},
      );

  // Queue quick decisions take {review_note?}
  // (ApprovalDecisionRequest) — not {note} like approval-center
  // — and return {kind,id,status,sent:false}. Never sends.
  Future<Result<JsonMap>> queueApprove(
    String kind,
    String id,
    String? reviewNote,
  ) => _api.postMap(
    '/api/v1/approval-queue/$kind/$id/approve',
    body: {
      if (reviewNote != null && reviewNote.isNotEmpty)
        'review_note': reviewNote,
    },
  );

  Future<Result<JsonMap>> queueReject(
    String kind,
    String id,
    String? reviewNote,
  ) => _api.postMap(
    '/api/v1/approval-queue/$kind/$id/reject',
    body: {
      if (reviewNote != null && reviewNote.isNotEmpty)
        'review_note': reviewNote,
    },
  );

  Future<Result<JsonMap>> bulkApprove(JsonMap body) =>
      _api.postMap('/api/v1/approval-center/bulk-approve', body: body);

  Future<Result<JsonMap>> bulkReject(JsonMap body) =>
      _api.postMap('/api/v1/approval-center/bulk-reject', body: body);

  Future<Result<JsonMap>> editMessageDraft(String id, JsonMap body) =>
      _api.patchMap('/api/v1/approval-center/message_draft/$id', body: body);

  Future<Result<JsonMap>> editProposalDraft(String id, JsonMap body) =>
      _api.patchMap('/api/v1/approval-center/proposal_draft/$id', body: body);

  Future<Result<JsonMap>> approvalAging() =>
      _api.getMap('/api/v1/analytics/approval-aging');

  Future<Result<JsonMap>> tasks(bool onlyOpen, int limit, int offset) =>
      _api.getMap(
        '/api/v1/tasks',
        query: {'only_open': onlyOpen, 'limit': limit, 'offset': offset},
      );

  Future<Result<JsonMap>> createTask(JsonMap body) =>
      _api.postMap('/api/v1/tasks', body: body);

  Future<Result<JsonMap>> completeTask(String id) =>
      _api.postMap('/api/v1/tasks/$id/complete');

  Future<Result<JsonMap>> taskDetail(String id) =>
      _api.getMap('/api/v1/tasks/$id');

  Future<Result<JsonMap>> updateTask(String id, JsonMap body) =>
      _api.patchMap('/api/v1/tasks/$id', body: body);

  Future<Result<JsonMap>> deleteTask(String id) =>
      _api.deleteMap('/api/v1/tasks/$id');

  Future<Result<JsonMap>> trash(String? entityType, int limit, int offset) =>
      _api.getMap(
        '/api/v1/trash',
        query: {
          if (entityType != null && entityType.isNotEmpty)
            'entity_type': entityType,
          'limit': limit,
          'offset': offset,
        },
      );

  Future<Result<JsonMap>> restoreTask(String id) =>
      _api.postMap('/api/v1/tasks/$id/restore');

  Future<Result<JsonMap>> restoreLead(String id) =>
      _api.postMap('/api/v1/leads/$id/restore');

  Future<Result<JsonMap>> restoreAccount(String id) =>
      _api.postMap('/api/v1/accounts/$id/restore');

  Future<Result<JsonMap>> restoreContact(String id) =>
      _api.postMap('/api/v1/contacts/$id/restore');

  Future<Result<JsonMap>> team() => _api.getMap('/api/v1/team');

  /// Legal evidence for one user (legal.consent.view in the guard,
  /// platform-admin additionally in the handler; audited read).
  Future<Result<JsonMap>> userEvidence(String userId) =>
      _api.getMap('/api/v1/admin/users/$userId/evidence');

  Future<Result<JsonMap>> auditLogs(int limit, int offset) => _api.getMap(
    '/api/v1/audit-logs',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> aiEngineStatus() =>
      _api.getMap('/api/v1/ai-engine/status');

  Future<Result<JsonMap>> adminBookings(
    String? status,
    int limit,
    int offset,
  ) => _api.getMap(
    '/api/v1/bookings',
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      'limit': limit,
      'offset': offset,
    },
  );

  // Booking administration. Guard keys verified against the
  // backend rbac_guard route table: settings GET bookings.view, PUT
  // bookings.manage (plus platform-admin server-side), transitions
  // bookings.manage. Confirm/decline take no body; cancel takes
  // {reason?}; reschedule takes {slot_start} and the slot must be one
  // the server currently offers.
  Future<Result<JsonMap>> bookingSettings() =>
      _api.getMap('/api/v1/bookings/settings');

  Future<Result<JsonMap>> putBookingSettings(JsonMap body) =>
      _api.putMap('/api/v1/bookings/settings', body: body);

  Future<Result<JsonMap>> confirmBooking(String id) =>
      _api.postMap('/api/v1/bookings/$id/confirm');

  Future<Result<JsonMap>> declineBooking(String id) =>
      _api.postMap('/api/v1/bookings/$id/decline');

  Future<Result<JsonMap>> cancelAdminBooking(String id, JsonMap body) =>
      _api.postMap('/api/v1/bookings/$id/cancel', body: body);

  Future<Result<JsonMap>> rescheduleAdminBooking(String id, JsonMap body) =>
      _api.postMap('/api/v1/bookings/$id/reschedule', body: body);

  // Booking catalog depth. Guard keys verified against
  // rbac_guard.rs + handlers: reads bookings.view (+ platform
  // workspace), catalog writes bookings.manage (+ platform-admin),
  // complete/no-show bookings.manage (+ platform workspace, only
  // from confirmed). Hosts/event-types/busy-blocks list responses
  // are bare JSON arrays; waitlist/stats are flat objects.
  Future<Result<JsonMap>> completeBooking(String id) =>
      _api.postMap('/api/v1/bookings/$id/complete');

  Future<Result<JsonMap>> noShowBooking(String id) =>
      _api.postMap('/api/v1/bookings/$id/no-show');

  Future<Result<JsonMap>> bookingStats() =>
      _api.getMap('/api/v1/bookings/stats');

  Future<Result<Object?>> bookingHosts() =>
      _api.getRaw('/api/v1/bookings/hosts');

  Future<Result<JsonMap>> createBookingHost(JsonMap body) =>
      _api.postMap('/api/v1/bookings/hosts', body: body);

  Future<Result<JsonMap>> updateBookingHost(String id, JsonMap body) =>
      _api.putMap('/api/v1/bookings/hosts/$id', body: body);

  Future<Result<Object?>> bookingEventTypes() =>
      _api.getRaw('/api/v1/bookings/event-types');

  Future<Result<JsonMap>> createBookingEventType(JsonMap body) =>
      _api.postMap('/api/v1/bookings/event-types', body: body);

  Future<Result<JsonMap>> updateBookingEventType(String id, JsonMap body) =>
      _api.putMap('/api/v1/bookings/event-types/$id', body: body);

  Future<Result<JsonMap>> rotateBookingHostFeedToken(String hostId) =>
      _api.postMap('/api/v1/bookings/hosts/$hostId/feed-token');

  /// Host calendar sync: no request body.
  /// `not_configured`/`failed` arrive as HTTP 200 results.
  Future<Result<JsonMap>> syncBookingHost(String hostId) =>
      _api.postMap('/api/v1/bookings/hosts/$hostId/sync');

  Future<Result<Object?>> bookingBusyBlocks(String hostId) =>
      _api.getRaw('/api/v1/bookings/hosts/$hostId/busy-blocks');

  Future<Result<JsonMap>> createBookingBusyBlock(String hostId, JsonMap body) =>
      _api.postMap('/api/v1/bookings/hosts/$hostId/busy-blocks', body: body);

  Future<Result<void>> deleteBookingBusyBlock(String hostId, String blockId) =>
      _api.deleteVoid('/api/v1/bookings/hosts/$hostId/busy-blocks/$blockId');

  Future<Result<JsonMap>> bookingWaitlist(
    String? status,
    int limit,
    int offset,
  ) => _api.getMap(
    '/api/v1/bookings/waitlist',
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<Result<JsonMap>> adminInvoices(int limit, int offset) => _api.getMap(
    '/api/v1/invoices',
    query: {'limit': limit, 'offset': offset},
  );

  // Staff invoice lifecycle. Guard keys verified against
  // rbac_guard.rs: reads payments.view, writes payments.manage.
  Future<Result<JsonMap>> adminInvoice(String id) =>
      _api.getMap('/api/v1/invoices/$id');

  Future<Result<JsonMap>> createAdminInvoice(JsonMap body) =>
      _api.postMap('/api/v1/invoices', body: body);

  Future<Result<JsonMap>> replaceAdminInvoice(String id, JsonMap body) =>
      _api.putMap('/api/v1/invoices/$id', body: body);

  Future<Result<JsonMap>> patchAdminInvoice(String id, JsonMap body) =>
      _api.patchMap('/api/v1/invoices/$id', body: body);

  Future<Result<void>> deleteAdminInvoice(String id) =>
      _api.deleteVoid('/api/v1/invoices/$id');

  /// Print is `text/html; charset=utf-8`, fetched as bytes so the
  /// session cookie and the verbatim error envelope both apply.
  Future<Result<List<int>>> printAdminInvoice(String id) =>
      _api.getBytes('/api/v1/invoices/$id/print', accept: 'text/html');

  Future<Result<JsonMap>> sendAdminInvoice(String id) =>
      _api.postMap('/api/v1/invoices/$id/send');

  Future<Result<JsonMap>> setAdminInvoiceStatus(String id, JsonMap body) =>
      _api.postMap('/api/v1/invoices/$id/status', body: body);

  // Staff payments. Guard keys verified against
  // rbac_guard.rs + payments.rs: recorded reads payments.view,
  // record payments.manage; checkout/unreconciled reads
  // payments.view, reprocess payments.manage — all three also
  // platform-admin server-side. Contracts list contracts.view.
  Future<Result<JsonMap>> adminPayments(
    String? status,
    String? leadId,
    String? accountId,
    int limit,
    int offset,
  ) => _api.getMap(
    '/api/v1/payments',
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
      if (accountId != null && accountId.isNotEmpty) 'account_id': accountId,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<Result<JsonMap>> recordAdminPayment(JsonMap body) =>
      _api.postMap('/api/v1/payments', body: body);

  Future<Result<JsonMap>> adminContracts(
    String? status,
    int limit,
    int offset,
  ) => _api.getMap(
    '/api/v1/contracts',
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      'limit': limit,
      'offset': offset,
    },
  );

  // Staff contracts: list contracts.view (above),
  // create/patch contracts.manage (catalog.rs verified).
  Future<Result<JsonMap>> createAdminContract(JsonMap body) =>
      _api.postMap('/api/v1/contracts', body: body);

  Future<Result<JsonMap>> patchAdminContract(String id, JsonMap body) =>
      _api.patchMap('/api/v1/contracts/$id', body: body);

  // Staff conversations: GETs conversations.view,
  // POSTs conversations.manage (rbac_guard verified).
  // Record-only: messages are stored, never sent.
  Future<Result<JsonMap>> conversations(
    String? status,
    String? leadId,
    String? accountId,
    int limit,
    int offset,
  ) => _api.getMap(
    '/api/v1/conversations',
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
      if (accountId != null && accountId.isNotEmpty) 'account_id': accountId,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<Result<JsonMap>> createConversation(JsonMap body) =>
      _api.postMap('/api/v1/conversations', body: body);

  Future<Result<JsonMap>> conversationMessages(
    String conversationId,
    int limit,
    int offset,
  ) => _api.getMap(
    '/api/v1/conversations/$conversationId/messages',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> recordConversationMessage(
    String conversationId,
    JsonMap body,
  ) => _api.postMap(
    '/api/v1/conversations/$conversationId/messages',
    body: body,
  );

  // Staff meetings: GET meetings.view, POST/PATCH
  // meetings.manage (rbac_guard verified). Record-only:
  // creating/patching sends no invitation.
  Future<Result<JsonMap>> meetings(
    String? status,
    String? leadId,
    String? accountId,
    int limit,
    int offset,
  ) => _api.getMap(
    '/api/v1/meetings',
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
      if (accountId != null && accountId.isNotEmpty) 'account_id': accountId,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<Result<JsonMap>> createMeeting(JsonMap body) =>
      _api.postMap('/api/v1/meetings', body: body);

  Future<Result<JsonMap>> patchMeeting(String id, JsonMap body) =>
      _api.patchMap('/api/v1/meetings/$id', body: body);

  // Staff proposals: GET proposals.view, POST
  // proposals.create, PATCH proposals.update (rbac_guard
  // verified). Record-only: nothing is sent.
  Future<Result<JsonMap>> proposals(
    String? status,
    String? leadId,
    String? accountId,
    int limit,
    int offset,
  ) => _api.getMap(
    '/api/v1/proposals',
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
      if (accountId != null && accountId.isNotEmpty) 'account_id': accountId,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<Result<JsonMap>> createProposal(JsonMap body) =>
      _api.postMap('/api/v1/proposals', body: body);

  Future<Result<JsonMap>> patchProposal(String id, JsonMap body) =>
      _api.patchMap('/api/v1/proposals/$id', body: body);

  Future<Result<JsonMap>> checkoutLedger(int limit, int offset) => _api.getMap(
    '/api/v1/payments/checkout',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> unreconciledEvents(int limit, int offset) =>
      _api.getMap(
        '/api/v1/payments/checkout/unreconciled',
        query: {'limit': limit, 'offset': offset},
      );

  Future<Result<JsonMap>> reprocessUnreconciled(
    String provider,
    String eventId,
  ) => _api.postMap(
    '/api/v1/payments/checkout/unreconciled/$provider/$eventId/reprocess',
  );

  // Checkout catalog sync + refund executions: reads
  // payments.view, writes payments.manage — all four also
  // platform-admin server-side, writes fresh step-up gated.
  Future<Result<JsonMap>> catalogSyncStatus() =>
      _api.getMap('/api/v1/payments/checkout/catalog-sync');

  Future<Result<JsonMap>> syncCatalog(JsonMap body) =>
      _api.postMap('/api/v1/payments/checkout/catalog-sync', body: body);

  Future<Result<JsonMap>> refundExecutions() =>
      _api.getMap('/api/v1/payments/checkout/refunds');

  Future<Result<JsonMap>> executeRefund(JsonMap body) =>
      _api.postMap('/api/v1/payments/checkout/refunds', body: body);

  // Billing-notice dispatch: payments.manage + platform admin
  // + fresh step-up, deliberately no request body.
  Future<Result<JsonMap>> dispatchBillingNotices() =>
      _api.postMap('/api/v1/payments/checkout/notices/dispatch');

  Future<Result<JsonMap>> pricingAdmin(int limit, int offset) => _api.getMap(
    '/api/v1/service-prices',
    query: {'limit': limit, 'offset': offset},
  );

  // Team & roles (issue #12). Guard keys verified against the backend
  // rbac_guard route table: team.view/team.manage, roles.view/manage.
  Future<Result<JsonMap>> invitations() =>
      _api.getMap('/api/v1/team/invitations');

  Future<Result<JsonMap>> invite(JsonMap body) =>
      _api.postMap('/api/v1/team/invitations', body: body);

  // Direct provisioning (team.manage + fresh step-up): creates a
  // new account when the email is unknown (temporary password
  // required then), or adds an existing account (owner/admin
  // only server-side; password ignored then).
  Future<Result<JsonMap>> createTeamMember(JsonMap body) =>
      _api.postMap('/api/v1/team', body: body);

  Future<Result<void>> revokeInvitation(String id) =>
      _api.deleteVoid('/api/v1/team/invitations/$id');

  Future<Result<JsonMap>> patchTeamMember(String userId, JsonMap body) =>
      _api.patchMap('/api/v1/team/$userId', body: body);

  Future<Result<void>> removeTeamMember(String userId) =>
      _api.deleteVoid('/api/v1/team/$userId');

  Future<Result<JsonMap>> roles() => _api.getMap('/api/v1/roles');

  Future<Result<JsonMap>> createRole(JsonMap body) =>
      _api.postMap('/api/v1/roles', body: body);

  Future<Result<JsonMap>> patchRole(String id, JsonMap body) =>
      _api.patchMap('/api/v1/roles/$id', body: body);

  Future<Result<void>> deleteRole(String id) =>
      _api.deleteVoid('/api/v1/roles/$id');

  /// Authenticated-only catalog; fetched only when the role editor opens.
  Future<Result<JsonMap>> permissionCatalog() =>
      _api.getMap('/api/v1/permissions/catalog');

  // Pricing admin (issue #12): pricing.view reads, pricing.manage
  // writes; the server additionally requires the platform workspace /
  // platform admin, and its error envelope is shown verbatim.
  Future<Result<JsonMap>> pricingTiers(int limit, int offset) => _api.getMap(
    '/api/v1/pricing-tiers',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> patchPricingTier(String id, JsonMap body) =>
      _api.patchMap('/api/v1/pricing-tiers/$id', body: body);

  Future<Result<JsonMap>> pricingAddons(int limit, int offset) => _api.getMap(
    '/api/v1/pricing-addons',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> patchPricingAddon(String key, JsonMap body) =>
      _api.patchMap('/api/v1/pricing-addons/$key', body: body);

  Future<Result<JsonMap>> createServicePrice(JsonMap body) =>
      _api.postMap('/api/v1/service-prices', body: body);

  Future<Result<JsonMap>> patchServicePrice(String id, JsonMap body) =>
      _api.patchMap('/api/v1/service-prices/$id', body: body);

  Future<Result<void>> deleteServicePrice(String id) =>
      _api.deleteVoid('/api/v1/service-prices/$id');

  /// One service price, fresh (`GET /api/v1/service-prices/{id}`,
  /// pricing.view + platform workspace server-side). Live-only.
  Future<Result<JsonMap>> servicePrice(String id) =>
      _api.getMap('/api/v1/service-prices/${Uri.encodeComponent(id)}');

  /// Full replacement (`PUT /api/v1/service-prices/{id}`,
  /// pricing.manage + platform admin + fresh step-up). The
  /// service code is immutable server-side; submitted orders
  /// keep their snapshot.
  Future<Result<JsonMap>> replaceServicePrice(String id, JsonMap body) => _api
      .putMap('/api/v1/service-prices/${Uri.encodeComponent(id)}', body: body);

  Future<Result<JsonMap>> pricingConfig() =>
      _api.getMap('/api/v1/pricing-config');

  Future<Result<JsonMap>> pricingRanges() =>
      _api.getMap('/api/v1/pricing-ranges');

  Future<Result<JsonMap>> createPricingRange(JsonMap body) =>
      _api.postMap('/api/v1/pricing-ranges', body: body);

  Future<Result<JsonMap>> patchPricingRange(String id, JsonMap body) =>
      _api.patchMap('/api/v1/pricing-ranges/$id', body: body);

  Future<Result<void>> deletePricingRange(String id) =>
      _api.deleteVoid('/api/v1/pricing-ranges/$id');

  /// One approved range, fresh (`GET /api/v1/pricing-ranges/{id}`,
  /// pricing.view). Live-only.
  Future<Result<JsonMap>> pricingRange(String id) =>
      _api.getMap('/api/v1/pricing-ranges/${Uri.encodeComponent(id)}');

  /// Full replacement + re-approval
  /// (`PUT /api/v1/pricing-ranges/{id}`, pricing.manage + fresh
  /// step-up); 409 when another active range exists for the
  /// service. `service_code` is immutable and absent.
  Future<Result<JsonMap>> replacePricingRange(String id, JsonMap body) => _api
      .putMap('/api/v1/pricing-ranges/${Uri.encodeComponent(id)}', body: body);

  //: quote guardrail check (pricing.view in rbac_guard;
  // the handler itself adds no further permission) and the
  // marketed-services catalog (services.view). The check never
  // sends or stores the text — it only reports violations.
  Future<Result<JsonMap>> checkPricingText(JsonMap body) =>
      _api.postMap('/api/v1/pricing-config/check', body: body);

  Future<Result<JsonMap>> servicesCatalog() => _api.getMap('/api/v1/services');

  // Mail delivery ledger. Guard keys verified against
  // rbac_guard.rs: GET mail.view, dispatch/retry mail.manage;
  // handler additionally requires the platform workspace and
  // middleware a fresh step-up for both mutations. Responses
  // are flat (verified in mail_delivery.rs, no envelope).
  Future<Result<JsonMap>> mailOutbox(String? status, int limit, int offset) =>
      _api.getMap(
        '/api/v1/mail-outbox',
        query: {
          if (status != null && status.isNotEmpty) 'status': status,
          'limit': limit,
          'offset': offset,
        },
      );

  Future<Result<JsonMap>> dispatchMail() =>
      _api.postMap('/api/v1/mail-outbox/dispatch');

  Future<Result<JsonMap>> retryMail(String id) =>
      _api.postMap('/api/v1/mail-outbox/$id/retry');

  // Platform-admin erasure + dead-letter. Guard keys
  // verified against rbac_guard.rs: erasure data.erasure.admin,
  // dead-letter usage.view; handlers additionally require
  // platform admin and middleware a fresh step-up for every
  // erasure mutation (reads never step up).
  Future<Result<JsonMap>> adminErasureRequests() =>
      _api.getMap('/api/v1/admin/erasure-requests');

  Future<Result<JsonMap>> createAdminErasureRequest(JsonMap body) =>
      _api.postMap('/api/v1/admin/erasure-requests', body: body);

  Future<Result<JsonMap>> executeAdminErasureRequest(String id, JsonMap body) =>
      _api.postMap(
        '/api/v1/admin/erasure-requests/${Uri.encodeComponent(id)}/execute',
        body: body,
      );

  Future<Result<JsonMap>> rejectAdminErasureRequest(String id) => _api.postMap(
    '/api/v1/admin/erasure-requests/${Uri.encodeComponent(id)}/reject',
  );

  Future<Result<JsonMap>> deadLetter() =>
      _api.getMap('/api/v1/admin/dead-letter');

  /// Platform usage totals (usage.view + platform admin
  /// server-side). Window 1..=366 days.
  Future<Result<JsonMap>> platformUsage({required int days}) =>
      _api.getMap('/api/v1/admin/usage', query: {'days': days});

  /// Observability summary: SLO windows, error budget, RED rows,
  /// gauges and alert history (`observability.view` + platform
  /// workspace server-side). Live-only, never cached.
  Future<Result<JsonMap>> observabilitySummary() =>
      _api.getMap('/api/v1/observability/summary');

  /// Step-up re-authentication (ADR 0041): password OR TOTP
  /// code; refreshes the session's step-up window server-side.
  Future<Result<JsonMap>> stepUp(JsonMap body) =>
      _api.postMap('/api/v1/auth/step-up', body: body);
}
