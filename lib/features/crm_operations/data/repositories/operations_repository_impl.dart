import 'dart:convert';

import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/models/operations_models.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/checkout_catalog_refunds.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/repositories/operations_repository.dart';

final class OperationsRepositoryImpl implements OperationsRepository {
  const OperationsRepositoryImpl(this._remote);
  final OperationsRemoteDataSource _remote;

  @override
  Future<Result<Page<ApprovalItem>>> approvalQueue({
    String? kind,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.approvalQueue(kind, limit, offset);
    return result.fold((json) => Ok(OperationsModels.approvals(json)), Err.new);
  }

  @override
  Future<Result<ApprovalReview>> approvalReview(String kind, String id) async {
    final result = await _remote.approvalReview(kind, id);
    return result.fold((json) => Ok(OperationsModels.review(json)), Err.new);
  }

  @override
  Future<Result<List<ApprovalEvent>>> approvalHistory(
    String kind,
    String id,
  ) async {
    final result = await _remote.approvalHistory(kind, id);
    return result.fold((json) => Ok(OperationsModels.history(json)), Err.new);
  }

  @override
  Future<Result<ApprovalReview>> approve(
    String kind,
    String id, {
    String? note,
  }) async {
    final result = await _remote.approve(kind, id, note?.trim());
    return result.fold((json) => Ok(OperationsModels.review(json)), Err.new);
  }

  @override
  Future<Result<ApprovalReview>> reject(
    String kind,
    String id, {
    String? note,
  }) async {
    final result = await _remote.reject(kind, id, note?.trim());
    return result.fold((json) => Ok(OperationsModels.review(json)), Err.new);
  }

  @override
  Future<Result<ApprovalQueueDecision>> queueApprove(
    String kind,
    String id, {
    String? reviewNote,
  }) async {
    final result = await _remote.queueApprove(kind, id, reviewNote?.trim());
    return result.fold(
      (json) => Ok(OperationsModels.approvalQueueDecision(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ApprovalQueueDecision>> queueReject(
    String kind,
    String id, {
    String? reviewNote,
  }) async {
    final result = await _remote.queueReject(kind, id, reviewNote?.trim());
    return result.fold(
      (json) => Ok(OperationsModels.approvalQueueDecision(json)),
      Err.new,
    );
  }

  JsonMap _bulkBody(List<ApprovalRef> items, String? note) => {
    'items': [
      for (final item in items) {'kind': item.kind, 'id': item.id},
    ],
    if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
  };

  @override
  Future<Result<BulkApprovalResult>> bulkApprove(
    List<ApprovalRef> items, {
    String? note,
  }) async {
    final result = await _remote.bulkApprove(_bulkBody(items, note));
    return result.fold(
      (json) => Ok(OperationsModels.bulkResult(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BulkApprovalResult>> bulkReject(
    List<ApprovalRef> items, {
    String? note,
  }) async {
    final result = await _remote.bulkReject(_bulkBody(items, note));
    return result.fold(
      (json) => Ok(OperationsModels.bulkResult(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ApprovalReview>> editMessageDraft(
    String id, {
    required String body,
    String? subject,
  }) async {
    final result = await _remote.editMessageDraft(id, {
      'body': body,
      if (subject != null && subject.trim().isNotEmpty)
        'subject': subject.trim(),
    });
    return result.fold((json) => Ok(OperationsModels.review(json)), Err.new);
  }

  @override
  Future<Result<ProposalEditResult>> editProposalDraft(
    String id, {
    required String title,
    required JsonMap content,
    required String pricingNote,
  }) async {
    final result = await _remote.editProposalDraft(id, {
      'title': title.trim(),
      'content': content,
      'pricing_note': pricingNote.trim(),
    });
    return result.fold(
      (json) => Ok(OperationsModels.proposalEdit(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ApprovalAging>> approvalAging() async {
    final result = await _remote.approvalAging();
    return result.fold((json) => Ok(OperationsModels.aging(json)), Err.new);
  }

  @override
  Future<Result<Page<CrmTask>>> tasks({
    bool onlyOpen = true,
    int limit = 100,
    int offset = 0,
  }) async {
    final result = await _remote.tasks(onlyOpen, limit, offset);
    return result.fold((json) => Ok(OperationsModels.tasks(json)), Err.new);
  }

  @override
  Future<Result<CrmTask>> createTask({
    required String title,
    required DateTime dueAt,
    String? notes,
    String? leadId,
  }) async {
    final result = await _remote.createTask({
      'title': title.trim(),
      'due_at': dueAt.toUtc().toIso8601String(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
    });
    return result.fold((json) => Ok(OperationsModels.task(json)), Err.new);
  }

  @override
  Future<Result<void>> completeTask(String id) async {
    final result = await _remote.completeTask(id);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<CrmTask>> taskDetail(String id) async {
    final result = await _remote.taskDetail(id);
    return result.fold((json) => Ok(OperationsModels.task(json)), Err.new);
  }

  @override
  Future<Result<CrmTask>> updateTask(String id, JsonMap body) async {
    final result = await _remote.updateTask(id, body);
    return result.fold((json) => Ok(OperationsModels.task(json)), Err.new);
  }

  @override
  Future<Result<TrashItem>> deleteTask(String id) async {
    final result = await _remote.deleteTask(id);
    return result.fold((json) => Ok(OperationsModels.trashItem(json)), Err.new);
  }

  @override
  Future<Result<TrashPage>> trash({
    String? entityType,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.trash(entityType, limit, offset);
    return result.fold((json) => Ok(OperationsModels.trash(json)), Err.new);
  }

  @override
  Future<Result<JsonRecord>> restoreTrashItem(TrashItem item) async {
    final result = switch (item.entityType) {
      TrashEntityType.lead => await _remote.restoreLead(item.id),
      TrashEntityType.account => await _remote.restoreAccount(item.id),
      TrashEntityType.contact => await _remote.restoreContact(item.id),
      TrashEntityType.task => await _remote.restoreTask(item.id),
      _ => null,
    };
    if (result == null) {
      // Unknown server entity type: never guess an endpoint.
      return Err(
        ValidationFailure(
          'This trash item type (${item.entityType}) cannot be '
          'restored from the app.',
        ),
      );
    }
    return result.fold((json) => Ok(JsonRecord(json)), Err.new);
  }

  @override
  Future<Result<List<JsonRecord>>> team() async {
    final result = await _remote.team();
    return result.fold((json) => Ok(OperationsModels.team(json)), Err.new);
  }

  @override
  Future<Result<LegalEvidence>> userEvidence(String userId) async {
    final result = await _remote.userEvidence(userId);
    return result.fold(
      (json) => Ok(
        LegalEvidence(
          userId: json.str('user_id') ?? userId,
          acceptances: json
              .nestedList('acceptances')
              .map(JsonRecord.new)
              .toList(growable: false),
          events: json
              .nestedList('events')
              .map(JsonRecord.new)
              .toList(growable: false),
          marketingEvents: json
              .nestedList('marketing_events')
              .map(JsonRecord.new)
              .toList(growable: false),
        ),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<Page<JsonRecord>>> auditLogs({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.auditLogs(limit, offset);
    return result.fold((json) => Ok(OperationsModels.records(json)), Err.new);
  }

  @override
  Future<Result<JsonMap>> aiEngineStatus() => _remote.aiEngineStatus();

  @override
  Future<Result<Page<Booking>>> adminBookings({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.adminBookings(status, limit, offset);
    return result.fold((json) => Ok(OperationsModels.bookings(json)), Err.new);
  }

  @override
  Future<Result<BookingSettings>> bookingSettings() async {
    final result = await _remote.bookingSettings();
    return result.fold(
      (json) => Ok(OperationsModels.bookingSettings(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BookingSettings>> saveBookingSettings(
    BookingSettings settings,
  ) async {
    final result = await _remote.putBookingSettings(settings.toPayload());
    return result.fold(
      (json) => Ok(OperationsModels.bookingSettings(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Booking>> confirmBooking(String id) async {
    final result = await _remote.confirmBooking(id);
    return result.fold((json) => Ok(OperationsModels.booking(json)), Err.new);
  }

  @override
  Future<Result<Booking>> declineBooking(String id) async {
    final result = await _remote.declineBooking(id);
    return result.fold((json) => Ok(OperationsModels.booking(json)), Err.new);
  }

  @override
  Future<Result<Booking>> cancelAdminBooking(
    String id, {
    String? reason,
  }) async {
    final trimmed = reason?.trim();
    final result = await _remote.cancelAdminBooking(id, {
      'reason': (trimmed == null || trimmed.isEmpty) ? null : trimmed,
    });
    return result.fold((json) => Ok(OperationsModels.booking(json)), Err.new);
  }

  @override
  Future<Result<Booking>> rescheduleAdminBooking(
    String id,
    DateTime slotStart,
  ) async {
    final result = await _remote.rescheduleAdminBooking(id, {
      'slot_start': slotStart.toUtc().toIso8601String(),
    });
    return result.fold((json) => Ok(OperationsModels.booking(json)), Err.new);
  }

  @override
  Future<Result<Booking>> completeBooking(String id) async {
    final result = await _remote.completeBooking(id);
    return result.fold((json) => Ok(OperationsModels.booking(json)), Err.new);
  }

  @override
  Future<Result<Booking>> noShowBooking(String id) async {
    final result = await _remote.noShowBooking(id);
    return result.fold((json) => Ok(OperationsModels.booking(json)), Err.new);
  }

  @override
  Future<Result<BookingStats>> bookingStats() async {
    final result = await _remote.bookingStats();
    return result.fold(
      (json) => Ok(OperationsModels.bookingStats(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<BookingHost>>> bookingHosts() async {
    final result = await _remote.bookingHosts();
    return result.fold(
      (raw) => Ok(OperationsModels.bookingHosts(raw)),
      Err.new,
    );
  }

  @override
  Future<Result<BookingHost>> createBookingHost(BookingHost host) async {
    final result = await _remote.createBookingHost(host.toPayload());
    return result.fold(
      (json) => Ok(OperationsModels.bookingHost(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BookingHost>> updateBookingHost(BookingHost host) async {
    final result = await _remote.updateBookingHost(host.id, host.toPayload());
    return result.fold(
      (json) => Ok(OperationsModels.bookingHost(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<BookingEventType>>> bookingEventTypes() async {
    final result = await _remote.bookingEventTypes();
    return result.fold(
      (raw) => Ok(OperationsModels.bookingEventTypes(raw)),
      Err.new,
    );
  }

  @override
  Future<Result<BookingEventType>> createBookingEventType(
    BookingEventType eventType,
  ) async {
    final result = await _remote.createBookingEventType(eventType.toPayload());
    return result.fold(
      (json) => Ok(OperationsModels.bookingEventType(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BookingEventType>> updateBookingEventType(
    BookingEventType eventType,
  ) async {
    final result = await _remote.updateBookingEventType(
      eventType.id,
      eventType.toPayload(),
    );
    return result.fold(
      (json) => Ok(OperationsModels.bookingEventType(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BookingFeedToken>> rotateBookingHostFeedToken(
    String hostId,
  ) async {
    final result = await _remote.rotateBookingHostFeedToken(hostId);
    return result.fold(
      (json) => Ok(OperationsModels.bookingFeedToken(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BookingHostSyncResult>> syncBookingHost(String hostId) async {
    final result = await _remote.syncBookingHost(hostId);
    return result.fold(
      (json) => Ok(OperationsModels.bookingHostSyncResult(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<BookingBusyBlock>>> bookingBusyBlocks(
    String hostId,
  ) async {
    final result = await _remote.bookingBusyBlocks(hostId);
    return result.fold(
      (raw) => Ok(OperationsModels.bookingBusyBlocks(raw)),
      Err.new,
    );
  }

  @override
  Future<Result<BookingBusyBlock>> createBookingBusyBlock(
    String hostId, {
    required DateTime startsAt,
    required DateTime endsAt,
    String? summary,
  }) async {
    final trimmed = summary?.trim();
    final result = await _remote.createBookingBusyBlock(hostId, {
      'starts_at': startsAt.toUtc().toIso8601String(),
      'ends_at': endsAt.toUtc().toIso8601String(),
      'summary': (trimmed == null || trimmed.isEmpty) ? null : trimmed,
    });
    return result.fold(
      (json) => Ok(OperationsModels.bookingBusyBlock(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> deleteBookingBusyBlock(String hostId, String blockId) =>
      _remote.deleteBookingBusyBlock(hostId, blockId);

  @override
  Future<Result<Page<BookingWaitlistEntry>>> bookingWaitlist({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.bookingWaitlist(status, limit, offset);
    return result.fold(
      (json) => Ok(OperationsModels.bookingWaitlist(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<AdminInvoice>>> adminInvoices({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.adminInvoices(limit, offset);
    return result.fold((json) {
      final page = OperationsModels.records(json);
      return Ok(
        Page(
          items: page.items.map(AdminInvoice.new).toList(growable: false),
          total: page.total,
          limit: page.limit,
          offset: page.offset,
        ),
      );
    }, Err.new);
  }

  /// Exact InvoiceInput keys. Optional strings are explicit nulls
  /// (clears the field server-side); provider ids round-trip
  /// verbatim so an edit never unlinks checkout.
  JsonMap _invoiceBody(InvoiceInput input) {
    String? clean(String? value) =>
        (value == null || value.trim().isEmpty) ? null : value.trim();
    return {
      'number': clean(input.number),
      'customer_name': input.customerName.trim(),
      'customer_email': clean(input.customerEmail),
      'customer_company': clean(input.customerCompany),
      'customer_address': clean(input.customerAddress),
      'discount_percent': input.discountPercent,
      'tax_percent': input.taxPercent,
      'due_date': clean(input.dueDate),
      'notes': clean(input.notes),
      'paddle_price_id': input.paddlePriceId,
      'moonpay_paylink_id': input.moonpayPaylinkId,
      'moonpay_paylink_url': input.moonpayPaylinkUrl,
      'items': [
        for (final item in input.items)
          {
            'description': item.description.trim(),
            'quantity': item.quantity,
            'unit_amount_minor': item.unitAmountMinor,
            'service_code': clean(item.serviceCode),
          },
      ],
    };
  }

  Result<AdminInvoice> _invoice(Result<JsonMap> result) =>
      result.fold((json) => Ok(AdminInvoice(JsonRecord(json))), Err.new);

  @override
  Future<Result<AdminInvoice>> adminInvoice(String id) async =>
      _invoice(await _remote.adminInvoice(id));

  @override
  Future<Result<AdminInvoice>> createAdminInvoice(InvoiceInput input) async =>
      _invoice(await _remote.createAdminInvoice(_invoiceBody(input)));

  @override
  Future<Result<AdminInvoice>> replaceAdminInvoice(
    String id,
    InvoiceInput input,
  ) async =>
      _invoice(await _remote.replaceAdminInvoice(id, _invoiceBody(input)));

  @override
  Future<Result<AdminInvoice>> patchAdminInvoice(
    String id,
    InvoiceInput input,
  ) async => _invoice(await _remote.patchAdminInvoice(id, _invoiceBody(input)));

  @override
  Future<Result<void>> deleteAdminInvoice(String id) async {
    final result = await _remote.deleteAdminInvoice(id);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<String>> printAdminInvoice(String id) async {
    final result = await _remote.printAdminInvoice(id);
    return result.fold((bytes) => Ok(utf8.decode(bytes)), Err.new);
  }

  @override
  Future<Result<InvoiceSendResult>> sendAdminInvoice(String id) async {
    final result = await _remote.sendAdminInvoice(id);
    return result.fold((json) => Ok(InvoiceSendResult(json)), Err.new);
  }

  @override
  Future<Result<AdminInvoice>> setAdminInvoiceStatus(
    String id,
    String status,
  ) async =>
      _invoice(await _remote.setAdminInvoiceStatus(id, {'status': status}));

  @override
  Future<Result<Page<AdminPayment>>> adminPayments({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.adminPayments(
      status,
      leadId,
      accountId,
      limit,
      offset,
    );
    return result.fold(
      (json) => Ok(OperationsModels.adminPayments(json)),
      Err.new,
    );
  }

  @override
  Future<Result<AdminPayment>> recordAdminPayment(PaymentInput input) async {
    String? clean(String? value) =>
        (value == null || value.trim().isEmpty) ? null : value.trim();
    // Null optionals are omitted so server defaults apply.
    final result = await _remote.recordAdminPayment({
      'contract_id': input.contractId,
      'amount_usd': input.amountUsd,
      if (clean(input.opportunityId) != null)
        'opportunity_id': clean(input.opportunityId),
      if (input.status != null) 'status': input.status,
      if (input.paidAt != null)
        'paid_at': input.paidAt!.toUtc().toIso8601String(),
      if (clean(input.method) != null) 'method': clean(input.method),
      if (clean(input.reference) != null) 'reference': clean(input.reference),
      if (clean(input.notes) != null) 'notes': clean(input.notes),
    });
    return result.fold(
      (json) => Ok(OperationsModels.adminPayment(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<AdminContract>>> adminContracts({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.adminContracts(status, limit, offset);
    return result.fold(
      (json) => Ok(OperationsModels.adminContracts(json)),
      Err.new,
    );
  }

  JsonMap _contractBody(ContractInput input, {required bool create}) {
    String? clean(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();
    return {
      if (clean(input.title) != null) 'title': clean(input.title),
      if (input.contractValueUsd != null)
        'contract_value_usd': input.contractValueUsd,
      if (input.status != null) 'status': input.status,
      if (input.pricingModel != null) 'pricing_model': input.pricingModel,
      if (clean(input.serviceCode) != null)
        'service_code': clean(input.serviceCode),
      if (clean(input.startsOn) != null) 'starts_on': clean(input.startsOn),
      if (clean(input.endsOn) != null) 'ends_on': clean(input.endsOn),
      if (clean(input.notes) != null) 'notes': clean(input.notes),
      // Link ids exist only on CreateContractRequest, not patch.
      if (create && clean(input.opportunityId) != null)
        'opportunity_id': clean(input.opportunityId),
      if (create && clean(input.proposalId) != null)
        'proposal_id': clean(input.proposalId),
      if (create && clean(input.leadId) != null) 'lead_id': clean(input.leadId),
      if (create && clean(input.accountId) != null)
        'account_id': clean(input.accountId),
    };
  }

  @override
  Future<Result<AdminContract>> createAdminContract(ContractInput input) async {
    final result = await _remote.createAdminContract(
      _contractBody(input, create: true),
    );
    return result.fold(
      (json) => Ok(OperationsModels.adminContract(json)),
      Err.new,
    );
  }

  @override
  Future<Result<AdminContract>> patchAdminContract(
    String id,
    ContractInput input,
  ) async {
    final result = await _remote.patchAdminContract(
      id,
      _contractBody(input, create: false),
    );
    return result.fold(
      (json) => Ok(OperationsModels.adminContract(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<AdminConversation>>> conversations({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.conversations(
      status,
      leadId,
      accountId,
      limit,
      offset,
    );
    return result.fold(
      (json) => Ok(OperationsModels.conversations(json)),
      Err.new,
    );
  }

  @override
  Future<Result<AdminConversation>> createConversation(
    ConversationInput input,
  ) async {
    String? clean(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();
    final result = await _remote.createConversation({
      if (input.channel != null) 'channel': input.channel,
      if (clean(input.subject) != null) 'subject': clean(input.subject),
      if (clean(input.leadId) != null) 'lead_id': clean(input.leadId),
      if (clean(input.accountId) != null) 'account_id': clean(input.accountId),
      if (clean(input.contactId) != null) 'contact_id': clean(input.contactId),
      if (clean(input.opportunityId) != null)
        'opportunity_id': clean(input.opportunityId),
    });
    return result.fold(
      (json) => Ok(OperationsModels.conversation(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<ConversationMessage>>> conversationMessages(
    String conversationId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.conversationMessages(
      conversationId,
      limit,
      offset,
    );
    return result.fold(
      (json) => Ok(OperationsModels.conversationMessages(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ConversationMessage>> recordConversationMessage(
    String conversationId,
    MessageInput input,
  ) async {
    String? clean(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();
    // Record-only: this stores the message; nothing is sent.
    final result = await _remote.recordConversationMessage(conversationId, {
      if (input.direction != null) 'direction': input.direction,
      if (clean(input.body) != null) 'body': clean(input.body),
      if (input.channel != null) 'channel': input.channel,
      if (clean(input.subject) != null) 'subject': clean(input.subject),
      if (input.status != null) 'status': input.status,
    });
    return result.fold(
      (json) => Ok(OperationsModels.conversationMessage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<AdminMeeting>>> meetings({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.meetings(
      status,
      leadId,
      accountId,
      limit,
      offset,
    );
    return result.fold((json) => Ok(OperationsModels.meetings(json)), Err.new);
  }

  JsonMap _meetingBody(MeetingInput input, {required bool create}) {
    String? clean(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();
    // Null optionals are omitted so server defaults apply on
    // create and patch changes only provided fields.
    // Record-only: no invitation is sent either way.
    return {
      if (clean(input.title) != null) 'title': clean(input.title),
      if (input.startsAt != null)
        'starts_at': input.startsAt!.toUtc().toIso8601String(),
      if (input.endsAt != null)
        'ends_at': input.endsAt!.toUtc().toIso8601String(),
      if (input.status != null) 'status': input.status,
      if (clean(input.location) != null) 'location': clean(input.location),
      if (clean(input.notes) != null) 'notes': clean(input.notes),
      // Link ids exist only on CreateMeetingRequest, not patch.
      if (create && clean(input.leadId) != null) 'lead_id': clean(input.leadId),
      if (create && clean(input.accountId) != null)
        'account_id': clean(input.accountId),
      if (create && clean(input.contactId) != null)
        'contact_id': clean(input.contactId),
      if (create && clean(input.opportunityId) != null)
        'opportunity_id': clean(input.opportunityId),
    };
  }

  @override
  Future<Result<AdminMeeting>> createMeeting(MeetingInput input) async {
    final result = await _remote.createMeeting(
      _meetingBody(input, create: true),
    );
    return result.fold((json) => Ok(OperationsModels.meeting(json)), Err.new);
  }

  @override
  Future<Result<AdminMeeting>> patchMeeting(
    String id,
    MeetingInput input,
  ) async {
    final result = await _remote.patchMeeting(
      id,
      _meetingBody(input, create: false),
    );
    return result.fold((json) => Ok(OperationsModels.meeting(json)), Err.new);
  }

  @override
  Future<Result<Page<AdminProposal>>> proposals({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.proposals(
      status,
      leadId,
      accountId,
      limit,
      offset,
    );
    return result.fold((json) => Ok(OperationsModels.proposals(json)), Err.new);
  }

  JsonMap _proposalBody(ProposalInput input, {required bool create}) {
    String? clean(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();
    // Null optionals are omitted: amount_usd stays out until
    // agreed, patch changes only provided fields.
    // Record-only: nothing is sent either way.
    return {
      if (clean(input.title) != null) 'title': clean(input.title),
      if (clean(input.serviceCode) != null)
        'service_code': clean(input.serviceCode),
      if (input.amountUsd != null) 'amount_usd': input.amountUsd,
      if (input.status != null) 'status': input.status,
      if (clean(input.validUntil) != null)
        'valid_until': clean(input.validUntil),
      if (clean(input.notes) != null) 'notes': clean(input.notes),
      // Link ids exist only on CreateProposalRequest, not patch.
      if (create && clean(input.opportunityId) != null)
        'opportunity_id': clean(input.opportunityId),
      if (create && clean(input.leadId) != null) 'lead_id': clean(input.leadId),
      if (create && clean(input.accountId) != null)
        'account_id': clean(input.accountId),
    };
  }

  @override
  Future<Result<AdminProposal>> createProposal(ProposalInput input) async {
    final result = await _remote.createProposal(
      _proposalBody(input, create: true),
    );
    return result.fold((json) => Ok(OperationsModels.proposal(json)), Err.new);
  }

  @override
  Future<Result<AdminProposal>> patchProposal(
    String id,
    ProposalInput input,
  ) async {
    final result = await _remote.patchProposal(
      id,
      _proposalBody(input, create: false),
    );
    return result.fold((json) => Ok(OperationsModels.proposal(json)), Err.new);
  }

  @override
  Future<Result<CheckoutLedger>> checkoutLedger({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.checkoutLedger(limit, offset);
    return result.fold(
      (json) => Ok(OperationsModels.checkoutLedger(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<UnreconciledEvent>>> unreconciledEvents({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.unreconciledEvents(limit, offset);
    return result.fold(
      (json) => Ok(OperationsModels.unreconciledEvents(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ReprocessResult>> reprocessUnreconciled(
    String provider,
    String eventId,
  ) async {
    final result = await _remote.reprocessUnreconciled(provider, eventId);
    return result.fold(
      (json) => Ok(OperationsModels.reprocessResult(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CatalogSyncStatus>> catalogSyncStatus() async {
    final result = await _remote.catalogSyncStatus();
    return result.fold(
      (json) => Ok(OperationsModels.catalogSyncStatus(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CatalogSyncRunResult>> syncCatalog(
    CatalogSyncInput input,
  ) async {
    final result = await _remote.syncCatalog({
      'provider': input.provider,
      'dry_run': input.dryRun,
      if (input.catalogKey != null && input.catalogKey!.isNotEmpty)
        'catalog_key': input.catalogKey,
    });
    return result.fold(
      (json) => Ok(OperationsModels.catalogSyncRun(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<RefundExecution>>> refundExecutions() async {
    final result = await _remote.refundExecutions();
    return result.fold(
      (json) => Ok(OperationsModels.refundExecutions(json)),
      Err.new,
    );
  }

  @override
  Future<Result<RefundExecutionResult>> executeRefund(
    RefundExecutionInput input,
  ) async {
    final result = await _remote.executeRefund({
      'order_id': input.orderId,
      if (input.amountMinor != null) 'amount_minor': input.amountMinor,
      'reason': input.reason,
      'idempotency_key': input.idempotencyKey,
    });
    return result.fold(
      (json) => Ok(OperationsModels.refundExecution(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BillingNoticeDispatchOutcome>> dispatchBillingNotices() async {
    final result = await _remote.dispatchBillingNotices();
    return result.fold(
      (json) => Ok(OperationsModels.billingNoticeDispatch(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<JsonRecord>>> pricingAdmin({
    int limit = 100,
    int offset = 0,
  }) async {
    final result = await _remote.pricingAdmin(limit, offset);
    return result.fold((json) => Ok(OperationsModels.records(json)), Err.new);
  }

  @override
  Future<Result<List<TeamInvitation>>> invitations() async {
    final result = await _remote.invitations();
    return result.fold(
      (json) => Ok(OperationsModels.invitations(json)),
      Err.new,
    );
  }

  @override
  Future<Result<TeamInvitation>> invite({
    required String email,
    String? roleId,
  }) async {
    final result = await _remote.invite({
      'email': email.trim(),
      if (roleId != null && roleId.isNotEmpty) 'role_id': roleId,
    });
    return result.fold(
      (json) => Ok(OperationsModels.invitation(json)),
      Err.new,
    );
  }

  @override
  Future<Result<TeamMember>> addTeamMember({
    required String email,
    required String displayName,
    String? temporaryPassword,
    String? roleId,
  }) async {
    final result = await _remote.createTeamMember({
      'email': email.trim(),
      'display_name': displayName.trim(),
      if (temporaryPassword != null && temporaryPassword.isNotEmpty)
        'password': temporaryPassword,
      if (roleId != null && roleId.isNotEmpty) 'role_id': roleId,
    });
    return result.fold(
      (json) => Ok(OperationsModels.teamMember(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> revokeInvitation(String id) async {
    final result = await _remote.revokeInvitation(id);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<TeamMember>> changeMemberRole(
    String userId, {
    required String roleId,
  }) async {
    final result = await _remote.patchTeamMember(userId, {'role_id': roleId});
    return result.fold(
      (json) => Ok(OperationsModels.teamMember(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> removeMember(String userId) async {
    final result = await _remote.removeTeamMember(userId);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<List<WorkspaceRole>>> roles() async {
    final result = await _remote.roles();
    return result.fold((json) => Ok(OperationsModels.roles(json)), Err.new);
  }

  JsonMap _roleBody(
    String displayName,
    String? description,
    List<RoleGrant> permissions,
  ) => {
    'display_name': displayName.trim(),
    // Explicit null clears the description on PATCH (documented).
    'description': (description == null || description.trim().isEmpty)
        ? null
        : description.trim(),
    'permissions': [
      for (final grant in permissions) {'key': grant.key, 'scope': grant.scope},
    ],
  };

  @override
  Future<Result<WorkspaceRole>> createRole({
    required String displayName,
    String? description,
    required List<RoleGrant> permissions,
  }) async {
    final result = await _remote.createRole(
      _roleBody(displayName, description, permissions),
    );
    return result.fold((json) => Ok(OperationsModels.role(json)), Err.new);
  }

  @override
  Future<Result<WorkspaceRole>> updateRole(
    String id, {
    required String displayName,
    String? description,
    required List<RoleGrant> permissions,
  }) async {
    final result = await _remote.patchRole(
      id,
      _roleBody(displayName, description, permissions),
    );
    return result.fold((json) => Ok(OperationsModels.role(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteRole(String id) async {
    final result = await _remote.deleteRole(id);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<List<PermissionCatalogItem>>> permissionCatalog() async {
    final result = await _remote.permissionCatalog();
    return result.fold(
      (json) => Ok(OperationsModels.permissionCatalog(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<JsonRecord>>> pricingTiers({
    int limit = 500,
    int offset = 0,
  }) async {
    final result = await _remote.pricingTiers(limit, offset);
    return result.fold((json) => Ok(OperationsModels.records(json)), Err.new);
  }

  @override
  Future<Result<JsonRecord>> updatePricingTier(
    String id, {
    required int priceUsd,
    required bool isActive,
    String? paddlePriceId,
    String? moonpayPaylinkId,
    String? moonpayPaylinkUrl,
  }) async {
    // Provider ids round-trip verbatim: the PATCH replaces them, so
    // omitting an existing id would unlink checkout for this tier.
    final result = await _remote.patchPricingTier(id, {
      'price_usd': priceUsd,
      'is_active': isActive,
      'paddle_price_id': paddlePriceId,
      'moonpay_paylink_id': moonpayPaylinkId,
      'moonpay_paylink_url': moonpayPaylinkUrl,
    });
    return result.fold((json) => Ok(JsonRecord(json)), Err.new);
  }

  @override
  Future<Result<Page<JsonRecord>>> pricingAddons({
    int limit = 100,
    int offset = 0,
  }) async {
    final result = await _remote.pricingAddons(limit, offset);
    return result.fold((json) => Ok(OperationsModels.records(json)), Err.new);
  }

  @override
  Future<Result<JsonRecord>> updatePricingAddon(
    String key, {
    required int pricePercent,
    required int minPriceUsd,
    required bool isActive,
  }) async {
    final result = await _remote.patchPricingAddon(key, {
      'price_percent': pricePercent,
      'min_price_usd': minPriceUsd,
      'is_active': isActive,
    });
    return result.fold((json) => Ok(JsonRecord(json)), Err.new);
  }

  JsonMap _priceBody(ServicePriceInput input) => {
    if (input.serviceCode != null) 'service_code': input.serviceCode,
    'base_price_usd': input.basePriceUsd,
    'discount_percent': input.discountPercent,
    'billing_period': input.billingPeriod,
    'price_type': input.priceType,
    'is_active': input.isActive,
    'sort_order': input.sortOrder,
    'paddle_price_id': input.paddlePriceId,
    'moonpay_paylink_id': input.moonpayPaylinkId,
    'moonpay_paylink_url': input.moonpayPaylinkUrl,
    'notes': input.notes,
  };

  @override
  Future<Result<JsonRecord>> createServicePrice(ServicePriceInput input) async {
    final result = await _remote.createServicePrice(_priceBody(input));
    return result.fold((json) => Ok(JsonRecord(json)), Err.new);
  }

  @override
  Future<Result<JsonRecord>> updateServicePrice(
    String id,
    ServicePriceInput input,
  ) async {
    final result = await _remote.patchServicePrice(id, _priceBody(input));
    return result.fold((json) => Ok(JsonRecord(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteServicePrice(String id) async {
    final result = await _remote.deleteServicePrice(id);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<JsonRecord>> servicePrice(String id) async {
    final result = await _remote.servicePrice(id);
    return result.fold((json) => Ok(JsonRecord(json)), Err.new);
  }

  @override
  Future<Result<JsonRecord>> replaceServicePrice(
    String id,
    ServicePriceInput input,
  ) async {
    final result = await _remote.replaceServicePrice(id, _priceBody(input));
    return result.fold((json) => Ok(JsonRecord(json)), Err.new);
  }

  @override
  Future<Result<List<PricingConfigEntry>>> pricingConfig() async {
    final result = await _remote.pricingConfig();
    return result.fold(
      (json) => Ok(OperationsModels.pricingConfig(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<PricingRange>>> pricingRanges() async {
    final result = await _remote.pricingRanges();
    return result.fold(
      (json) => Ok(OperationsModels.pricingRanges(json)),
      Err.new,
    );
  }

  @override
  Future<Result<PricingRange>> createPricingRange({
    required String serviceCode,
    required int minUsd,
    required int maxUsd,
    String? notes,
  }) async {
    final result = await _remote.createPricingRange({
      'service_code': serviceCode,
      'min_usd': minUsd,
      'max_usd': maxUsd,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    });
    return result.fold(
      (json) => Ok(OperationsModels.pricingRange(json)),
      Err.new,
    );
  }

  @override
  Future<Result<PricingRange>> setPricingRangeActive(
    String id, {
    required bool isActive,
  }) async {
    final result = await _remote.patchPricingRange(id, {'is_active': isActive});
    return result.fold(
      (json) => Ok(OperationsModels.pricingRange(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> deletePricingRange(String id) async {
    final result = await _remote.deletePricingRange(id);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<PricingRange>> pricingRange(String id) async {
    final result = await _remote.pricingRange(id);
    return result.fold(
      (json) => Ok(OperationsModels.pricingRange(json)),
      Err.new,
    );
  }

  @override
  Future<Result<PricingRange>> replacePricingRange(
    String id, {
    required int minUsd,
    required int maxUsd,
    String? notes,
    required bool isActive,
  }) async {
    // Full replacement: exactly the UpdatePricingRangeRequest
    // fields, notes explicit (null clears) — service_code is
    // immutable server-side and never sent.
    final result = await _remote.replacePricingRange(id, {
      'min_usd': minUsd,
      'max_usd': maxUsd,
      'notes': (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
      'is_active': isActive,
    });
    return result.fold(
      (json) => Ok(OperationsModels.pricingRange(json)),
      Err.new,
    );
  }

  @override
  Future<Result<PricingCheckResult>> checkPricingText(String text) async {
    final result = await _remote.checkPricingText({'text': text});
    return result.fold(
      (json) => Ok(OperationsModels.pricingCheck(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<CatalogService>>> servicesCatalog() async {
    final result = await _remote.servicesCatalog();
    return result.fold(
      (json) => Ok(OperationsModels.servicesCatalog(json)),
      Err.new,
    );
  }

  @override
  Future<Result<MailOutboxPage>> mailOutbox({
    String? status,
    int limit = 30,
    int offset = 0,
  }) async {
    final result = await _remote.mailOutbox(status, limit, offset);
    return result.fold(
      (json) => Ok(OperationsModels.mailOutbox(json)),
      Err.new,
    );
  }

  @override
  Future<Result<MailDispatchResult>> dispatchMail() async {
    final result = await _remote.dispatchMail();
    return result.fold(
      (json) => Ok(OperationsModels.mailDispatch(json)),
      Err.new,
    );
  }

  @override
  Future<Result<MailOutboxItem>> retryMail(String id) async {
    final result = await _remote.retryMail(id);
    return result.fold((json) => Ok(OperationsModels.mailItem(json)), Err.new);
  }

  @override
  Future<Result<List<AdminErasureRequest>>> adminErasureRequests() async {
    final result = await _remote.adminErasureRequests();
    return result.fold(
      (json) => Ok(OperationsModels.adminErasureRequests(json)),
      Err.new,
    );
  }

  @override
  Future<Result<AdminErasureRequest>> createAdminErasureRequest({
    required String kind,
    String? subjectUserId,
    String? workspaceId,
    required String confirmation,
    required String reason,
  }) async {
    final result = await _remote.createAdminErasureRequest({
      'kind': kind,
      if (subjectUserId != null && subjectUserId.isNotEmpty)
        'subject_user_id': subjectUserId,
      if (workspaceId != null && workspaceId.isNotEmpty)
        'workspace_id': workspaceId,
      'confirmation': confirmation,
      'reason': reason,
    });
    return result.fold(
      (json) => Ok(OperationsModels.adminErasureRequest(json)),
      Err.new,
    );
  }

  @override
  Future<Result<AdminErasureRequest>> executeAdminErasureRequest(
    String id, {
    bool force = false,
    String? reason,
  }) async {
    final result = await _remote.executeAdminErasureRequest(id, {
      'force': force,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    return result.fold(
      (json) => Ok(OperationsModels.adminErasureRequest(json)),
      Err.new,
    );
  }

  @override
  Future<Result<AdminErasureRequest>> rejectAdminErasureRequest(
    String id,
  ) async {
    final result = await _remote.rejectAdminErasureRequest(id);
    return result.fold(
      (json) => Ok(OperationsModels.adminErasureRequest(json)),
      Err.new,
    );
  }

  @override
  Future<Result<DeadLetterSummary>> deadLetter() async {
    final result = await _remote.deadLetter();
    return result.fold(
      (json) => Ok(OperationsModels.deadLetter(json)),
      Err.new,
    );
  }

  @override
  Future<Result<PlatformUsage>> platformUsage({int days = 30}) async {
    final result = await _remote.platformUsage(days: days);
    return result.fold(
      (json) => Ok(OperationsModels.platformUsage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ObservabilitySummary>> observabilitySummary() async {
    final result = await _remote.observabilitySummary();
    return result.fold(
      (json) => Ok(OperationsModels.observabilitySummary(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    final result = await _remote.stepUp({
      if (password != null && password.isNotEmpty) 'password': password,
      if (code != null && code.isNotEmpty) 'code': code,
    });
    return result.fold((_) => const Ok(null), Err.new);
  }
}
