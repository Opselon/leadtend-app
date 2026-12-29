// Wave 47: negotiation depth — session, event recording, assist,
// simulation, board. Payload-contract tests capture exact
// method/path/query/body; widget tests prove permission gating
// (zero fetch without the key), honesty copy, board filter +
// load-more + stale-response guard.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/negotiation_board_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_negotiation_depth.dart';
import 'package:material_ui/material_ui.dart' hide Page;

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

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(baseUrl: 'https://leadtend.tech', validateStatus: (_) => true),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(dio: dio, cookieStore: SecureCookieStore());
}

const _sessionJson = <String, Object?>{
  'id': 's1',
  'workspace_id': 'w1',
  'lead_id': 'lead-1',
  'context_summary': 'Alpha Bakery — negotiation stage: negotiating.',
  'summary': {
    'stage': 'negotiating',
    'objections': ['Price too high'],
    'last_lead_reply_excerpt': 'Can you do better on price?',
  },
  'event_count': 3,
  'last_event_at': '2026-12-28T10:00:00Z',
  'next_best_action': {
    'lead_id': 'lead-1',
    'stage': 'negotiating',
    'code': 'reply',
    'title': 'Reply to objection',
    'detail': 'Address the price objection',
    'priority': 'high',
  },
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
};

NegotiationSession _session() =>
    const NegotiationSession(JsonRecord(_sessionJson));

NegotiationBoard _board({
  required List<NegotiationBoardEntry> items,
  required int total,
}) => NegotiationBoard({
  'items': [for (final item in items) item.fields],
  'total': total,
  'limit': 50,
  'offset': 0,
  'stage_counts': [
    {'stage': 'negotiating', 'count': 51},
    {'stage': 'won', 'count': 2},
  ],
});

NegotiationBoardEntry _entry(String id, String name, String stage) =>
    NegotiationBoardEntry({
      'lead_id': id,
      'business_name': name,
      'city': 'Austin',
      'category': 'Bakery',
      'stage': stage,
      'do_not_contact': false,
    });

final class _FakeLeads extends Fake implements LeadsRepository {
  int sessionCalls = 0;
  int startCalls = 0;
  int boardCalls = 0;
  bool hasSession = true;
  final List<(String?, int)> boardQueries = [];
  Completer<Result<NegotiationBoard>>? pendingBoard;
  (String, String)? recordedEvent;

  @override
  Future<Result<NegotiationSession?>> negotiationSession(String id) async {
    sessionCalls++;
    return Ok(hasSession ? _session() : null);
  }

  @override
  Future<Result<NegotiationSession>> startNegotiationSession(String id) async {
    startCalls++;
    hasSession = true;
    return Ok(_session());
  }

  @override
  Future<Result<NegotiationEvent>> recordNegotiationEvent(
    String id, {
    required String kind,
    required String body,
  }) async {
    recordedEvent = (kind, body);
    return const Ok(
      NegotiationEvent(
        JsonRecord({
          'id': 'e1',
          'kind': 'operator_note',
          'actor_type': 'operator',
          'body': 'Called owner',
          'created_at': '2026-12-29T00:00:00Z',
        }),
      ),
    );
  }

  @override
  Future<Result<NegotiationAssist>> negotiationAssist(
    String id, {
    String? focus,
    String? channel,
  }) async => const Ok(
    NegotiationAssist({
      'objection_suggestions': [
        {
          'objection': 'Price too high',
          'response_angle': 'Anchor on monthly value',
          'evidence': 'Rating 4.8 with no website',
        },
      ],
      'next_best_action': {
        'lead_id': 'lead-1',
        'stage': 'negotiating',
        'code': 'reply',
        'title': 'Reply to objection',
        'detail': 'Address the price objection',
        'priority': 'high',
      },
      'draft': {
        'id': 'd1',
        'channel': 'email',
        'subject': 'Re: pricing',
        'body': 'Draft body, not sent.',
        'status': 'awaiting_approval',
        'generation_source': 'template',
        'origin': 'negotiation_reply',
        'created_at': '2026-12-29T00:00:00Z',
        'updated_at': '2026-12-29T00:00:00Z',
      },
      'generation_source': 'template',
      'guardrails_applied': ['no_unapproved_price'],
      'simulation': false,
    }),
  );

