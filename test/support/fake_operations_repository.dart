// Test-only fake. Fixtures live in tests only; the app itself renders
// real API data or honest empty states, never invented records.
import 'dart:async';

import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/checkout_catalog_refunds.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/repositories/operations_repository.dart';

ApprovalItem approvalItem({
  required String kind,
  required String id,
  String businessName = 'Example Business',
  String? title,
  String excerpt = 'Draft excerpt awaiting review.',
  String status = 'awaiting_approval',
  String? origin,
  int? version,
  DateTime? createdAt,
}) => ApprovalItem(
  JsonRecord({
    'kind': kind,
    'id': id,
    'lead_id': 'lead-$id',
    'business_name': businessName,
    'title': title,
    'excerpt': excerpt,
    'status': status,
    'origin': origin,
    'version': version,
    'generation_source': 'template',
    'created_at':
        (createdAt ?? DateTime.now().subtract(const Duration(hours: 5)))
            .toUtc()
            .toIso8601String(),
  }),
);

ApprovalReview approvalReviewFixture({
  required String kind,
  required String id,
  String businessName = 'Example Business',
  String status = 'awaiting_approval',
  String? title = 'Draft subject',
  String body = 'Hello, this is the full draft body awaiting review.',
  JsonMap? content,
  String? pricingNote,
  int version = 1,
}) => ApprovalReview(
  JsonRecord({
    'kind': kind,
    'id': id,
    'lead_id': 'lead-$id',
    'business_name': businessName,
    'status': status,
    'version': version,
    'title': title,
    'body': body,
    'channel': kind == ApprovalKind.messageDraft ? 'email' : null,
    'origin': kind == ApprovalKind.messageDraft ? 'outreach' : null,
    'generation_source': 'template',
    'pricing_note': pricingNote,
    'content': content,
    'history': const [],
    'sent': false,
    'created_at': DateTime.now()
        .subtract(const Duration(days: 2))
        .toUtc()
        .toIso8601String(),
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  }),
);

final class FakeOperationsRepository implements OperationsRepository {
  Result<ObservabilitySummary>? observabilityResult;
  int observabilityCalls = 0;

  @override
  Future<Result<ObservabilitySummary>> observabilitySummary() async {
    observabilityCalls++;
    final result = observabilityResult;
    if (result == null) throw UnimplementedError();
    return result;
  }

  FakeOperationsRepository({
    List<ApprovalItem>? items,
    Map<ApprovalRef, ApprovalReview>? reviews,
    Map<ApprovalRef, List<ApprovalEvent>>? histories,
  }) : items = [...?items],
       reviews = {...?reviews},
       histories = {...?histories};

  final List<ApprovalItem> items;
  final Map<ApprovalRef, ApprovalReview> reviews;
  final Map<ApprovalRef, List<ApprovalEvent>> histories;

  /// Caps each queue page so pagination can be exercised in tests.
  int fakePageSize = 50;
  Failure? queueFailure;
  Failure? editFailure;
  Set<String> bulkFailIds = {};
  ApprovalAging aging = const ApprovalAging({
    'awaiting_message_drafts': 2,
    'awaiting_proposal_drafts': 1,
    'under_1_day': 1,
    'days_1_to_3': 1,
    'days_3_to_7': 1,
    'over_7_days': 0,
    'median_waiting_hours': 30.0,
    'oldest_waiting_hours': 96.0,
  });

  int queueCalls = 0;
  final List<(String, String, String?)> decisions = [];
  final List<(bool, List<ApprovalRef>, String?)> bulkDecisions = [];
  final List<(String, String, String?)> messageEdits = [];
  final List<(String, String, JsonMap, String)> proposalEdits = [];

