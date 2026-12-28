import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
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
  Future<Result<List<JsonRecord>>> team();
  Future<Result<Page<JsonRecord>>> auditLogs({int limit = 50, int offset = 0});
  Future<Result<JsonMap>> aiEngineStatus();
  Future<Result<Page<Booking>>> adminBookings({
    String? status,
    int limit = 50,
    int offset = 0,
  });
  // --- Booking administration (wave 35) ---------------------------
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

  Future<Result<Page<JsonRecord>>> adminInvoices({
    int limit = 50,
    int offset = 0,
  });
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
}