  @override
  Future<Result<NegotiationSimulation>> negotiationSimulate(
    String id, {
    required String scenario,
    int? turns,
  }) async => Ok(
    NegotiationSimulation({
      'simulation': true,
      'label': 'Simulation',
      'scenario': scenario,
      'turns': [
        {'speaker': 'simulated_lead', 'text': 'Too expensive.'},
        {'speaker': 'simulated_operator', 'text': 'What budget works?'},
      ],
      'coaching_notes': ['Ask about budget earlier'],
      'generation_source': 'template',
      'persisted': false,
    }),
  );

  @override
  Future<Result<NegotiationBoard>> negotiationBoard({
    String? stage,
    int limit = 50,
    int offset = 0,
  }) {
    boardCalls++;
    boardQueries.add((stage, offset));
    final pending = pendingBoard;
    if (pending != null) {
      pendingBoard = null;
      return pending.future;
    }
    if (stage == 'won') {
      return Future.value(
        Ok(_board(items: [_entry('lead-9', 'Won Bakery', 'won')], total: 1)),
      );
    }
    if (offset == 0) {
      return Future.value(
        Ok(
          _board(
            items: [
              for (var i = 0; i < 50; i++)
                _entry('lead-$i', 'Bakery $i', 'negotiating'),
            ],
            total: 51,
          ),
        ),
      );
    }
    return Future.value(
      Ok(
        _board(
          items: [_entry('lead-50', 'Bakery 50', 'negotiating')],
          total: 51,
        ),
      ),
    );
  }
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'Staff',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _depthHarness(_FakeLeads repo, List<String> keys) => ProviderScope(
  retry: noProviderRetry,
  overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: NegotiationDepth(leadId: 'lead-1', capabilities: _caps(keys)),
      ),
    ),
  ),
);

Widget _boardHarness(_FakeLeads repo, List<String> keys) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    leadsRepositoryProvider.overrideWithValue(repo),
    capabilitiesProvider.overrideWithValue(_caps(keys)),
  ],
  child: MaterialApp.router(
    theme: LtTheme.dark(),
    routerConfig: GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: NegotiationBoardPage()),
        ),
        GoRoute(
          path: '/crm/leads/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Lead ${state.pathParameters['id']}')),
        ),
      ],
    ),
  ),
);

