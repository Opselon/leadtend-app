// Test-only fake. Fixtures live in tests only; the app itself renders
// real API data or honest empty states, never invented records.
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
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
}) =>
    ApprovalItem(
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
        'created_at': (createdAt ??
                DateTime.now().subtract(
                  const Duration(hours: 5),
                ))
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
}) =>
    ApprovalReview(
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
  FakeOperationsRepository({
    List<ApprovalItem>? items,
    Map<ApprovalRef, ApprovalReview>? reviews,
    Map<ApprovalRef, List<ApprovalEvent>>? histories,
  })  : items = [...?items],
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
  Future<Result<ApprovalReview>> approvalReview(
    String kind,
    String id,
  ) async {
    final review = reviews[ApprovalRef(kind, id)];
    if (review == null) return const Err(NotFoundFailure('Item not found'));
    return Ok(review);
  }

  @override
  Future<Result<List<ApprovalEvent>>> approvalHistory(
    String kind,
    String id,
  ) async =>
      Ok(histories[ApprovalRef(kind, id)] ?? const []);

  @override
  Future<Result<ApprovalReview>> approve(
    String kind,
    String id, {
    String? note,
  }) async =>
      _decide(kind, id, note, 'approved');

  @override
  Future<Result<ApprovalReview>> reject(
    String kind,
    String id, {
    String? note,
  }) async =>
      _decide(kind, id, note, 'rejected');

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

  @override
  Future<Result<BulkApprovalResult>> bulkApprove(
    List<ApprovalRef> refs, {
    String? note,
  }) async =>
      _bulk(refs, note, approve: true);

  @override
  Future<Result<BulkApprovalResult>> bulkReject(
    List<ApprovalRef> refs, {
    String? note,
  }) async =>
      _bulk(refs, note, approve: false);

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
        items.removeWhere(
          (item) => item.kind == ref.kind && item.id == ref.id,
        );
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
        JsonRecord({
          'id': newId,
          'version': review.version,
          'status': 'draft',
        }),
      ),
    );
  }

  @override
  Future<Result<ApprovalAging>> approvalAging() async => Ok(aging);

  @override
  Future<Result<Page<CrmTask>>> tasks({
    bool onlyOpen = true,
    int limit = 100,
    int offset = 0,
  }) async =>
      const Ok(Page(items: [], total: 0, limit: 100, offset: 0));

  @override
  Future<Result<CrmTask>> createTask({
    required String title,
    required DateTime dueAt,
    String? notes,
    String? leadId,
  }) async =>
      const Err(ValidationFailure('not used in approval tests'));

  @override
  Future<Result<void>> completeTask(String id) async => const Ok(null);

  @override
  Future<Result<List<JsonRecord>>> team() async => const Ok([]);

  @override
  Future<Result<Page<JsonRecord>>> auditLogs({
    int limit = 50,
    int offset = 0,
  }) async =>
      const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<JsonMap>> aiEngineStatus() async => const Ok({});

  @override
  Future<Result<Page<Booking>>> adminBookings({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async =>
      const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<Page<JsonRecord>>> adminInvoices({
    int limit = 50,
    int offset = 0,
  }) async =>
      const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<Page<JsonRecord>>> pricingAdmin({
    int limit = 100,
    int offset = 0,
  }) async =>
      const Ok(Page(items: [], total: 0, limit: 100, offset: 0));
}
