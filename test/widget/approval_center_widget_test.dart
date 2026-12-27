// Approval-center widget flows with a fake repository (test fixtures
// only; the app itself never ships invented data).
import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/approval_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';

import '../support/fake_operations_repository.dart';

Capabilities _caps(List<String> keys) => Capabilities(
      roleKey: 'staff',
      roleName: 'Staff',
      permissions: [
        for (final key in keys) GrantedPermission(key: key, scope: 'all'),
      ],
    );

const _viewOnly = ['approvals.view'];
const _decide = ['approvals.view', 'approvals.decide', 'leads.view'];

Widget _harness(
  FakeOperationsRepository fake,
  List<String> permissions, {
  String initial = '/crm/operations',
}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: '/crm/operations',
        builder: (_, __) => const Scaffold(body: OperationsPage()),
      ),
      GoRoute(
        path: '/crm/operations/approvals/:kind/:id',
        builder: (_, state) => Scaffold(
          body: ApprovalDetailPage(
            kind: state.pathParameters['kind'] ?? '',
            id: state.pathParameters['id'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/crm/leads/:id',
        builder: (_, __) => const Scaffold(body: Text('Lead detail stub')),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      operationsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(permissions)),
    ],
    child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
  );
}

FakeOperationsRepository _queueFake() => FakeOperationsRepository(
      items: [
        approvalItem(
          kind: ApprovalKind.messageDraft,
          id: 'm1',
          businessName: 'Bakery One',
          title: 'Fresh bread offer',
          origin: 'outreach',
          createdAt: DateTime.now().subtract(const Duration(hours: 3)),
        ),
        approvalItem(
          kind: ApprovalKind.proposalDraft,
          id: 'p1',
          businessName: 'Dental Clinic',
          title: 'Website proposal',
          status: 'draft',
          version: 2,
          createdAt: DateTime.now().subtract(const Duration(days: 9)),
        ),
        approvalItem(
          kind: ApprovalKind.messageDraft,
          id: 'm2',
          businessName: 'Bakery Two',
          createdAt: DateTime.now().subtract(const Duration(days: 2)),
        ),
      ],
      reviews: {
        const ApprovalRef(ApprovalKind.messageDraft, 'm1'):
            approvalReviewFixture(
          kind: ApprovalKind.messageDraft,
          id: 'm1',
          businessName: 'Bakery One',
          title: 'Fresh bread offer',
        ),
        const ApprovalRef(ApprovalKind.proposalDraft, 'p1'):
            approvalReviewFixture(
          kind: ApprovalKind.proposalDraft,
          id: 'p1',
          businessName: 'Dental Clinic',
          status: 'draft',
          title: 'Website proposal',
          body: '',
          pricingNote: 'Within the approved range for this service.',
          version: 2,
          content: {
            'executive_summary': 'Grow online bookings',
            'observed_needs': ['No online booking'],
            'services': [
              {
                'slug': 'website-design',
                'title': 'Website design',
                'pricing_text': 'Scoped per project',
                'rationale': 'Booking flow is missing',
                'evidence': 'Site has no booking page',
                'approved_min_usd': 590,
                'approved_max_usd': 990,
              },
            ],
            'approach': ['Design booking flow'],
            'next_steps': ['Kickoff call'],
            'evidence_citations': [
              {
                'field': 'website',
                'source': 'maps',
                'detail': 'No booking link listed',
              },
            ],
            'unknowns': ['Budget owner'],
          },
        ),
      },
      histories: {
        const ApprovalRef(ApprovalKind.messageDraft, 'm1'): [
          ApprovalEvent(
            JsonRecord({
              'id': 'e1',
              'action': 'edited',
              'note': 'Shortened the opening',
              'diff': [
                {
                  'field': 'body',
                  'before': 'Long opening',
                  'after': 'Short opening',
                },
              ],
              'created_at': DateTime.now()
                  .subtract(const Duration(days: 1))
                  .toUtc()
                  .toIso8601String(),
            }),
          ),
        ],
      },
    );