  @override
  Future<Result<Page<ApprovalItem>>> approvalQueue({
    String? kind,
    int limit = 50,
    int offset = 0,
  }) async {
    queueCalls++;
    if (queueFailure != null) return Err(queueFailure!);
    final filtered = [
      for (final item in items)
        if (kind == null || item.kind == kind) item,
    ];
    final effectiveLimit = limit < fakePageSize ? limit : fakePageSize;
    final page = filtered.skip(offset).take(effectiveLimit).toList();
    return Ok(
      Page(
        items: page,
        total: filtered.length,
        limit: effectiveLimit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<ApprovalReview>> approvalReview(String kind, String id) async {
    final review = reviews[ApprovalRef(kind, id)];
    if (review == null) return const Err(NotFoundFailure('Item not found'));
    return Ok(review);
  }

  @override
  Future<Result<List<ApprovalEvent>>> approvalHistory(
    String kind,
    String id,
  ) async => Ok(histories[ApprovalRef(kind, id)] ?? const []);

  @override
  Future<Result<ApprovalReview>> approve(
    String kind,
    String id, {
    String? note,
  }) async => _decide(kind, id, note, 'approved');

  @override
  Future<Result<ApprovalReview>> reject(
    String kind,
    String id, {
    String? note,
  }) async => _decide(kind, id, note, 'rejected');

  Result<ApprovalReview> _decide(
    String kind,
    String id,
    String? note,
    String status,
  ) {
    decisions.add((kind, id, note));
    items.removeWhere((item) => item.kind == kind && item.id == id);
    final existing = reviews[ApprovalRef(kind, id)];
    final review = approvalReviewFixture(
      kind: kind,
      id: id,
      businessName: existing?.businessName ?? 'Example Business',
      status: status,
      title: existing?.title,
      body: existing?.body ?? '',
      content: existing?.content.fields,
      pricingNote: existing?.pricingNote,
      version: existing?.version ?? 1,
    );
    reviews[ApprovalRef(kind, id)] = review;
    return Ok(review);
  }

  final List<(bool, String, String, String?)> queueDecisions = [];
  Failure? queueDecisionFailure;

  @override
  Future<Result<ApprovalQueueDecision>> queueApprove(
    String kind,
    String id, {
    String? reviewNote,
  }) async => _queueDecide(true, kind, id, reviewNote);

  @override
  Future<Result<ApprovalQueueDecision>> queueReject(
    String kind,
    String id, {
    String? reviewNote,
  }) async => _queueDecide(false, kind, id, reviewNote);

  Result<ApprovalQueueDecision> _queueDecide(
    bool approve,
    String kind,
    String id,
    String? reviewNote,
  ) {
    queueDecisions.add((approve, kind, id, reviewNote));
    if (queueDecisionFailure != null) return Err(queueDecisionFailure!);
    items.removeWhere((item) => item.kind == kind && item.id == id);
    return Ok(
      ApprovalQueueDecision(
        kind: kind,
        id: id,
        status: approve ? 'approved' : 'rejected',
        sent: false,
      ),
    );
  }

  @override
  Future<Result<BulkApprovalResult>> bulkApprove(
    List<ApprovalRef> refs, {
    String? note,
  }) async => _bulk(refs, note, approve: true);

  @override
  Future<Result<BulkApprovalResult>> bulkReject(
    List<ApprovalRef> refs, {
    String? note,
  }) async => _bulk(refs, note, approve: false);

  Result<BulkApprovalResult> _bulk(
    List<ApprovalRef> refs,
    String? note, {
    required bool approve,
  }) {
    bulkDecisions.add((approve, refs, note));
    final results = <JsonMap>[];
    var succeeded = 0;
    for (final ref in refs) {
      if (bulkFailIds.contains(ref.id)) {
        results.add({
          'kind': ref.kind,
          'id': ref.id,
          'ok': false,
          'status': null,
          'error': 'Item already decided',
        });
      } else {
        succeeded++;
        items.removeWhere((item) => item.kind == ref.kind && item.id == ref.id);
        results.add({
          'kind': ref.kind,
          'id': ref.id,
          'ok': true,
          'status': approve ? 'approved' : 'rejected',
          'error': null,
        });
      }
    }
    return Ok(
      BulkApprovalResult({
        'results': results,
        'succeeded': succeeded,
        'failed': refs.length - succeeded,
        'sent': false,
      }),
    );
  }

  @override
  Future<Result<ApprovalReview>> editMessageDraft(
    String id, {
    required String body,
    String? subject,
  }) async {
    messageEdits.add((id, body, subject));
    if (editFailure != null) return Err(editFailure!);
    final existing = reviews[ApprovalRef(ApprovalKind.messageDraft, id)];
    final review = approvalReviewFixture(
      kind: ApprovalKind.messageDraft,
      id: id,
      businessName: existing?.businessName ?? 'Example Business',
      title: subject ?? existing?.title,
      body: body,
    );
    reviews[ApprovalRef(ApprovalKind.messageDraft, id)] = review;
    return Ok(review);
  }

  @override
  Future<Result<ProposalEditResult>> editProposalDraft(
    String id, {
    required String title,
    required JsonMap content,
    required String pricingNote,
  }) async {
    proposalEdits.add((id, title, content, pricingNote));
    if (editFailure != null) return Err(editFailure!);
    final existing = reviews[ApprovalRef(ApprovalKind.proposalDraft, id)];
    final newId = '$id-v${(existing?.version ?? 1) + 1}';
    final review = approvalReviewFixture(
      kind: ApprovalKind.proposalDraft,
      id: newId,
      businessName: existing?.businessName ?? 'Example Business',
      status: 'draft',
      title: title,
      body: existing?.body ?? '',
      content: content,
      pricingNote: pricingNote,
      version: (existing?.version ?? 1) + 1,
    );
    reviews[ApprovalRef(ApprovalKind.proposalDraft, newId)] = review;
    return Ok(
      ProposalEditResult(
        JsonRecord({'id': newId, 'version': review.version, 'status': 'draft'}),
      ),
    );
  }

  @override
  Future<Result<ApprovalAging>> approvalAging() async => Ok(aging);

  // --- Tasks + trash (fixtures) ---------------------------
  List<CrmTask> taskItems = [];
  List<TrashItem> trashItems = [];
  int trashRestoreWindowDays = 30;
  Failure? taskDetailFailure;
  Failure? trashFailure;
  Failure? restoreFailure;
  int taskDetailCalls = 0;
  int trashCalls = 0;
  final List<(String, JsonMap)> taskUpdates = [];
  final List<String> taskDeletes = [];
  final List<TrashItem> trashRestores = [];

  @override
  Future<Result<Page<CrmTask>>> tasks({
    bool onlyOpen = true,
    int limit = 100,
    int offset = 0,
  }) async {
    final filtered = [
      for (final task in taskItems)
        if (!onlyOpen || task.isOpen) task,
    ];
    return Ok(
      Page(
        items: filtered.skip(offset).take(limit).toList(),
        total: filtered.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<CrmTask>> taskDetail(String id) async {
    taskDetailCalls++;
    if (taskDetailFailure != null) return Err(taskDetailFailure!);
    for (final task in taskItems) {
      if (task.id == id) return Ok(task);
    }
    return const Err(NotFoundFailure('Task not found'));
  }

  @override
  Future<Result<CrmTask>> updateTask(String id, JsonMap body) async {
    taskUpdates.add((id, body));
    final index = taskItems.indexWhere((task) => task.id == id);
    if (index < 0) return const Err(NotFoundFailure('Task not found'));
    final fields = {...taskItems[index].fields};
    if (body['title'] is String) fields['title'] = body['title'];
    if (body.containsKey('notes')) fields['notes'] = body['notes'];
    if (body['due_at'] is String) fields['due_at'] = body['due_at'];
    if (body['completed'] == true) {
      fields['completed_at'] = DateTime.now().toUtc().toIso8601String();
    } else if (body['completed'] == false) {
      fields['completed_at'] = null;
    }
    final updated = CrmTask(JsonRecord(fields));
    taskItems[index] = updated;
    return Ok(updated);
  }

  @override
  Future<Result<TrashItem>> deleteTask(String id) async {
    taskDeletes.add(id);
    final index = taskItems.indexWhere((task) => task.id == id);
    if (index < 0) return const Err(NotFoundFailure('Task not found'));
    final task = taskItems.removeAt(index);
    final item = TrashItem(
      JsonRecord({
        'entity_type': TrashEntityType.task,
        'id': task.id,
        'label': task.title,
        'deleted_at': DateTime.now().toUtc().toIso8601String(),
        'restore_until': DateTime.now()
            .add(Duration(days: trashRestoreWindowDays))
            .toUtc()
            .toIso8601String(),
        'version': (task.version ?? 1) + 1,
      }),
    );
    trashItems = [item, ...trashItems];
    return Ok(item);
  }

  @override
  Future<Result<TrashPage>> trash({
    String? entityType,
    int limit = 50,
    int offset = 0,
  }) async {
    trashCalls++;
    if (trashFailure != null) return Err(trashFailure!);
    final filtered = [
      for (final item in trashItems)
        if (entityType == null || item.entityType == entityType) item,
    ];
    final effectiveLimit = limit < fakePageSize ? limit : fakePageSize;
    return Ok(
      TrashPage(
        items: filtered.skip(offset).take(effectiveLimit).toList(),
        total: filtered.length,
        limit: effectiveLimit,
        offset: offset,
        restoreWindowDays: trashRestoreWindowDays,
      ),
    );
  }

  @override
  Future<Result<JsonRecord>> restoreTrashItem(TrashItem item) async {
    trashRestores.add(item);
    if (restoreFailure != null) return Err(restoreFailure!);
    trashItems = [
      for (final entry in trashItems)
        if (!(entry.id == item.id && entry.entityType == item.entityType))
          entry,
    ];
    return Ok(JsonRecord({'id': item.id}));
  }

  @override
  Future<Result<CrmTask>> createTask({
    required String title,
    required DateTime dueAt,
    String? notes,
    String? leadId,
  }) async => const Err(ValidationFailure('not used in approval tests'));

  @override
  Future<Result<void>> completeTask(String id) async => const Ok(null);

  @override
  Future<Result<List<JsonRecord>>> team() async {
    teamCalls++;
    return Ok(teamMembers);
  }

  int userEvidenceCalls = 0;
  LegalEvidence evidence = const LegalEvidence(userId: '');

  @override
  Future<Result<LegalEvidence>> userEvidence(String userId) async {
    userEvidenceCalls++;
    return Ok(evidence);
  }

  @override
  Future<Result<Page<JsonRecord>>> auditLogs({
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<JsonMap>> aiEngineStatus() async => const Ok({});

  @override
  Future<Result<Page<Booking>>> adminBookings({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    adminBookingsCalls++;
    return Ok(
      Page(
        items: bookingItems,
        total: bookingItems.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  List<Booking> bookingItems = [];
  BookingSettings bookingSettingsValue = const BookingSettings(
    configured: false,
    enabled: true,
    slotMinutes: 30,
    bufferMinutes: 0,
    leadTimeHours: 24,
    horizonDays: 30,
    holdMinutes: 15,
  );
  int bookingSettingsCalls = 0;
  int adminBookingsCalls = 0;
  final List<BookingSettings> savedBookingSettings = [];
  final List<String> bookingTransitions = [];
  final List<(String, String?)> bookingCancels = [];
  final List<(String, DateTime)> bookingReschedules = [];
  Failure? bookingActionFailure;

  Booking _transitioned(String id, String status) {
    bookingTransitions.add('$status:$id');
    if (bookingActionFailure != null) throw bookingActionFailure!;
    final index = bookingItems.indexWhere((b) => b.id == id);
    final old = bookingItems[index];
    final next = Booking(JsonRecord({...old.fields, 'status': status}));
    bookingItems[index] = next;
    return next;
  }

  @override
  Future<Result<BookingSettings>> bookingSettings() async {
    bookingSettingsCalls++;
    return Ok(bookingSettingsValue);
  }

  @override
  Future<Result<BookingSettings>> saveBookingSettings(
    BookingSettings settings,
  ) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    savedBookingSettings.add(settings);
    bookingSettingsValue = settings;
    return Ok(settings);
  }

  @override
  Future<Result<Booking>> confirmBooking(String id) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    return Ok(_transitioned(id, 'confirmed'));
  }

  @override
  Future<Result<Booking>> declineBooking(String id) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    return Ok(_transitioned(id, 'declined'));
  }

  @override
  Future<Result<Booking>> cancelAdminBooking(
    String id, {
    String? reason,
  }) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    bookingCancels.add((id, reason));
    return Ok(_transitioned(id, 'cancelled'));
  }

  @override
  Future<Result<Booking>> rescheduleAdminBooking(
    String id,
    DateTime slotStart,
  ) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    bookingReschedules.add((id, slotStart));
    final index = bookingItems.indexWhere((b) => b.id == id);
    final old = bookingItems[index];
    final next = Booking(
      JsonRecord({
        ...old.fields,
        'slot_start': slotStart.toUtc().toIso8601String(),
      }),
    );
    bookingItems[index] = next;
    return Ok(next);
  }

  // --- Booking catalog depth test state ------------------
  BookingStats bookingStatsValue = const BookingStats(
    byStatus: [],
    completed: 0,
    noShow: 0,
    waitlistWaiting: 0,
    waitlistOffered: 0,
    waitlistConverted: 0,
    remindersScheduled: 0,
    remindersSent: 0,
    remindersFailed: 0,
    hosts: 0,
    eventTypes: 0,
  );
  List<BookingHost> bookingHostItems = [];
  List<BookingEventType> bookingEventTypeItems = [];
  List<BookingBusyBlock> bookingBusyBlockItems = [];
  List<BookingWaitlistEntry> bookingWaitlistItems = [];
  int bookingStatsCalls = 0;
  int bookingHostsCalls = 0;
  int bookingEventTypesCalls = 0;
  int bookingBusyBlocksCalls = 0;
  int bookingWaitlistCalls = 0;
  final List<BookingHost> savedBookingHosts = [];
  final List<BookingEventType> savedBookingEventTypes = [];
  final List<(String, DateTime, DateTime, String?)> createdBusyBlocks = [];
  final List<String> deletedBusyBlocks = [];

  /// Test hook: hold the waitlist response for one status filter
  /// until the completer completes (superseded-response race).
  final Map<String?, Completer<void>> bookingWaitlistGates = {};

  @override
  Future<Result<Booking>> completeBooking(String id) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    return Ok(_transitioned(id, 'completed'));
  }

  @override
  Future<Result<Booking>> noShowBooking(String id) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    return Ok(_transitioned(id, 'no_show'));
  }

  @override
  Future<Result<BookingStats>> bookingStats() async {
    bookingStatsCalls++;
    return Ok(bookingStatsValue);
  }

  @override
  Future<Result<List<BookingHost>>> bookingHosts() async {
    bookingHostsCalls++;
    return Ok(bookingHostItems);
  }

  @override
  Future<Result<BookingHost>> createBookingHost(BookingHost host) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    savedBookingHosts.add(host);
    bookingHostItems = [...bookingHostItems, host];
    return Ok(host);
  }

  @override
  Future<Result<BookingHost>> updateBookingHost(BookingHost host) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    savedBookingHosts.add(host);
    bookingHostItems = [
      for (final item in bookingHostItems) item.id == host.id ? host : item,
    ];
    return Ok(host);
  }

  @override
  Future<Result<List<BookingEventType>>> bookingEventTypes() async {
    bookingEventTypesCalls++;
    return Ok(bookingEventTypeItems);
  }

  @override
  Future<Result<BookingEventType>> createBookingEventType(
    BookingEventType eventType,
  ) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    savedBookingEventTypes.add(eventType);
    bookingEventTypeItems = [...bookingEventTypeItems, eventType];
    return Ok(eventType);
  }

  @override
  Future<Result<BookingEventType>> updateBookingEventType(
    BookingEventType eventType,
  ) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    savedBookingEventTypes.add(eventType);
    bookingEventTypeItems = [
      for (final item in bookingEventTypeItems)
        item.id == eventType.id ? eventType : item,
    ];
    return Ok(eventType);
  }

  int rotateFeedTokenCalls = 0;

  @override
  Future<Result<BookingFeedToken>> rotateBookingHostFeedToken(
    String hostId,
  ) async {
    rotateFeedTokenCalls++;
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    return Ok(
      BookingFeedToken(
        hostId: hostId,
        feedUrl:
            'https://leadtend.tech/api/v1/public/booking/hosts/'
            'fixture/calendar.ics?token=fixture',
      ),
    );
  }

  int syncHostCalls = 0;
  BookingHostSyncResult? syncHostResult;

  @override
  Future<Result<BookingHostSyncResult>> syncBookingHost(String hostId) async {
    syncHostCalls++;
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    return Ok(
      syncHostResult ??
          BookingHostSyncResult(
            hostId: hostId,
            syncProvider: 'none',
            syncStatus: 'not_configured',
            syncDetail:
                'No calendar sync provider is configured for this host.',
            busyBlocks: 0,
          ),
    );
  }

  @override
  Future<Result<List<BookingBusyBlock>>> bookingBusyBlocks(
    String hostId,
  ) async {
    bookingBusyBlocksCalls++;
    return Ok([
      for (final block in bookingBusyBlockItems)
        if (block.hostId == hostId) block,
    ]);
  }

  @override
  Future<Result<BookingBusyBlock>> createBookingBusyBlock(
    String hostId, {
    required DateTime startsAt,
    required DateTime endsAt,
    String? summary,
  }) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    createdBusyBlocks.add((hostId, startsAt, endsAt, summary));
    final block = BookingBusyBlock(
      id: 'block-${createdBusyBlocks.length}',
      hostId: hostId,
      startsAt: startsAt,
      endsAt: endsAt,
      source: 'manual',
      summary: summary,
    );
    bookingBusyBlockItems = [...bookingBusyBlockItems, block];
    return Ok(block);
  }

