// Wave 43: staff meetings + proposals (groups 3/3 + 3/3).
// Payload-contract tests capture the exact method/path/body;
// widget tests prove customers fetch zero meeting/proposal
// calls, a session with only meetings.view or only
// proposals.view opens Operations with only that tab,
// view-only has no write buttons, proposals create/update
// gate separately, manage/create/update flows work, load-more
// passes page 1 for both lists, and stale load-more responses
// are discarded. Record-only: nothing is sent.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/meetings_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/proposals_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

OperationsRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return OperationsRepositoryImpl(
    OperationsRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _leadUuid = '11111111-1111-4111-8111-111111111111';

const _meetingJson = <String, Object?>{
  'id': 'meeting-1',
  'workspace_id': 'workspace-1',
  'lead_id': _leadUuid,
  'account_id': null,
  'contact_id': null,
  'opportunity_id': null,
  'title': 'Discovery call',
  'starts_at': '2026-12-30T09:00:00Z',
  'ends_at': '2026-12-30T10:00:00Z',
  'status': 'scheduled',
  'location': 'Video call',
  'notes': 'Bring pricing',
  'organizer_user_id': 'user-1',
  'created_at': '2026-12-29T10:00:00Z',
  'updated_at': '2026-12-29T10:00:00Z',
};

const _proposalJson = <String, Object?>{
  'id': 'proposal-1',
  'workspace_id': 'workspace-1',
  'opportunity_id': null,
  'lead_id': _leadUuid,
  'account_id': null,
  'service_code': 'seo-audit',
  'title': 'SEO audit proposal',
  'amount_usd': 2500,
  'status': 'draft',
  'valid_until': '2027-01-31',
  'notes': 'Whole USD',
  'created_by': 'user-1',
  'created_at': '2026-12-29T10:00:00Z',
  'updated_at': '2026-12-29T10:00:00Z',
};

AdminMeeting _meeting({
  String id = 'meeting-1',
  String status = 'scheduled',
  String? title = 'Discovery call',
}) => AdminMeeting(
  JsonRecord({..._meetingJson, 'id': id, 'status': status, 'title': title}),
);

AdminProposal _proposal({
  String id = 'proposal-1',
  String status = 'draft',
  String? title = 'SEO audit proposal',
}) => AdminProposal(
  JsonRecord({..._proposalJson, 'id': id, 'status': status, 'title': title}),
);

Widget _harness(
  FakeOperationsRepository repo, {
  required List<String> permissions,
  String tab = 'meetings',
  String roleKey = 'staff',
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(repo),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: roleKey,
          roleName: roleKey,
          permissions: [
            for (final key in permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: switch (tab) {
          'proposals' => const ProposalsAdminTab(),
          'operations' => const OperationsPage(),
          _ => const MeetingsAdminTab(),
        },
      ),
    ),
  );
}

void _tallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  test('meetings.view / proposals.view alone grant CRM access', () {
    for (final key in [Perm.meetingsView, Perm.proposalsView]) {
      final caps = Capabilities(
        roleKey: 'staff',
        roleName: 'staff',
        permissions: [GrantedPermission(key: key, scope: 'all')],
      );
      expect(caps.hasCrmAccess, isTrue, reason: key);
    }
  });

  group('payload contracts (capturing Dio adapter)', () {
    test('meetings list GET sends status/limit/offset query', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_meetingJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final result = await _repo(adapter)
          .meetings(status: 'scheduled', offset: 50);
      final meeting = result.valueOrNull!.items.single;
      expect(meeting.title, 'Discovery call');
      expect(meeting.startsAt!.toUtc(), DateTime.utc(2026, 12, 30, 9));
      expect(meeting.organizerUserId, 'user-1');
      final (method, url, _) = adapter.calls.single;
      expect(method, 'GET');
      expect(url, contains('/api/v1/meetings?'));
      expect(url, contains('status=scheduled'));
      expect(url, contains('limit=50'));
      expect(url, contains('offset=50'));
    });

    test(
      'meeting create POST sends CreateMeetingRequest, omits nulls',
      () async {
        final adapter = _CaptureAdapter()
          ..statusCode = 201
          ..responseBody = {'data': _meetingJson};
        final result = await _repo(adapter).createMeeting(
          MeetingInput(
            title: ' Discovery call ',
            startsAt: DateTime.utc(2026, 12, 30, 9),
            leadId: _leadUuid,
          ),
        );
        expect(result.valueOrNull!.status, 'scheduled');
        final (method, url, data) = adapter.calls.single;
        expect(method, 'POST');
        expect(url, endsWith('/api/v1/meetings'));
        expect(data, {
          'title': 'Discovery call',
          'starts_at': '2026-12-30T09:00:00.000Z',
          'lead_id': _leadUuid,
        });
      },
    );

    test(
      'meeting patch PATCH sends only patch fields, never link ids',
      () async {
        final adapter = _CaptureAdapter()
          ..responseBody = {'data': _meetingJson};
        final result = await _repo(adapter).patchMeeting(
          'meeting-1',
          MeetingInput(
            title: 'Discovery call',
            startsAt: DateTime.utc(2026, 12, 30, 9),
            endsAt: DateTime.utc(2026, 12, 30, 10),
            status: 'completed',
            location: ' Video call ',
            leadId: _leadUuid,
          ),
        );
        expect(result.valueOrNull!.id, 'meeting-1');
        final (method, url, data) = adapter.calls.single;
        expect(method, 'PATCH');
        expect(url, endsWith('/api/v1/meetings/meeting-1'));
        expect(data, {
          'title': 'Discovery call',
          'starts_at': '2026-12-30T09:00:00.000Z',
          'ends_at': '2026-12-30T10:00:00.000Z',
          'status': 'completed',
          'location': 'Video call',
        });
      },
    );

    test('proposals list GET sends status/limit/offset query', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_proposalJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final result = await _repo(adapter)
          .proposals(status: 'draft', offset: 50);
      final proposal = result.valueOrNull!.items.single;
      expect(proposal.title, 'SEO audit proposal');
      expect(proposal.amountUsd, 2500);
      expect(proposal.validUntil, '2027-01-31');
      final (method, url, _) = adapter.calls.single;
      expect(method, 'GET');
      expect(url, contains('/api/v1/proposals?'));
      expect(url, contains('status=draft'));
      expect(url, contains('limit=50'));
      expect(url, contains('offset=50'));
    });

    test(
      'proposal create POST sends CreateProposalRequest, omits nulls',
      () async {
        final adapter = _CaptureAdapter()
          ..statusCode = 201
          ..responseBody = {'data': _proposalJson};
        final result = await _repo(adapter).createProposal(
          const ProposalInput(title: ' SEO audit proposal ', leadId: _leadUuid),
        );
        expect(result.valueOrNull!.status, 'draft');
        final (method, url, data) = adapter.calls.single;
        expect(method, 'POST');
        expect(url, endsWith('/api/v1/proposals'));
        // amount_usd omitted until agreed; no sent state invented.
        expect(data, {'title': 'SEO audit proposal', 'lead_id': _leadUuid});
      },
    );

    test(
      'proposal patch PATCH sends only patch fields, never link ids',
      () async {
        final adapter = _CaptureAdapter()
          ..responseBody = {'data': _proposalJson};
        final result = await _repo(adapter).patchProposal(
          'proposal-1',
          const ProposalInput(
            title: 'SEO audit proposal',
            serviceCode: 'seo-audit',
            amountUsd: 2500,
            status: 'issued',
            validUntil: '2027-01-31',
            leadId: _leadUuid,
          ),
        );
        expect(result.valueOrNull!.id, 'proposal-1');
        final (method, url, data) = adapter.calls.single;
        expect(method, 'PATCH');
        expect(url, endsWith('/api/v1/proposals/proposal-1'));
        expect(data, {
          'title': 'SEO audit proposal',
          'service_code': 'seo-audit',
          'amount_usd': 2500,
          'status': 'issued',
          'valid_until': '2027-01-31',
        });
      },
    );

    test('meeting validation mirrors the schema', () {
      final starts = DateTime.utc(2026, 12, 30, 9);
      expect(
        MeetingInput(
          startsAt: starts,
          leadId: _leadUuid,
        ).validate(create: true),
        contains('Title'),
      );
      expect(
        const MeetingInput(
          title: 'Call',
          leadId: _leadUuid,
        ).validate(create: true),
        contains('Start'),
      );
      expect(
        MeetingInput(
          title: 'Call',
          startsAt: starts,
          endsAt: starts.subtract(const Duration(hours: 1)),
          leadId: _leadUuid,
        ).validate(create: true),
        contains('End time is before'),
      );
      expect(
        MeetingInput(
          title: 'Call',
          startsAt: starts,
          status: 'sent',
        ).validate(create: false),
        contains('scheduled, completed, cancelled or no_show'),
      );
      expect(
        MeetingInput(title: 'Call', startsAt: starts).validate(create: true),
        contains('lead, account, contact or opportunity'),
      );
      expect(
        MeetingInput(
          title: 'Call',
          startsAt: starts,
          leadId: 'lead-1',
        ).validate(create: true),
        contains('valid UUID'),
      );
      expect(
        MeetingInput(
          title: 'Call',
          startsAt: starts,
          status: 'no_show',
          contactId: _leadUuid,
        ).validate(create: true),
        isNull,
      );
      // Patch needs no link (links are create-only).
      expect(
        MeetingInput(title: 'Call', startsAt: starts).validate(create: false),
        isNull,
      );
    });

    test('proposal validation mirrors the schema', () {
      expect(
        const ProposalInput(leadId: _leadUuid).validate(create: true),
        contains('Title'),
      );
      expect(
        const ProposalInput(
          title: 'Quote',
          amountUsd: -5,
          leadId: _leadUuid,
        ).validate(create: true),
        contains('whole USD'),
      );
      expect(
        const ProposalInput(
          title: 'Quote',
          status: 'sent',
        ).validate(create: false),
        contains('draft, issued, accepted, rejected, expired or withdrawn'),
      );
      expect(
        const ProposalInput(
          title: 'Quote',
          validUntil: '31-01-2027',
        ).validate(create: false),
        contains('YYYY-MM-DD'),
      );
      expect(
        const ProposalInput(title: 'Quote').validate(create: true),
        contains('opportunity, lead or account'),
      );
      expect(
        const ProposalInput(
          title: 'Quote',
          accountId: 'account-1',
        ).validate(create: true),
        contains('valid UUID'),
      );
      expect(
        const ProposalInput(
          title: 'Quote',
          amountUsd: 0,
          status: 'withdrawn',
          validUntil: '2027-01-31',
          opportunityId: _leadUuid,
        ).validate(create: true),
        isNull,
      );
      expect(
        const ProposalInput(title: 'Quote').validate(create: false),
        isNull,
      );
    });
  });

  group('widget gating and flows', () {
    testWidgets('customer fetches zero meeting/proposal calls', (tester) async {
      final repo = FakeOperationsRepository()
        ..meetingItems = [_meeting()]
        ..proposalItems = [_proposal()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const ['customer.billing.view'],
          tab: 'operations',
          roleKey: 'customer',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meetings'), findsNothing);
      expect(find.text('Proposals'), findsNothing);
      expect(repo.meetingListCalls, 0);
      expect(repo.proposalListCalls, 0);
      expect(repo.createdMeetings, isEmpty);
      expect(repo.createdProposals, isEmpty);
    });

    testWidgets('only meetings.view opens Operations with only that tab', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..meetingItems = [_meeting()]
        ..proposalItems = [_proposal()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.meetingsView],
          tab: 'operations',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meetings'), findsWidgets);
      expect(find.text('Discovery call'), findsOneWidget);
      expect(find.text('Proposals'), findsNothing);
      expect(repo.meetingListCalls, 1);
      expect(repo.proposalListCalls, 0);
    });

    testWidgets('only proposals.view opens Operations with only that tab', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..meetingItems = [_meeting()]
        ..proposalItems = [_proposal()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView],
          tab: 'operations',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Proposals'), findsWidgets);
      expect(find.textContaining('SEO audit proposal'), findsOneWidget);
      expect(find.text('Meetings'), findsNothing);
      expect(repo.proposalListCalls, 1);
      expect(repo.meetingListCalls, 0);
    });

    testWidgets('view-only meetings: list renders, no write buttons', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()..meetingItems = [_meeting()];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.meetingsView]),
      );
      await tester.pumpAndSettle();
      expect(repo.meetingListCalls, 1);
      expect(find.text('Discovery call'), findsOneWidget);
      expect(
        find.textContaining('Recorded only — nothing is sent'),
        findsOneWidget,
      );
      expect(find.text('New meeting'), findsNothing);
      expect(find.byTooltip('Edit meeting'), findsNothing);
    });

    testWidgets('view-only proposals: list renders, no write buttons', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()..proposalItems = [_proposal()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.proposalListCalls, 1);
      expect(find.textContaining('SEO audit proposal'), findsOneWidget);
      expect(find.textContaining(r'$2,500'), findsOneWidget);
      expect(
        find.textContaining('Recorded only — nothing is sent'),
        findsOneWidget,
      );
      expect(find.text('New proposal'), findsNothing);
      expect(find.byTooltip('Edit proposal'), findsNothing);
    });

    testWidgets('proposals create and update gate separately', (tester) async {
      final repo = FakeOperationsRepository()..proposalItems = [_proposal()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView, Perm.proposalsCreate],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('New proposal'), findsOneWidget);
      expect(find.byTooltip('Edit proposal'), findsNothing);

      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView, Perm.proposalsUpdate],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('New proposal'), findsNothing);
      expect(find.byTooltip('Edit proposal'), findsOneWidget);
    });

    testWidgets('empty states are honest', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.meetingsView]),
      );
      await tester.pumpAndSettle();
      expect(find.text('No meetings'), findsOneWidget);

      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No proposals'), findsOneWidget);
    });

    testWidgets('error states show the failure verbatim', (tester) async {
      final repo = FakeOperationsRepository()
        ..meetingFailure = const ServerFailure('Meetings exploded verbatim')
        ..proposalFailure = const ServerFailure('Proposals exploded verbatim');
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.meetingsView]),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Meetings exploded verbatim'), findsWidgets);

      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Proposals exploded verbatim'), findsWidgets);
    });

    testWidgets('status chips refilter through the server query', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..meetingItems = [
          _meeting(),
          _meeting(id: 'meeting-2', status: 'completed', title: 'Old call'),
        ]
        ..proposalItems = [
          _proposal(),
          _proposal(id: 'proposal-2', status: 'issued', title: 'Sent quote'),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.meetingsView]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Completed'));
      await tester.pumpAndSettle();
      expect(repo.meetingListCalls, 2);
      expect(find.text('Old call'), findsOneWidget);
      expect(find.text('Discovery call'), findsNothing);

      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Issued'));
      await tester.pumpAndSettle();
      expect(repo.proposalListCalls, 2);
      expect(find.textContaining('Sent quote'), findsOneWidget);
      expect(find.textContaining('SEO audit proposal'), findsNothing);
    });

    testWidgets('load more reaches meetings past page 1', (tester) async {
      final repo = FakeOperationsRepository()
        ..meetingItems = [
          for (var i = 0; i < 55; i++)
            _meeting(id: 'meeting-$i', title: 'Meeting $i'),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.meetingsView]),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more meetings'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Load more meetings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more meetings'));
      await tester.pumpAndSettle();
      expect(repo.meetingListCalls, 2);
      expect(find.text('Load more meetings'), findsNothing);
    });

    testWidgets('load more reaches proposals past page 1', (tester) async {
      final repo = FakeOperationsRepository()
        ..proposalItems = [
          for (var i = 0; i < 55; i++)
            _proposal(id: 'proposal-$i', title: 'Proposal $i'),
        ];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more proposals'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Load more proposals'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more proposals'));
      await tester.pumpAndSettle();
      expect(repo.proposalListCalls, 2);
      expect(find.text('Load more proposals'), findsNothing);
    });

    testWidgets('stale meeting load-more is discarded on filter change', (
      tester,
    ) async {
      final gate = Completer<void>();
      final repo = FakeOperationsRepository()
        ..meetingLoadMoreGate = gate
        ..meetingItems = [
          for (var i = 0; i < 55; i++)
            _meeting(id: 'meeting-$i', title: 'Meeting $i'),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.meetingsView]),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more meetings'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Load more meetings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more meetings'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Completed'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Completed'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Completed'));
      await tester.pumpAndSettle();
      expect(find.text('No meetings'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('No meetings'), findsOneWidget);
      expect(find.text('Meeting 54'), findsNothing);
    });

    testWidgets('stale proposal load-more is discarded on filter change', (
      tester,
    ) async {
      final gate = Completer<void>();
      final repo = FakeOperationsRepository()
        ..proposalLoadMoreGate = gate
        ..proposalItems = [
          for (var i = 0; i < 55; i++)
            _proposal(id: 'proposal-$i', title: 'Proposal $i'),
        ];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more proposals'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Load more proposals'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more proposals'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Issued'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Issued'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Issued'));
      await tester.pumpAndSettle();
      expect(find.text('No proposals'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('No proposals'), findsOneWidget);
      expect(find.textContaining('Proposal 54'), findsNothing);
    });

    testWidgets(
      'manage: create meeting validates link and UUID, then creates',
      (tester) async {
        _tallSurface(tester);
        final repo = FakeOperationsRepository();
        await tester.pumpWidget(
          _harness(
            repo,
            permissions: const [Perm.meetingsView, Perm.meetingsManage],
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('New meeting'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Title *'),
          'Growth call',
        );
        await tester.tap(find.text('Create meeting'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('lead, account, contact or opportunity'),
          findsOneWidget,
        );
        expect(repo.createdMeetings, isEmpty);
        await tester.enterText(
          find.widgetWithText(TextField, 'Lead ID'),
          'lead-1',
        );
        await tester.tap(find.text('Create meeting'));
        await tester.pumpAndSettle();
        expect(find.textContaining('valid UUID'), findsOneWidget);
        expect(repo.createdMeetings, isEmpty);
        await tester.enterText(
          find.widgetWithText(TextField, 'Lead ID'),
          _leadUuid,
        );
        await tester.tap(find.text('Create meeting'));
        await tester.pumpAndSettle();
        expect(repo.createdMeetings.single.title, 'Growth call');
        expect(repo.createdMeetings.single.leadId, _leadUuid);
        expect(repo.createdMeetings.single.startsAt, isNotNull);
        expect(find.text('Growth call'), findsOneWidget);
      },
    );

    testWidgets('manage: edit meeting title and status', (tester) async {
      _tallSurface(tester);
      final repo = FakeOperationsRepository()..meetingItems = [_meeting()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.meetingsView, Perm.meetingsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit meeting'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Title *'),
        'Discovery call (moved)',
      );
      await tester.tap(find.text('Scheduled').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completed').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save meeting'));
      await tester.pumpAndSettle();
      expect(repo.patchedMeetings.single.$1, 'meeting-1');
      expect(repo.patchedMeetings.single.$2.title, 'Discovery call (moved)');
      expect(repo.patchedMeetings.single.$2.status, 'completed');
      expect(find.text('Discovery call (moved)'), findsOneWidget);
    });

    testWidgets('create: create proposal validates link, then creates', (
      tester,
    ) async {
      _tallSurface(tester);
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView, Perm.proposalsCreate],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('New proposal'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Title *'),
        'Growth proposal',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount (whole USD, optional)'),
        '4000',
      );
      await tester.tap(find.text('Create proposal'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('opportunity, lead or account'),
        findsOneWidget,
      );
      expect(repo.createdProposals, isEmpty);
      await tester.enterText(
        find.widgetWithText(TextField, 'Lead ID'),
        _leadUuid,
      );
      await tester.tap(find.text('Create proposal'));
      await tester.pumpAndSettle();
      expect(repo.createdProposals.single.title, 'Growth proposal');
      expect(repo.createdProposals.single.amountUsd, 4000);
      expect(repo.createdProposals.single.leadId, _leadUuid);
      expect(find.textContaining('Growth proposal'), findsOneWidget);
    });

    testWidgets('update: edit proposal amount and status', (tester) async {
      _tallSurface(tester);
      final repo = FakeOperationsRepository()..proposalItems = [_proposal()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.proposalsView, Perm.proposalsUpdate],
          tab: 'proposals',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit proposal'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount (whole USD, optional)'),
        '3000',
      );
      await tester.tap(find.text('Draft').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Issued').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save proposal'));
      await tester.pumpAndSettle();
      expect(repo.patchedProposals.single.$1, 'proposal-1');
      expect(repo.patchedProposals.single.$2.amountUsd, 3000);
      expect(repo.patchedProposals.single.$2.status, 'issued');
      expect(find.textContaining(r'$3,000'), findsOneWidget);
    });
  });
}