Future<void> _pump(
  WidgetTester tester,
  Widget widget, {
  Size size = const Size(1280, 1100),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(widget);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('queue groups by kind, shows aging and search filters loaded',
      (tester) async {
    final fake = _queueFake();
    await _pump(
      tester,
      _harness(fake, [..._decide, 'analytics.view']),
    );
    expect(find.text('Message drafts · 2 shown'), findsOneWidget);
    expect(find.text('Proposal drafts · 1 shown'), findsOneWidget);
    expect(find.textContaining('3 awaiting'), findsOneWidget);
    expect(find.text('Waiting 9 days'), findsOneWidget);
    expect(find.text('Waiting 3h'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Dental');
    await tester.pumpAndSettle();
    expect(find.text('Dental Clinic'), findsOneWidget);
    expect(find.text('Bakery One'), findsNothing);
    expect(find.textContaining('of 3 in queue'), findsOneWidget);
  });

  testWidgets('view-only role sees no decision actions or bulk bar',
      (tester) async {
    await _pump(tester, _harness(_queueFake(), _viewOnly));
    expect(find.text('Bakery One'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Reject'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('Bulk decisions:'), findsNothing);
    expect(find.text('Review'), findsWidgets);
  });

  testWidgets('approve asks first, records note and never sends',
      (tester) async {
    final fake = _queueFake();
    await _pump(tester, _harness(fake, _decide));
    await tester.tap(find.text('Approve').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing is sent to the lead'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Looks good',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Approve'),
      ),
    );
    await tester.pumpAndSettle();

    expect(fake.decisions, [('message_draft', 'm1', 'Looks good')]);
    expect(find.text('Approved. Nothing was sent.'), findsOneWidget);
    expect(find.text('Bakery One'), findsNothing);
  });

  testWidgets('bulk approve reports per-item results, failures stay selected',
      (tester) async {
    final fake = _queueFake()..bulkFailIds = {'p1'};
    await _pump(tester, _harness(fake, _decide));
    await tester.tap(find.text('Select all shown'));
    await tester.pumpAndSettle();
    expect(find.text('3 selected'), findsOneWidget);

    await tester.tap(find.text('Approve 3'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Nothing is sent to the lead'),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Approve'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('2 succeeded, 1 failed'),
      findsOneWidget,
    );
    expect(find.text('Item already decided'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Dental Clinic'), findsOneWidget);
    expect(find.text('Bakery One'), findsNothing);
  });

  testWidgets('empty queue is an honest state', (tester) async {
    await _pump(tester, _harness(FakeOperationsRepository(), _decide));
    expect(find.text('Approval queue is empty'), findsOneWidget);
  });

  testWidgets('403 queue error is an honest state with retry', (tester) async {
    final forbidden = _queueFake()
      ..queueFailure = const ForbiddenFailure(
        'Your role lacks the approvals.view permission.',
      );
    await _pump(tester, _harness(forbidden, _decide));
    expect(find.text('No access'), findsOneWidget);
    forbidden.queueFailure = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Bakery One'), findsOneWidget);
  });

  testWidgets('message detail shows content, context and history diff',
      (tester) async {
    await _pump(
      tester,
      _harness(
        _queueFake(),
        _decide,
        initial: '/crm/operations/approvals/message_draft/m1',
      ),
    );
    expect(find.text('Bakery One'), findsWidgets);
    expect(
      find.text('Hello, this is the full draft body awaiting review.'),
      findsOneWidget,
    );
    expect(find.text('Lead context'), findsOneWidget);
    expect(find.text('Decision history'), findsOneWidget);
    expect(find.text('Shortened the opening'), findsOneWidget);
    expect(find.textContaining('Long opening → Short opening'), findsOneWidget);
    expect(
      find.textContaining('Approving only marks the draft approved'),
      findsOneWidget,
    );
  });

  testWidgets('edit surfaces server guardrail error, then saves',
      (tester) async {
    final fake = _queueFake()
      ..editFailure = const ValidationFailure(
        'Edited text violates pricing guardrails',
      );
    await _pump(
      tester,
      _harness(
        fake,
        _decide,
        initial: '/crm/operations/approvals/message_draft/m1',
      ),
    );
    await tester.tap(find.text('Edit draft'));
    await tester.pumpAndSettle();
    final bodyField = find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        )
        .last;
    await tester.enterText(bodyField, 'Updated draft body.');
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    // Dialog stays open with the server's validation message.
    expect(
      find.text('Edited text violates pricing guardrails'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsOneWidget);

    fake.editFailure = null;
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Updated draft body.'), findsOneWidget);
    expect(
      find.text('Draft updated and awaiting approval. Nothing was sent.'),
      findsOneWidget,
    );
  });

  testWidgets('proposal detail renders sections and edit creates new version',
      (tester) async {
    final fake = _queueFake();
    await _pump(
      tester,
      _harness(
        fake,
        _decide,
        initial: '/crm/operations/approvals/proposal_draft/p1',
      ),
    );
    expect(find.text('Grow online bookings'), findsOneWidget);
    expect(find.text('Website design'), findsOneWidget);
    expect(find.text('Scoped per project'), findsOneWidget);
    expect(find.textContaining('Approved range:'), findsOneWidget);
    expect(find.textContaining('No booking link listed'), findsOneWidget);
    expect(
      find.text('No decisions recorded yet. Edits, approvals and '
          'rejections will appear here as append-only audit events.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Edit draft'));
    await tester.pumpAndSettle();
    expect(find.textContaining('new proposal version'), findsOneWidget);
    await tester.tap(find.text('Save new version'));
    await tester.pumpAndSettle();
    expect(fake.proposalEdits, hasLength(1));
    // Services and evidence are sent back unchanged.
    final sentContent = fake.proposalEdits.single.$3;
    expect(sentContent['services'], isNotEmpty);
    expect(sentContent['evidence_citations'], isNotEmpty);
    expect(find.text('v3'), findsWidgets);
  });

  testWidgets('view-only detail explains the missing permission',
      (tester) async {
    await _pump(
      tester,
      _harness(
        _queueFake(),
        _viewOnly,
        initial: '/crm/operations/approvals/message_draft/m1',
      ),
    );
    expect(
      find.textContaining('approvals.decide permission'),
      findsOneWidget,
    );
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Edit draft'), findsNothing);
  });

  testWidgets('detail without approvals.view is an honest lock state',
      (tester) async {
    await _pump(
      tester,
      _harness(
        _queueFake(),
        const ['tasks.view'],
        initial: '/crm/operations/approvals/message_draft/m1',
      ),
    );
    expect(find.text('No access'), findsOneWidget);
    expect(find.textContaining('approvals.view'), findsOneWidget);
  });
}
