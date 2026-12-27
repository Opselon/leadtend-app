// Approval-center models, domain logic and queue controller.
// Fixtures are test-only; the app renders real API data or honest
// empty states.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_operations/data/models/operations_models.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/usecases/operations_usecases.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';

import '../support/fake_operations_repository.dart';

void main() {
  group('approval models (tolerant parsing)', () {
    test('queue page parses full items and missing optionals', () {
      final page = OperationsModels.approvals({
        'items': [
          {
            'kind': 'message_draft',
            'id': 'm1',
            'lead_id': 'l1',
            'business_name': 'Bakery',
            'excerpt': 'Hello',
            'status': 'awaiting_approval',
            'origin': 'outreach',
            'generation_source': 'template',
            'created_at': '2026-12-20T10:00:00Z',
          },
          {'kind': 'proposal_draft', 'id': 'p1'},
        ],
        'total': 2,
        'limit': 50,
        'offset': 0,
      });
      expect(page.total, 2);
      expect(page.items.first.businessName, 'Bakery');
      expect(page.items.first.isDecidable, isTrue);
      expect(page.items.last.businessName, 'Lead');
      expect(page.items.last.title, isNull);
      expect(page.items.last.createdAt, isNull);
    });

    test('review parses proposal content, pricing and embedded history', () {
      final review = OperationsModels.review({
        'kind': 'proposal_draft',
        'id': 'p1',
        'lead_id': 'l1',
        'business_name': 'Bakery',
        'status': 'draft',
        'version': 2,
        'title': 'Website proposal',
        'body': 'Summary text',
        'pricing_note': 'Within approved range',
        'generation_source': 'template',
        'sent': false,
        'created_at': '2026-12-20T10:00:00Z',
        'updated_at': '2026-12-21T10:00:00Z',
        'content': {
          'executive_summary': 'Grow online orders',
          'observed_needs': ['No website'],
          'services': [
            {
              'slug': 'website',
              'title': 'Website',
              'pricing_text': 'Scoped per project',
              'approved_min_usd': 590,
              'approved_max_usd': 990,
            },
          ],
          'approach': ['Design'],
          'next_steps': ['Call'],
          'evidence_citations': [
            {'field': 'website', 'source': 'maps', 'detail': 'None listed'},
          ],
          'unknowns': ['Budget'],
        },
        'history': [
          {
            'id': 'e1',
            'item_kind': 'proposal_draft',
            'item_id': 'p1',
            'lead_id': 'l1',
            'action': 'edited',
            'note': 'Tightened scope',
            'before': {'title': 'Old'},
            'after': {'title': 'Website proposal'},
            'diff': [
              {'field': 'title', 'before': 'Old', 'after': 'Website proposal'},
            ],
            'created_at': '2026-12-21T10:00:00Z',
          },
        ],
      });
      expect(review.isProposal, isTrue);
      expect(review.sent, isFalse);
      expect(review.content.executiveSummary, 'Grow online orders');
      expect(review.content.services.single['approved_min_usd'], 590);
      expect(review.content.evidenceCitations.single['source'], 'maps');
      expect(review.history.single.action, 'edited');
      expect(review.history.single.diff.single.field, 'title');
      expect(review.history.single.diff.single.after, 'Website proposal');
    });

    test('history, bulk result and aging parse; garbage stays tolerant', () {
      final history = OperationsModels.history({
        'items': [
          {'id': 'e1', 'action': 'approved', 'diff': 'not-a-list'},
          'not-a-map',
        ],
      });
      expect(history, hasLength(2));
      expect(history.first.diff, isEmpty);
      expect(history.last.action, '');

      final bulk = OperationsModels.bulkResult({
        'results': [
          {
            'kind': 'message_draft',
            'id': 'm1',
            'ok': true,
            'status': 'approved',
          },
          {
            'kind': 'proposal_draft',
            'id': 'p1',
            'ok': false,
            'error': 'Item already decided',
          },
        ],
        'succeeded': 1,
        'failed': 1,
        'sent': false,
      });
      expect(bulk.succeeded, 1);
      expect(bulk.results.last.error, 'Item already decided');
      expect(bulk.sent, isFalse);

      final aging = OperationsModels.aging({
        'awaiting_message_drafts': 3,
        'awaiting_proposal_drafts': 2,
        'under_1_day': 1,
        'days_1_to_3': 2,
        'days_3_to_7': 1,
        'over_7_days': 1,
        'median_waiting_hours': 30.5,
        'oldest_waiting_hours': null,
      });
      expect(aging.awaitingTotal, 5);
      expect(aging.medianWaitingHours, 30.5);
      expect(aging.oldestWaitingHours, isNull);
    });
  });

  group('approval domain logic', () {
    final now = DateTime(2026, 12, 27, 12);
    final items = [
      approvalItem(
        kind: ApprovalKind.messageDraft,
        id: 'm1',
        businessName: 'Bakery One',
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      approvalItem(
        kind: ApprovalKind.proposalDraft,
        id: 'p1',
        businessName: 'Dental Clinic',
        status: 'draft',
        createdAt: now.subtract(const Duration(days: 9)),
      ),
      approvalItem(
        kind: ApprovalKind.messageDraft,
        id: 'm2',
        businessName: 'Bakery Two',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];

    test('waiting buckets and labels follow server aging bands', () {
      expect(
        waitingBucket(items[0].createdAt, now: now),
        WaitingBucket.underOneDay,
      );
      expect(
        waitingBucket(items[2].createdAt, now: now),
        WaitingBucket.days1To3,
      );
      expect(
        waitingBucket(items[1].createdAt, now: now),
        WaitingBucket.over7Days,
      );
      expect(waitingBucket(null, now: now), WaitingBucket.unknown);
      expect(waitingLabel(items[0].createdAt, now: now), 'Waiting 3h');
      expect(waitingLabel(items[1].createdAt, now: now), 'Waiting 9 days');
      expect(waitingLabel(null, now: now), isNull);
    });

    test('filter by status and query over loaded items', () {
      expect(filterApprovals(items, query: 'bakery').map((i) => i.id), [
        'm1',
        'm2',
      ]);
      expect(filterApprovals(items, status: 'draft').single.id, 'p1');
      expect(approvalStatuses(items), ['awaiting_approval', 'draft']);
    });

    test('grouping orders known kinds first and omits empty groups', () {
      final groups = groupApprovalsByKind(items);
      expect(groups.map((g) => g.$1), ['message_draft', 'proposal_draft']);
      expect(groups.first.$2.map((i) => i.id), ['m1', 'm2']);
      expect(groupApprovalsByKind(const []), isEmpty);
    });

    test('bulk result keeps only failed items selected', () {
      final selection = {
        const ApprovalRef('message_draft', 'm1'),
        const ApprovalRef('proposal_draft', 'p1'),
      };
      final result = const BulkApprovalResult({
        'results': [
          {'kind': 'message_draft', 'id': 'm1', 'ok': true},
          {'kind': 'proposal_draft', 'id': 'p1', 'ok': false},
        ],
        'succeeded': 1,
        'failed': 1,
        'sent': false,
      });
      expect(selectionAfterBulk(selection, result), {
        const ApprovalRef('proposal_draft', 'p1'),
      });
    });
  });

  group('approval queue controller', () {
    late FakeOperationsRepository fake;
    late ProviderContainer container;

    setUp(() {
      fake = FakeOperationsRepository(
        items: [
          approvalItem(kind: ApprovalKind.messageDraft, id: 'm1'),
          approvalItem(kind: ApprovalKind.proposalDraft, id: 'p1'),
          approvalItem(kind: ApprovalKind.messageDraft, id: 'm2'),
        ],
      )..fakePageSize = 2;
      container = ProviderContainer(
        retry: noProviderRetry,
        overrides: [operationsRepositoryProvider.overrideWithValue(fake)],
      );
      // Riverpod 3: an autoDispose provider with no listener is
      // disposed immediately; keep a subscription for the test.
      container.listen(approvalQueueProvider, (_, _) {});
      addTearDown(container.dispose);
    });

    test('paginates by offset and appends pages', () async {
      final controller = container.read(approvalQueueProvider.notifier);
      await controller.refresh();
      var state = container.read(approvalQueueProvider).value!;
      expect(state.items.map((i) => i.id), ['m1', 'p1']);
      expect(state.total, 3);
      expect(state.hasMore, isTrue);

      await controller.loadMore();
      state = container.read(approvalQueueProvider).value!;
      expect(state.items.map((i) => i.id), ['m1', 'p1', 'm2']);
      expect(state.hasMore, isFalse);
    });

    test('kind filter refetches server-side and clears selection', () async {
      final controller = container.read(approvalQueueProvider.notifier);
      await controller.refresh();
      controller.toggleSelection(const ApprovalRef('message_draft', 'm1'));
      expect(
        container.read(approvalQueueProvider).value!.selection,
        hasLength(1),
      );

      await controller.setKindFilter(ApprovalKind.messageDraft);
      final state = container.read(approvalQueueProvider).value!;
      expect(state.items.map((i) => i.id), ['m1', 'm2']);
      expect(state.selection, isEmpty);
    });

    test('search and status filter do not refetch', () async {
      final controller = container.read(approvalQueueProvider.notifier);
      await controller.refresh();
      final calls = fake.queueCalls;
      controller.setQuery('example');
      controller.setStatusFilter('awaiting_approval');
      expect(fake.queueCalls, calls);
      final state = container.read(approvalQueueProvider).value!;
      expect(state.visible, hasLength(2));
    });

    test('select visible selects decidable items only', () async {
      fake.items.add(
        approvalItem(
          kind: ApprovalKind.messageDraft,
          id: 'm3',
          status: 'approved',
        ),
      );
      fake.fakePageSize = 50;
      final controller = container.read(approvalQueueProvider.notifier);
      await controller.refresh();
      controller.selectVisible();
      final selection = container.read(approvalQueueProvider).value!.selection;
      expect(selection, hasLength(3));
      expect(
        selection.contains(const ApprovalRef('message_draft', 'm3')),
        isFalse,
      );
    });
  });

  test('JsonRecord tolerant accessors back the approval entities', () {
    const record = JsonRecord({'version': '3', 'sent': 'yes'});
    expect(record.fields.integer('version'), 3);
    expect(record.fields.boolean('sent'), isNull);
  });
}