  @override
  Future<Result<void>> deleteBookingBusyBlock(
    String hostId,
    String blockId,
  ) async {
    if (bookingActionFailure != null) return Err(bookingActionFailure!);
    deletedBusyBlocks.add('$hostId/$blockId');
    bookingBusyBlockItems = [
      for (final block in bookingBusyBlockItems)
        if (block.id != blockId) block,
    ];
    return const Ok(null);
  }

  @override
  Future<Result<Page<BookingWaitlistEntry>>> bookingWaitlist({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    bookingWaitlistCalls++;
    final gate = bookingWaitlistGates[status];
    if (gate != null) await gate.future;
    final filtered = [
      for (final entry in bookingWaitlistItems)
        if (status == null || entry.status == status) entry,
    ];
    return Ok(
      Page(
        items: filtered.skip(offset).take(limit).toList(growable: false),
        total: filtered.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  // --- Staff invoices test state -------------------------
  List<AdminInvoice> invoiceItems = [];
  Failure? invoiceFailure;
  String invoiceEmailStatus = 'not_configured';
  String invoicePrintHtml = '<html><body>Invoice</body></html>';
  int invoiceListCalls = 0;
  int invoiceDetailCalls = 0;
  int invoicePrintCalls = 0;
  final List<InvoiceInput> createdInvoices = [];
  final List<(String, InvoiceInput)> replacedInvoices = [];
  final List<(String, InvoiceInput)> patchedInvoices = [];
  final List<String> deletedInvoices = [];
  final List<String> sentInvoices = [];
  final List<(String, String)> invoiceStatuses = [];

  AdminInvoice _invoiceById(String id) =>
      invoiceItems.firstWhere((invoice) => invoice.id == id);

  AdminInvoice _withStatus(AdminInvoice invoice, String status) {
    final next = AdminInvoice(
      JsonRecord({...invoice.fields, 'status': status}),
    );
    final index = invoiceItems.indexWhere((i) => i.id == invoice.id);
    if (index >= 0) invoiceItems[index] = next;
    return next;
  }

  @override
  Future<Result<Page<AdminInvoice>>> adminInvoices({
    int limit = 50,
    int offset = 0,
  }) async {
    invoiceListCalls++;
    if (invoiceFailure != null) return Err(invoiceFailure!);
    return Ok(
      Page(
        items: invoiceItems,
        total: invoiceItems.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<AdminInvoice>> adminInvoice(String id) async {
    invoiceDetailCalls++;
    if (invoiceFailure != null) return Err(invoiceFailure!);
    return Ok(_invoiceById(id));
  }

  @override
  Future<Result<AdminInvoice>> createAdminInvoice(InvoiceInput input) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (invoiceFailure != null) return Err(invoiceFailure!);
    createdInvoices.add(input);
    final created = AdminInvoice(
      JsonRecord({
        'id': 'inv-created-${createdInvoices.length}',
        'number': input.number ?? 'INV-CREATED',
        'customer_name': input.customerName,
        'customer_email': input.customerEmail,
        'status': 'draft',
        'total_minor': 0,
        'items': const [],
      }),
    );
    invoiceItems = [created, ...invoiceItems];
    return Ok(created);
  }

  @override
  Future<Result<AdminInvoice>> replaceAdminInvoice(
    String id,
    InvoiceInput input,
  ) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (invoiceFailure != null) return Err(invoiceFailure!);
    replacedInvoices.add((id, input));
    return Ok(_invoiceById(id));
  }

  @override
  Future<Result<AdminInvoice>> patchAdminInvoice(
    String id,
    InvoiceInput input,
  ) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (invoiceFailure != null) return Err(invoiceFailure!);
    patchedInvoices.add((id, input));
    final next = AdminInvoice(
      JsonRecord({..._invoiceById(id).fields, 'notes': input.notes}),
    );
    final index = invoiceItems.indexWhere((i) => i.id == id);
    if (index >= 0) invoiceItems[index] = next;
    return Ok(next);
  }

  @override
  Future<Result<void>> deleteAdminInvoice(String id) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (invoiceFailure != null) return Err(invoiceFailure!);
    deletedInvoices.add(id);
    invoiceItems = [
      for (final i in invoiceItems)
        if (i.id != id) i,
    ];
    return const Ok(null);
  }

  @override
  Future<Result<String>> printAdminInvoice(String id) async {
    invoicePrintCalls++;
    if (invoiceFailure != null) return Err(invoiceFailure!);
    return Ok(invoicePrintHtml);
  }

  @override
  Future<Result<InvoiceSendResult>> sendAdminInvoice(String id) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (invoiceFailure != null) return Err(invoiceFailure!);
    sentInvoices.add(id);
    final invoice = _invoiceById(id);
    final next = invoice.isDraft ? _withStatus(invoice, 'sent') : invoice;
    return Ok(
      InvoiceSendResult({
        'invoice': next.fields,
        'shareable_url': 'https://leadtend.tech/invoice/test-token',
        'email_status': invoiceEmailStatus,
      }),
    );
  }

  @override
  Future<Result<AdminInvoice>> setAdminInvoiceStatus(
    String id,
    String status,
  ) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (invoiceFailure != null) return Err(invoiceFailure!);
    invoiceStatuses.add((id, status));
    return Ok(_withStatus(_invoiceById(id), status));
  }

  // --- Staff payments test state -------------------------
  List<AdminPayment> paymentItems = [];
  List<AdminContract> contractItems = [];
  CheckoutLedger checkoutLedgerData = const CheckoutLedger({
    'payments': [],
    'subscriptions': [],
    'unreconciled_count': 0,
    'total': 0,
    'limit': 50,
    'offset': 0,
  });
  List<UnreconciledEvent> unreconciledItems = [];
  Failure? paymentFailure;
  Failure? checkoutFailure;
  String reprocessNote = 'reconciled: matched order';
  String reprocessStatus = 'reconciled';
  int paymentListCalls = 0;
  int contractListCalls = 0;
  int checkoutCalls = 0;
  int unreconciledCalls = 0;
  final List<PaymentInput> recordedPayments = [];
  final List<ContractInput> createdContracts = [];
  final List<(String, ContractInput)> patchedContracts = [];
  final List<(String, String)> reprocessedEvents = [];
  CatalogSyncStatus catalogSyncData = const CatalogSyncStatus({
    'providers': {
      'paddle': {
        'sync_configured': false,
        'disabled_reason': 'Paddle sync is not configured',
        'checkout_enabled': false,
      },
      'moonpay': {
        'sync_configured': false,
        'disabled_reason': 'MoonPay sync is not configured',
        'checkout_enabled': false,
      },
    },
    'links': [],
    'runs': [],
  });
  List<RefundExecution> refundItems = [];
  Failure? catalogSyncFailure;
  Failure? refundFailure;
  Failure? catalogSyncRefreshFailure;
  Failure? refundRefreshFailure;
  int catalogSyncCalls = 0;
  int refundCalls = 0;
  final List<CatalogSyncInput> catalogSyncRuns = [];
  final List<RefundExecutionInput> executedRefunds = [];
  int billingNoticeDispatchCalls = 0;
  Failure? billingNoticeDispatchFailure;
  bool billingNoticeStepUpOnce = false;
  BillingNoticeDispatchOutcome billingNoticeOutcome =
      const BillingNoticeDispatchOutcome({
        'claimed': 3,
        'sent': 1,
        'failed': 1,
        'not_configured': 1,
        'dead': 0,
      });

  @override
  Future<Result<Page<AdminPayment>>> adminPayments({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    paymentListCalls++;
    if (paymentFailure != null) return Err(paymentFailure!);
    final items = [
      for (final payment in paymentItems)
        if (status == null || payment.status == status) payment,
    ];
    return Ok(
      Page(
        items: items.skip(offset).take(limit).toList(),
        total: items.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<AdminPayment>> recordAdminPayment(PaymentInput input) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (paymentFailure != null) return Err(paymentFailure!);
    recordedPayments.add(input);
    final created = AdminPayment(
      JsonRecord({
        'id': 'pay-created-${recordedPayments.length}',
        'contract_id': input.contractId,
        'amount_usd': input.amountUsd,
        'status': input.status ?? 'recorded',
        'method': input.method,
        'reference': input.reference,
        'notes': input.notes,
        'paid_at': (input.paidAt ?? DateTime.now()).toUtc().toIso8601String(),
      }),
    );
    paymentItems = [created, ...paymentItems];
    return Ok(created);
  }

  @override
  Future<Result<Page<AdminContract>>> adminContracts({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    contractListCalls++;
    if (paymentFailure != null) return Err(paymentFailure!);
    final items = [
      for (final c in contractItems)
        if (status == null || c.status == status) c,
    ];
    return Ok(
      Page(
        items: items.skip(offset).take(limit).toList(),
        total: items.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  AdminContract _contractFrom(String id, ContractInput input) => AdminContract(
    JsonRecord({
      'id': id,
      'title': input.title,
      'contract_value_usd': input.contractValueUsd,
      'status': input.status ?? 'draft',
      'pricing_model': input.pricingModel,
      'service_code': input.serviceCode,
      'starts_on': input.startsOn,
      'ends_on': input.endsOn,
      'notes': input.notes,
      'opportunity_id': input.opportunityId,
      'lead_id': input.leadId,
      'account_id': input.accountId,
    }),
  );

  @override
  Future<Result<AdminContract>> createAdminContract(ContractInput input) async {
    if (paymentFailure != null) return Err(paymentFailure!);
    createdContracts.add(input);
    final created = _contractFrom(
      'contract-created-${createdContracts.length}',
      input,
    );
    contractItems = [created, ...contractItems];
    return Ok(created);
  }

  @override
  Future<Result<AdminContract>> patchAdminContract(
    String id,
    ContractInput input,
  ) async {
    if (paymentFailure != null) return Err(paymentFailure!);
    patchedContracts.add((id, input));
    final updated = _contractFrom(id, input);
    contractItems = [for (final c in contractItems) c.id == id ? updated : c];
    return Ok(updated);
  }

  // --- Staff conversations test state --------------------
  List<AdminConversation> conversationItems = [];
  List<ConversationMessage> messageItems = [];
  Failure? conversationFailure;
  int conversationListCalls = 0;
  int messageListCalls = 0;
  final List<ConversationInput> createdConversations = [];
  final List<(String, MessageInput)> recordedMessages = [];

  /// When set, conversation load-more (offset > 0) waits for
  /// it, so tests can prove stale responses are discarded.
  Completer<void>? conversationLoadMoreGate;

  @override
  Future<Result<Page<AdminConversation>>> conversations({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    conversationListCalls++;
    if (offset > 0 && conversationLoadMoreGate != null) {
      await conversationLoadMoreGate!.future;
    }
    if (conversationFailure != null) return Err(conversationFailure!);
    final items = [
      for (final c in conversationItems)
        if ((status == null || c.status == status) &&
            (leadId == null || c.leadId == leadId) &&
            (accountId == null || c.accountId == accountId))
          c,
    ];
    return Ok(
      Page(
        items: items.skip(offset).take(limit).toList(),
        total: items.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<AdminConversation>> createConversation(
    ConversationInput input,
  ) async {
    if (conversationFailure != null) return Err(conversationFailure!);
    createdConversations.add(input);
    final created = AdminConversation(
      JsonRecord({
        'id': 'conversation-created-${createdConversations.length}',
        'channel': input.channel,
        'subject': input.subject,
        'status': 'open',
        'lead_id': input.leadId,
        'account_id': input.accountId,
        'contact_id': input.contactId,
        'opportunity_id': input.opportunityId,
        'message_count': 0,
      }),
    );
    conversationItems = [created, ...conversationItems];
    return Ok(created);
  }

  @override
  Future<Result<Page<ConversationMessage>>> conversationMessages(
    String conversationId, {
    int limit = 50,
    int offset = 0,
  }) async {
    messageListCalls++;
    if (conversationFailure != null) return Err(conversationFailure!);
    final items = [
      for (final m in messageItems)
        if (m.conversationId == conversationId) m,
    ];
    return Ok(
      Page(
        items: items.skip(offset).take(limit).toList(),
        total: items.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<ConversationMessage>> recordConversationMessage(
    String conversationId,
    MessageInput input,
  ) async {
    if (conversationFailure != null) return Err(conversationFailure!);
    recordedMessages.add((conversationId, input));
    final created = ConversationMessage(
      JsonRecord({
        'id': 'message-created-${recordedMessages.length}',
        'conversation_id': conversationId,
        'direction': input.direction,
        'channel': input.channel ?? 'email',
        'subject': input.subject,
        'body': input.body,
        'status': input.status ?? 'recorded',
        'occurred_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    messageItems = [created, ...messageItems];
    return Ok(created);
  }

  // --- Staff meetings + proposals test state ------------
  List<AdminMeeting> meetingItems = [];
  List<AdminProposal> proposalItems = [];
  Failure? meetingFailure;
  Failure? proposalFailure;
  int meetingListCalls = 0;
  int proposalListCalls = 0;
  final List<MeetingInput> createdMeetings = [];
  final List<(String, MeetingInput)> patchedMeetings = [];
  final List<ProposalInput> createdProposals = [];
  final List<(String, ProposalInput)> patchedProposals = [];

  /// When set, meeting/proposal load-more (offset > 0) waits
  /// for it, so tests can prove stale responses are discarded.
  Completer<void>? meetingLoadMoreGate;
  Completer<void>? proposalLoadMoreGate;

  @override
  Future<Result<Page<AdminMeeting>>> meetings({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    meetingListCalls++;
    if (offset > 0 && meetingLoadMoreGate != null) {
      await meetingLoadMoreGate!.future;
    }
    if (meetingFailure != null) return Err(meetingFailure!);
    final items = [
      for (final m in meetingItems)
        if ((status == null || m.status == status) &&
            (leadId == null || m.leadId == leadId) &&
            (accountId == null || m.accountId == accountId))
          m,
    ];
    return Ok(
      Page(
        items: items.skip(offset).take(limit).toList(),
        total: items.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  AdminMeeting _meetingFrom(String id, MeetingInput input) => AdminMeeting(
    JsonRecord({
      'id': id,
      'title': input.title,
      'starts_at': input.startsAt?.toUtc().toIso8601String(),
      'ends_at': input.endsAt?.toUtc().toIso8601String(),
      'status': input.status ?? 'scheduled',
      'location': input.location,
      'notes': input.notes,
      'lead_id': input.leadId,
      'account_id': input.accountId,
      'contact_id': input.contactId,
      'opportunity_id': input.opportunityId,
    }),
  );

  @override
  Future<Result<AdminMeeting>> createMeeting(MeetingInput input) async {
    if (meetingFailure != null) return Err(meetingFailure!);
    createdMeetings.add(input);
    final created = _meetingFrom(
      'meeting-created-${createdMeetings.length}',
      input,
    );
    meetingItems = [created, ...meetingItems];
    return Ok(created);
  }

  @override
  Future<Result<AdminMeeting>> patchMeeting(
    String id,
    MeetingInput input,
  ) async {
    if (meetingFailure != null) return Err(meetingFailure!);
    patchedMeetings.add((id, input));
    final updated = _meetingFrom(id, input);
    meetingItems = [for (final m in meetingItems) m.id == id ? updated : m];
    return Ok(updated);
  }

  @override
  Future<Result<Page<AdminProposal>>> proposals({
    String? status,
    String? leadId,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    proposalListCalls++;
    if (offset > 0 && proposalLoadMoreGate != null) {
      await proposalLoadMoreGate!.future;
    }
    if (proposalFailure != null) return Err(proposalFailure!);
    final items = [
      for (final p in proposalItems)
        if ((status == null || p.status == status) &&
            (leadId == null || p.leadId == leadId) &&
            (accountId == null || p.accountId == accountId))
          p,
    ];
    return Ok(
      Page(
        items: items.skip(offset).take(limit).toList(),
        total: items.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  AdminProposal _proposalFrom(String id, ProposalInput input) => AdminProposal(
    JsonRecord({
      'id': id,
      'title': input.title,
      'service_code': input.serviceCode,
      'amount_usd': input.amountUsd,
      'status': input.status ?? 'draft',
      'valid_until': input.validUntil,
      'notes': input.notes,
      'opportunity_id': input.opportunityId,
      'lead_id': input.leadId,
      'account_id': input.accountId,
    }),
  );

  @override
  Future<Result<AdminProposal>> createProposal(ProposalInput input) async {
    if (proposalFailure != null) return Err(proposalFailure!);
    createdProposals.add(input);
    final created = _proposalFrom(
      'proposal-created-${createdProposals.length}',
      input,
    );
    proposalItems = [created, ...proposalItems];
    return Ok(created);
  }

  @override
  Future<Result<AdminProposal>> patchProposal(
    String id,
    ProposalInput input,
  ) async {
    if (proposalFailure != null) return Err(proposalFailure!);
    patchedProposals.add((id, input));
    final updated = _proposalFrom(id, input);
    proposalItems = [for (final p in proposalItems) p.id == id ? updated : p];
    return Ok(updated);
  }

  @override
  Future<Result<CheckoutLedger>> checkoutLedger({
    int limit = 50,
    int offset = 0,
  }) async {
    checkoutCalls++;
    if (checkoutFailure != null) return Err(checkoutFailure!);
    return Ok(checkoutLedgerData);
  }

  @override
  Future<Result<Page<UnreconciledEvent>>> unreconciledEvents({
    int limit = 50,
    int offset = 0,
  }) async {
    unreconciledCalls++;
    if (checkoutFailure != null) return Err(checkoutFailure!);
    return Ok(
      Page(
        items: unreconciledItems,
        total: unreconciledItems.length,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<ReprocessResult>> reprocessUnreconciled(
    String provider,
    String eventId,
  ) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (checkoutFailure != null) return Err(checkoutFailure!);
    reprocessedEvents.add((provider, eventId));
    unreconciledItems = [
      for (final event in unreconciledItems)
        if (event.eventId != eventId) event,
    ];
    return Ok(
      ReprocessResult({
        'ok': true,
        'provider': provider,
        'event_id': eventId,
        'reconciliation': reprocessNote,
        'status': reprocessStatus,
      }),
    );
  }

  @override
  Future<Result<CatalogSyncStatus>> catalogSyncStatus() async {
    catalogSyncCalls++;
    if (catalogSyncFailure != null) return Err(catalogSyncFailure!);
    if (catalogSyncRuns.isNotEmpty && catalogSyncRefreshFailure != null) {
      return Err(catalogSyncRefreshFailure!);
    }
    return Ok(catalogSyncData);
  }

  @override
  Future<Result<CatalogSyncRunResult>> syncCatalog(
    CatalogSyncInput input,
  ) async {
    if (catalogSyncFailure != null) return Err(catalogSyncFailure!);
    catalogSyncRuns.add(input);
    return Ok(
      CatalogSyncRunResult({
        'run_id': 'run-${catalogSyncRuns.length}',
        'provider': input.provider,
        'dry_run': input.dryRun,
        'status': 'disabled',
        'summary': {
          'total': 0,
          'created': 0,
          'validated': 0,
          'would_create': 0,
          'mismatch': 0,
          'errors': 0,
          'disabled': 0,
        },
      }),
    );
  }

  @override
  Future<Result<List<RefundExecution>>> refundExecutions() async {
    refundCalls++;
    if (refundFailure != null) return Err(refundFailure!);
    if (executedRefunds.isNotEmpty && refundRefreshFailure != null) {
      return Err(refundRefreshFailure!);
    }
    return Ok(refundItems);
  }

  @override
  Future<Result<RefundExecutionResult>> executeRefund(
    RefundExecutionInput input,
  ) async {
    if (refundFailure != null) return Err(refundFailure!);
    executedRefunds.add(input);
    final refund = RefundExecution({
      'id': 'refund-${executedRefunds.length}',
      'order_id': input.orderId,
      'provider': 'paddle',
      'amount_minor': input.amountMinor,
      'currency': 'USD',
      'reason': input.reason,
      'status': 'pending_approval',
      'created_at': '2026-12-31T10:00:00Z',
    });
    refundItems = [refund, ...refundItems];
    return Ok(
      RefundExecutionResult({
        'refund': refund.fields,
        'confirmation':
            'A refund is reconciled only when the provider '
            'adjustment webhook applies it to the order.',
      }),
    );
  }

  @override
  Future<Result<BillingNoticeDispatchOutcome>> dispatchBillingNotices() async {
    billingNoticeDispatchCalls++;
    if (billingNoticeStepUpOnce) {
      billingNoticeStepUpOnce = false;
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (billingNoticeDispatchFailure != null) {
      return Err(billingNoticeDispatchFailure!);
    }
    return Ok(billingNoticeOutcome);
  }

  List<JsonRecord> priceItems = [];
  int priceCalls = 0;

  @override
  Future<Result<Page<JsonRecord>>> pricingAdmin({
    int limit = 100,
    int offset = 0,
  }) async {
    priceCalls++;
    return Ok(
      Page(
        items: priceItems,
        total: priceItems.length,
        limit: limit,
        offset: 0,
      ),
    );
  }

  // --- Team/roles/pricing admin (issue #12) test state ---------------
  List<JsonRecord> teamMembers = [];
  List<TeamInvitation> invitationItems = [];
  List<WorkspaceRole> roleItems = [];
  List<PermissionCatalogItem> catalogItems = [];
  List<JsonRecord> tierItems = [];
  List<JsonRecord> addonItems = [];
  List<PricingRange> rangeItems = [];
  List<PricingConfigEntry> configItems = [];
  Failure? writeFailure;
  String inviteDelivery = 'sent';
  int teamCalls = 0;
  int invitationCalls = 0;
  int roleCalls = 0;
  int catalogCalls = 0;
  int tierCalls = 0;
  int addonCalls = 0;
  int rangeCalls = 0;
  int configCalls = 0;
  final List<(String, String?)> invites = [];
  final List<(String, String, bool, String?)> addedMembers = [];
  bool addMemberStepUpOnce = false;

  /// When set, the next team/role mutation answers
  /// step_up_required once (then succeeds).
  bool teamStepUpOnce = false;

  /// When set, the next invoice/payment/pricing mutation
  /// answers step_up_required once (then succeeds),
  /// exercising the prompt-and-retry flow.
  bool commerceStepUpOnce = false;

  bool _commerceStepUp() {
    if (!commerceStepUpOnce) return false;
    commerceStepUpOnce = false;
    return true;
  }

  bool _consumeTeamStepUp() {
    if (!teamStepUpOnce) return false;
    teamStepUpOnce = false;
    return true;
  }

  final List<String> revokedInvitations = [];
  final List<(String, String)> roleChanges = [];
  final List<String> removedMembers = [];
  final List<(String, List<RoleGrant>)> createdRoles = [];
  final List<(String, String, List<RoleGrant>)> updatedRoles = [];
  final List<String> deletedRoles = [];
  final List<(String, int, bool)> tierEdits = [];
  final List<(String, int, int, bool)> addonEdits = [];
  final List<ServicePriceInput> createdPrices = [];
  final List<(String, ServicePriceInput)> updatedPrices = [];
  final List<String> deletedPrices = [];
  final List<(String, int, int)> createdRanges = [];
  JsonRecord? servicePriceDetail;
  PricingRange? pricingRangeDetail;
  Failure? detailFailure;
  int servicePriceDetailCalls = 0;
  int pricingRangeDetailCalls = 0;
  final List<(String, ServicePriceInput)> replacedPrices = [];
  final List<(String, int, int, String?, bool)> replacedRanges = [];
  bool replaceStepUpOnce = false;
  final List<(String, bool)> rangeToggles = [];
  final List<String> deletedRanges = [];

  @override
  Future<Result<List<TeamInvitation>>> invitations() async {
    invitationCalls++;
    return Ok(invitationItems);
  }

  @override
  Future<Result<TeamInvitation>> invite({
    required String email,
    String? roleId,
  }) async {
    invites.add((email, roleId));
    if (_consumeTeamStepUp()) {
      return const Err(
        ForbiddenFailure('Step up required', code: 'step_up_required'),
      );
    }
    if (writeFailure != null) return Err(writeFailure!);
    final invitation = TeamInvitation(
      JsonRecord({
        'id': 'inv-${invites.length}',
        'email': email,
        'role_id': roleId ?? 'role-sales',
        'role_key': 'sales',
        'role_name': 'Sales',
        'status': 'pending',
        'email_delivery': inviteDelivery,
        'expires_at': '2027-01-15T00:00:00Z',
        'created_at': '2026-12-27T00:00:00Z',
      }),
    );
    invitationItems = [invitation, ...invitationItems];
    return Ok(invitation);
  }

  @override
  Future<Result<TeamMember>> addTeamMember({
    required String email,
    required String displayName,
    String? temporaryPassword,
    String? roleId,
  }) async {
    addedMembers.add((
      email,
      displayName,
      temporaryPassword != null && temporaryPassword.isNotEmpty,
      roleId,
    ));
    if (addMemberStepUpOnce) {
      addMemberStepUpOnce = false;
      return const Err(
        ForbiddenFailure('Step up required', code: 'step_up_required'),
      );
    }
    if (writeFailure != null) return Err(writeFailure!);
    final member = TeamMember(
      JsonRecord({
        'user_id': 'user-added-${addedMembers.length}',
        'email': email,
        'display_name': displayName,
        'role_id': roleId ?? 'role-sales',
        'role_key': 'sales',
        'role_name': 'Sales',
        'created_at': '2027-01-01T00:00:00Z',
      }),
    );
    teamMembers = [...teamMembers, member.record];
    return Ok(member);
  }

  @override
  Future<Result<void>> revokeInvitation(String id) async {
    revokedInvitations.add(id);
    if (_consumeTeamStepUp()) {
      return const Err(
        ForbiddenFailure('Step up required', code: 'step_up_required'),
      );
    }
    if (writeFailure != null) return Err(writeFailure!);
    invitationItems = invitationItems
        .where((i) => i.id != id)
        .toList(growable: false);
    return const Ok(null);
  }

  @override
  Future<Result<TeamMember>> changeMemberRole(
    String userId, {
    required String roleId,
  }) async {
    roleChanges.add((userId, roleId));
    if (_consumeTeamStepUp()) {
      return const Err(
        ForbiddenFailure('Step up required', code: 'step_up_required'),
      );
    }
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(TeamMember(JsonRecord({'user_id': userId, 'role_id': roleId})));
  }

  @override
  Future<Result<void>> removeMember(String userId) async {
    removedMembers.add(userId);
    if (_consumeTeamStepUp()) {
      return const Err(
        ForbiddenFailure('Step up required', code: 'step_up_required'),
      );
    }
    if (writeFailure != null) return Err(writeFailure!);
    return const Ok(null);
  }

  @override
  Future<Result<List<WorkspaceRole>>> roles() async {
    roleCalls++;
    return Ok(roleItems);
  }

  @override
  Future<Result<WorkspaceRole>> createRole({
    required String displayName,
    String? description,
    required List<RoleGrant> permissions,
  }) async {
    createdRoles.add((displayName, permissions));
    if (_consumeTeamStepUp()) {
      return const Err(
        ForbiddenFailure('Step up required', code: 'step_up_required'),
      );
    }
    if (writeFailure != null) return Err(writeFailure!);
    final role = WorkspaceRole(
      JsonRecord({
        'id': 'role-new-${createdRoles.length}',
        'role_key': 'custom-${createdRoles.length}',
        'display_name': displayName,
        'description': description,
        'is_system': false,
        'member_count': 0,
        'permissions': [
          for (final g in permissions) {'key': g.key, 'scope': g.scope},
        ],
      }),
    );
    roleItems = [...roleItems, role];
    return Ok(role);
  }

  @override
  Future<Result<WorkspaceRole>> updateRole(
    String id, {
    required String displayName,
    String? description,
    required List<RoleGrant> permissions,
  }) async {
    updatedRoles.add((id, displayName, permissions));
    if (_consumeTeamStepUp()) {
      return const Err(
        ForbiddenFailure('Step up required', code: 'step_up_required'),
      );
    }
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(
      WorkspaceRole(
        JsonRecord({
          'id': id,
          'role_key': 'custom',
          'display_name': displayName,
          'is_system': false,
          'member_count': 0,
          'permissions': [
            for (final g in permissions) {'key': g.key, 'scope': g.scope},
          ],
        }),
      ),
    );
  }

  @override
  Future<Result<void>> deleteRole(String id) async {
    deletedRoles.add(id);
    if (_consumeTeamStepUp()) {
      return const Err(
        ForbiddenFailure('Step up required', code: 'step_up_required'),
      );
    }
    if (writeFailure != null) return Err(writeFailure!);
    roleItems = roleItems.where((r) => r.id != id).toList(growable: false);
    return const Ok(null);
  }

  @override
  Future<Result<List<PermissionCatalogItem>>> permissionCatalog() async {
    catalogCalls++;
    return Ok(catalogItems);
  }

  @override
  Future<Result<Page<JsonRecord>>> pricingTiers({
    int limit = 500,
    int offset = 0,
  }) async {
    tierCalls++;
    return Ok(
      Page(items: tierItems, total: tierItems.length, limit: limit, offset: 0),
    );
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
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    tierEdits.add((id, priceUsd, isActive));
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(JsonRecord({'id': id, 'price_usd': priceUsd}));
  }

  @override
  Future<Result<Page<JsonRecord>>> pricingAddons({
    int limit = 100,
    int offset = 0,
  }) async {
    addonCalls++;
    return Ok(
      Page(
        items: addonItems,
        total: addonItems.length,
        limit: limit,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<JsonRecord>> updatePricingAddon(
    String key, {
    required int pricePercent,
    required int minPriceUsd,
    required bool isActive,
  }) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    addonEdits.add((key, pricePercent, minPriceUsd, isActive));
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(JsonRecord({'addon_key': key}));
  }

  @override
  Future<Result<JsonRecord>> createServicePrice(ServicePriceInput input) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    createdPrices.add(input);
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(
      JsonRecord({'id': 'price-new', 'service_code': input.serviceCode}),
    );
  }

  @override
  Future<Result<JsonRecord>> updateServicePrice(
    String id,
    ServicePriceInput input,
  ) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    updatedPrices.add((id, input));
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(JsonRecord({'id': id}));
  }

  @override
  Future<Result<void>> deleteServicePrice(String id) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    deletedPrices.add(id);
    if (writeFailure != null) return Err(writeFailure!);
    return const Ok(null);
  }

  @override
  Future<Result<JsonRecord>> servicePrice(String id) async {
    servicePriceDetailCalls++;
    if (detailFailure != null) return Err(detailFailure!);
    return Ok(servicePriceDetail ?? JsonRecord({'id': id}));
  }

  @override
  Future<Result<JsonRecord>> replaceServicePrice(
    String id,
    ServicePriceInput input,
  ) async {
    replacedPrices.add((id, input));
    if (replaceStepUpOnce) {
      replaceStepUpOnce = false;
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(JsonRecord({'id': id}));
  }

  @override
  Future<Result<List<PricingConfigEntry>>> pricingConfig() async {
    configCalls++;
    return Ok(configItems);
  }

  @override
  Future<Result<List<PricingRange>>> pricingRanges() async {
    rangeCalls++;
    return Ok(rangeItems);
  }

  @override
  Future<Result<PricingRange>> createPricingRange({
    required String serviceCode,
    required int minUsd,
    required int maxUsd,
    String? notes,
  }) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    createdRanges.add((serviceCode, minUsd, maxUsd));
    if (writeFailure != null) return Err(writeFailure!);
    final range = PricingRange(
      JsonRecord({
        'id': 'range-new-${createdRanges.length}',
        'service_code': serviceCode,
        'min_usd': minUsd,
        'max_usd': maxUsd,
        'is_active': true,
        'notes': notes,
      }),
    );
    rangeItems = [...rangeItems, range];
    return Ok(range);
  }

  @override
  Future<Result<PricingRange>> setPricingRangeActive(
    String id, {
    required bool isActive,
  }) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    rangeToggles.add((id, isActive));
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(PricingRange(JsonRecord({'id': id, 'is_active': isActive})));
  }

  @override
  Future<Result<void>> deletePricingRange(String id) async {
    if (_commerceStepUp()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    deletedRanges.add(id);
    if (writeFailure != null) return Err(writeFailure!);
    return const Ok(null);
  }

  @override
  Future<Result<PricingRange>> pricingRange(String id) async {
    pricingRangeDetailCalls++;
    if (detailFailure != null) return Err(detailFailure!);
    return Ok(pricingRangeDetail ?? PricingRange(JsonRecord({'id': id})));
  }

  @override
  Future<Result<PricingRange>> replacePricingRange(
    String id, {
    required int minUsd,
    required int maxUsd,
    String? notes,
    required bool isActive,
  }) async {
    replacedRanges.add((id, minUsd, maxUsd, notes, isActive));
    if (replaceStepUpOnce) {
      replaceStepUpOnce = false;
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(
      PricingRange(
        JsonRecord({
          'id': id,
          'min_usd': minUsd,
          'max_usd': maxUsd,
          'notes': notes,
          'is_active': isActive,
        }),
      ),
    );
  }

  // fixtures.
  PricingCheckResult pricingCheckResult = const PricingCheckResult({
    'quotable_as_written': true,
    'violations': <Object?>[],
  });
  final List<String> pricingCheckTexts = [];
  List<CatalogService> servicesCatalogItems = const [];
  int servicesCatalogCalls = 0;

  @override
  Future<Result<PricingCheckResult>> checkPricingText(String text) async {
    pricingCheckTexts.add(text);
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(pricingCheckResult);
  }

  @override
  Future<Result<List<CatalogService>>> servicesCatalog() async {
    servicesCatalogCalls++;
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(servicesCatalogItems);
  }

  // fixtures.
  MailOutboxPage mailPage = const MailOutboxPage(
    items: [],
    total: 0,
    limit: 30,
    offset: 0,
    summary: MailOutboxSummary({
      'queued': 0,
      'sending': 0,
      'sent': 0,
      'failed': 0,
      'not_configured': 0,
      'dead': 0,
      'smtp_configured': false,
      'encryption_configured': false,
    }),
  );
  int mailCalls = 0;
  final List<int> mailOffsets = [];
  MailOutboxPage? mailMorePage;
  int dispatchCalls = 0;
  final List<String> retryIds = [];
  int stepUpCalls = 0;

  /// When set, the next dispatch/retry answers step_up_required
  /// once (then succeeds), exercising the prompt-and-retry flow.
  bool stepUpOnce = false;

  @override
  Future<Result<MailOutboxPage>> mailOutbox({
    String? status,
    int limit = 30,
    int offset = 0,
  }) async {
    mailCalls++;
    mailOffsets.add(offset);
    if (writeFailure != null) return Err(writeFailure!);
    if (offset > 0 && mailMorePage != null) return Ok(mailMorePage!);
    return Ok(mailPage);
  }

  @override
  Future<Result<MailDispatchResult>> dispatchMail() async {
    dispatchCalls++;
    if (stepUpOnce) {
      stepUpOnce = false;
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (writeFailure != null) return Err(writeFailure!);
    return const Ok(
      MailDispatchResult({
        'claimed': 2,
        'sent': 1,
        'failed': 1,
        'not_configured': 0,
        'dead': 0,
      }),
    );
  }

  @override
  Future<Result<MailOutboxItem>> retryMail(String id) async {
    retryIds.add(id);
    if (stepUpOnce) {
      stepUpOnce = false;
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(
      MailOutboxItem({
        'id': id,
        'kind': 'invoice',
        'subject': 'Your invoice',
        'status': 'queued',
        'attempts': 0,
        'max_attempts': 5,
      }),
    );
  }

  // fixtures.
  List<AdminErasureRequest> erasureRequests = const [];
  int erasureCalls = 0;
  final List<Map<String, Object?>> erasureCreates = [];
  final List<(String, bool, String?)> erasureExecutes = [];
  final List<String> erasureRejects = [];
  bool erasureStepUpOnce = false;
  DeadLetterSummary deadLetterSummary = const DeadLetterSummary({
    'outbox_dead': 0,
    'outbox_oldest_dead_at': null,
    'bi_report_runs_failed_7d': 0,
    'analysis_jobs_failed': 0,
    'unavailable_sources': <String>[],
  });
  int deadLetterCalls = 0;
  PlatformUsage platformUsageTotals = const PlatformUsage({
    'window_days': 30,
    'since': '2026-12-01T00:00:00Z',
    'workspaces': 4,
    'users': 9,
    'active_users': 7,
    'usage_events': 120,
    'ai_events': 30,
    'ai_tokens': 45000,
    'provider_units': 12,
    'orders': 5,
    'orders_paid': 3,
    'leads_created': 80,
    'media_assets': 6,
    'storage_bytes': null,
    'missing_dimensions': [
      'storage_bytes: crm.media_assets stores URLs, not byte size',
    ],
  });
  int platformUsageCalls = 0;
  final List<int> platformUsageDays = [];

  bool _erasureStepUpGate() {
    if (erasureStepUpOnce) {
      erasureStepUpOnce = false;
      return true;
    }
    return false;
  }

  @override
  Future<Result<List<AdminErasureRequest>>> adminErasureRequests() async {
    erasureCalls++;
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(erasureRequests);
  }

  @override
  Future<Result<AdminErasureRequest>> createAdminErasureRequest({
    required String kind,
    String? subjectUserId,
    String? workspaceId,
    required String confirmation,
    required String reason,
  }) async {
    erasureCreates.add({
      'kind': kind,
      'subject_user_id': subjectUserId,
      'workspace_id': workspaceId,
      'confirmation': confirmation,
      'reason': reason,
    });
    if (_erasureStepUpGate()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(
      AdminErasureRequest({
        'id': 'er-new',
        'kind': kind,
        'subject_user_id': subjectUserId,
        'workspace_id': workspaceId,
        'request_source': 'platform_admin',
        'status': 'pending',
        'reason': reason,
        'cooling_off_until': '2027-01-07T00:00:00Z',
        'legal_hold': const <String, Object?>{},
        'created_at': '2026-12-31T00:00:00Z',
      }),
    );
  }

  @override
  Future<Result<AdminErasureRequest>> executeAdminErasureRequest(
    String id, {
    bool force = false,
    String? reason,
  }) async {
    erasureExecutes.add((id, force, reason));
    if (_erasureStepUpGate()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(
      AdminErasureRequest({
        'id': id,
        'kind': 'account',
        'status': 'executed',
        'executed_at': '2026-12-31T01:00:00Z',
      }),
    );
  }

  @override
  Future<Result<AdminErasureRequest>> rejectAdminErasureRequest(
    String id,
  ) async {
    erasureRejects.add(id);
    if (_erasureStepUpGate()) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(
      AdminErasureRequest({'id': id, 'kind': 'account', 'status': 'rejected'}),
    );
  }

  @override
  Future<Result<DeadLetterSummary>> deadLetter() async {
    deadLetterCalls++;
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(deadLetterSummary);
  }

  @override
  Future<Result<PlatformUsage>> platformUsage({int days = 30}) async {
    platformUsageCalls++;
    platformUsageDays.add(days);
    if (writeFailure != null) return Err(writeFailure!);
    return Ok(platformUsageTotals);
  }

  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    stepUpCalls++;
    if ((password == null || password.isEmpty) &&
        (code == null || code.isEmpty)) {
      return const Err(ValidationFailure('proof required'));
    }
    return const Ok(null);
  }
}