void main() {
  group('payload contracts', () {
    LeadsRepositoryImpl repo(_CaptureAdapter adapter) =>
        LeadsRepositoryImpl(LeadsRemoteDataSource(_api(adapter)));

    test('get session exact path, 404 is honest null', () async {
      final adapter = _CaptureAdapter()..responseBody = _sessionJson;
      final result = await repo(adapter).negotiationSession('lead-1');
      final session = result.fold((s) => s, (f) => throw f);
      expect(session?.eventCount, 3);
      expect(session?.objections, ['Price too high']);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/negotiation/session',
      );

      final missing = _CaptureAdapter()
        ..statusCode = 404
        ..responseBody = {'error': 'no negotiation session'};
      final nullResult = await repo(missing).negotiationSession('lead-1');
      expect(nullResult.fold((s) => s, (f) => throw f), isNull);
    });

    test('start session posts with no body', () async {
      final adapter = _CaptureAdapter()..responseBody = _sessionJson;
      final result = await repo(adapter).startNegotiationSession('lead-1');
      expect(result.fold((s) => s.id, (f) => throw f), 's1');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/negotiation/session',
      );
    });

    test('record event exact body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'id': 'e1',
          'lead_id': 'lead-1',
          'session_id': 's1',
          'kind': 'objection',
          'actor_type': 'operator',
          'body': 'Price too high',
          'structured': <String, Object?>{},
          'created_at': '2026-12-29T00:00:00Z',
        };
      final result = await repo(adapter).recordNegotiationEvent(
        'lead-1',
        kind: 'objection',
        body: 'Price too high',
      );
      expect(result.fold((e) => e.kind, (f) => throw f), 'objection');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/negotiation/events',
      );
      expect(adapter.calls.single.$3, {
        'kind': 'objection',
        'body': 'Price too high',
      });
    });

    test('assist exact body, draft parsed as awaiting approval', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'objection_suggestions': [
            {
              'objection': 'Price',
              'response_angle': 'Value',
              'evidence': 'Reviews',
            },
          ],
          'next_best_action': {
            'lead_id': 'lead-1',
            'stage': 'negotiating',
            'code': 'reply',
            'title': 'Reply',
            'detail': 'Reply now',
            'priority': 'high',
          },
          'draft': {
            'id': 'd1',
            'channel': 'whatsapp',
            'body': 'Draft',
            'status': 'awaiting_approval',
            'generation_source': 'template',
            'origin': 'negotiation_reply',
            'created_at': '2026-12-29T00:00:00Z',
            'updated_at': '2026-12-29T00:00:00Z',
          },
          'generation_source': 'template',
          'guardrails_applied': ['no_unapproved_price'],
          'simulation': false,
        };
      final result = await repo(adapter)
          .negotiationAssist('lead-1', focus: 'price', channel: 'whatsapp');
      final assist = result.fold((a) => a, (f) => throw f);
      expect(assist.simulation, isFalse);
      expect(assist.draft.awaitingApproval, isTrue);
      expect(adapter.calls.single.$3, {
        'focus': 'price',
        'channel': 'whatsapp',
      });
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/negotiation/assist',
      );
    });

    test('simulate exact body, labelled and not persisted', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'simulation': true,
          'label': 'Simulation',
          'scenario': 'Price pushback',
          'turns': [
            {'speaker': 'simulated_lead', 'text': 'Too much'},
          ],
          'coaching_notes': ['Stay calm'],
          'generation_source': 'template',
          'persisted': false,
        };
      final result = await repo(adapter)
          .negotiationSimulate('lead-1', scenario: 'Price pushback', turns: 4);
      final sim = result.fold((s) => s, (f) => throw f);
      expect(sim.simulation, isTrue);
      expect(sim.persisted, isFalse);
      expect(sim.turns.single.isLead, isTrue);
      expect(adapter.calls.single.$3, {
        'scenario': 'Price pushback',
        'turns': 4,
      });
    });

    test('board exact query and stage counts', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [
            {
              'lead_id': 'lead-1',
              'business_name': 'Alpha Bakery',
              'stage': 'negotiating',
              'do_not_contact': true,
            },
          ],
          'total': 1,
          'limit': 25,
          'offset': 50,
          'stage_counts': [
            {'stage': 'negotiating', 'count': 1},
            {'stage': 'won', 'count': 2},
          ],
        };
      final result = await repo(adapter)
          .negotiationBoard(stage: 'negotiating', limit: 25, offset: 50);
      final board = result.fold((b) => b, (f) => throw f);
      expect(board.items.single.doNotContact, isTrue);
      expect(board.allStagesTotal, 3);
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/negotiation/board'
        '?stage=negotiating&limit=25&offset=50',
      );
    });
  });

  group('lead negotiation depth', () {
    testWidgets('view-only: session shown, simulate only', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(_depthHarness(repo, [Perm.negotiationView]));
      await tester.pumpAndSettle();
      expect(repo.sessionCalls, 1);
      expect(find.textContaining('Alpha Bakery'), findsWidgets);
      expect(find.text('Price too high'), findsOneWidget);
      expect(find.byKey(const Key('negotiation-simulate')), findsOneWidget);
      expect(find.byKey(const Key('negotiation-record-event')), findsNothing);
      expect(find.byKey(const Key('negotiation-assist')), findsNothing);
      expect(find.byKey(const Key('negotiation-start-session')), findsNothing);
    });

    testWidgets('no session: honest empty, start creates via POST', (
      tester,
    ) async {
      final repo = _FakeLeads()..hasSession = false;
      await tester.pumpWidget(
        _depthHarness(repo, [Perm.negotiationView, Perm.negotiationUpdate]),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No negotiation session for this lead yet'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('negotiation-start-session')));
      await tester.pumpAndSettle();
      expect(repo.startCalls, 1);
      expect(find.textContaining('Alpha Bakery'), findsWidgets);
    });

    testWidgets('record event sends kind+body, says nothing sent', (
      tester,
    ) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(
        _depthHarness(repo, [Perm.negotiationView, Perm.negotiationUpdate]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('negotiation-record-event')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Internal record only'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('negotiation-event-body')),
        'Called owner',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Record event'));
      await tester.pumpAndSettle();
      expect(repo.recordedEvent, ('operator_note', 'Called owner'));
      expect(find.text('Event recorded. Nothing was sent.'), findsOneWidget);
    });

    testWidgets('assist shows suggestions and unsent draft', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(
        _depthHarness(repo, [Perm.negotiationView, Perm.negotiationUpdate]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('negotiation-assist')));
      await tester.pumpAndSettle();
      expect(find.textContaining('approval queue'), findsWidgets);
      await tester.tap(find.widgetWithText(FilledButton, 'Get assist'));
      await tester.pumpAndSettle();
      expect(find.text('Assist suggestions'), findsOneWidget);
      expect(find.textContaining('it was not sent'), findsOneWidget);
      expect(find.text('Draft body, not sent.'), findsOneWidget);
    });

    testWidgets('simulate is labelled rehearsal, not saved', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(_depthHarness(repo, [Perm.negotiationView]));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('negotiation-simulate')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('negotiation-simulate-scenario')),
        'Price pushback',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Run simulation'));
      await tester.pumpAndSettle();
      expect(find.text('Simulation — rehearsal only'), findsOneWidget);
      expect(find.text('Simulated lead'), findsOneWidget);
      expect(find.textContaining('not saved as conversation'), findsWidgets);
    });
  });

  group('negotiation board', () {
    testWidgets('customer without negotiation.view fetches nothing', (
      tester,
    ) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(_boardHarness(repo, const []));
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(repo.boardCalls, 0);
    });

    testWidgets('stage filter, counts, load-more', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(
        _boardHarness(repo, [Perm.negotiationView, Perm.leadsView]),
      );
      await tester.pumpAndSettle();
      expect(repo.boardQueries, [(null, 0)]);
      expect(find.text('All (53)'), findsOneWidget);
      expect(find.text('Negotiating (51)'), findsOneWidget);
      expect(find.text('Showing 50 of 51'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Load more leads'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Load more leads'));
      await tester.pumpAndSettle();
      expect(repo.boardQueries, [(null, 0), (null, 50)]);
      await tester.scrollUntilVisible(
        find.text('Bakery 50'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Bakery 50'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Won (2)'),
        -400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Won (2)'));
      await tester.pumpAndSettle();
      expect(repo.boardQueries.last, ('won', 0));
      expect(find.text('Won Bakery'), findsOneWidget);
    });

    testWidgets('stale board response is dropped', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(_boardHarness(repo, [Perm.negotiationView]));
      await tester.pumpAndSettle();
      final pending = Completer<Result<NegotiationBoard>>();
      repo.pendingBoard = pending;
      await tester.tap(find.widgetWithText(ChoiceChip, 'Won (2)'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, 'All (53)'));
      await tester.pumpAndSettle();
      pending.complete(
        Ok(_board(items: [_entry('lead-x', 'Stale Bakery', 'won')], total: 1)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stale Bakery'), findsNothing);
      expect(find.text('Bakery 0'), findsOneWidget);
    });

    testWidgets('entry opens lead only with leads.view', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(_boardHarness(repo, [Perm.negotiationView]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bakery 0'));
      await tester.pumpAndSettle();
      expect(find.text('Lead lead-0'), findsNothing);
    });
  });
}
