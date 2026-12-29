// Wave 42: staff conversations (group 4/4). Payload-contract
// tests capture the exact method/path/body; widget tests
// prove customers fetch zero conversation calls, view-only
// has no write buttons, manage can create/record, load-more
// passes page 1 for conversations and messages, stale
// load-more responses are discarded, and cancelling the
// record confirmation never calls the API. Record-only:
// nothing is sent.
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
import 'package:leadtend_app/features/crm_operations/presentation/pages/conversations_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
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

const _conversationJson = <String, Object?>{
  'id': 'conversation-1',
  'lead_id': _leadUuid,
  'account_id': null,
  'contact_id': null,
  'opportunity_id': null,
  'channel': 'whatsapp',
  'subject': 'Pricing follow-up',
  'status': 'open',
  'last_message_at': '2026-12-28T10:00:00Z',
  'created_at': '2026-12-27T10:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
  'message_count': 2,
};

const _messageJson = <String, Object?>{
  'id': 'message-1',
  'conversation_id': 'conversation-1',
  'template_id': null,
  'direction': 'outbound',
  'channel': 'whatsapp',
  'subject': 'Pricing',
  'body': 'Sent the quote details.',
  'status': 'recorded',
  'occurred_at': '2026-12-28T10:00:00Z',
  'author_user_id': 'user-1',
  'created_at': '2026-12-28T10:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
};

AdminConversation _conversation({
  String id = 'conversation-1',
  String status = 'open',
  String? subject = 'Pricing follow-up',
}) => AdminConversation(
  JsonRecord({
    ..._conversationJson,
    'id': id,
    'status': status,
    'subject': subject,
  }),
);

ConversationMessage _message({
  String id = 'message-1',
  String conversationId = 'conversation-1',
  String body = 'Sent the quote details.',
}) => ConversationMessage(
  JsonRecord({
    ..._messageJson,
    'id': id,
    'conversation_id': conversationId,
    'body': body,
  }),
);

Widget _harness(
  FakeOperationsRepository repo, {
  required List<String> permissions,
  bool operationsPage = false,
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
        body: operationsPage
            ? const OperationsPage()
            : const ConversationsAdminTab(),
      ),
    ),
  );
}

void main() {
  test('conversations.view alone grants CRM access (review fix)', () {
    const caps = Capabilities(
      roleKey: 'staff',
      roleName: 'staff',
      permissions: [
        GrantedPermission(key: Perm.conversationsView, scope: 'all'),
      ],
    );
    expect(caps.hasCrmAccess, isTrue);
  });

  group('payload contracts (capturing Dio adapter)', () {
    test('list GET sends status/limit/offset query', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_conversationJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final result = await _repo(adapter)
          .conversations(status: 'open', offset: 50);
      expect(result.valueOrNull!.items.single.subject, 'Pricing follow-up');
      expect(result.valueOrNull!.items.single.messageCount, 2);
      final (method, url, _) = adapter.calls.single;
      expect(method, 'GET');
      expect(url, contains('/api/v1/conversations?'));
      expect(url, contains('status=open'));
      expect(url, contains('limit=50'));
      expect(url, contains('offset=50'));
    });

    test('create POST sends CreateConversationRequest, omits nulls', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 201
        ..responseBody = {'data': _conversationJson};
      final result = await _repo(adapter).createConversation(
        const ConversationInput(
          channel: 'whatsapp',
          subject: ' Pricing follow-up ',
          leadId: _leadUuid,
        ),
      );
      expect(result.valueOrNull!.channel, 'whatsapp');
      final (method, url, data) = adapter.calls.single;
      expect(method, 'POST');
      expect(url, endsWith('/api/v1/conversations'));
      expect(data, {
        'channel': 'whatsapp',
        'subject': 'Pricing follow-up',
        'lead_id': _leadUuid,
      });
    });

    test('messages GET hits the conversation messages path', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_messageJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final result = await _repo(adapter)
          .conversationMessages('conversation-1');
      expect(result.valueOrNull!.items.single.body, 'Sent the quote details.');
      final (method, url, _) = adapter.calls.single;
      expect(method, 'GET');
      expect(url, contains('/api/v1/conversations/conversation-1/messages?'));
      expect(url, contains('limit=50'));
      expect(url, contains('offset=0'));
    });

    test('record POST sends CreateMessageRequest, omits nulls', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 201
        ..responseBody = {'data': _messageJson};
      final result = await _repo(adapter).recordConversationMessage(
        'conversation-1',
        const MessageInput(
          direction: 'outbound',
          body: ' Sent the quote details. ',
          status: 'approved',
        ),
      );
      expect(result.valueOrNull!.status, 'recorded');
      final (method, url, data) = adapter.calls.single;
      expect(method, 'POST');
      expect(url, endsWith('/api/v1/conversations/conversation-1/messages'));
      expect(data, {
        'direction': 'outbound',
        'body': 'Sent the quote details.',
        'status': 'approved',
      });
    });

    test('conversation validation mirrors the schema', () {
      expect(
        const ConversationInput(leadId: _leadUuid).validate(),
        contains('channel'),
      );
      expect(
        const ConversationInput(
          channel: 'carrier_pigeon',
          leadId: _leadUuid,
        ).validate(),
        contains('channel'),
      );
      expect(
        const ConversationInput(channel: 'email').validate(),
        contains('lead, account, contact or opportunity'),
      );
      expect(
        const ConversationInput(channel: 'email', leadId: 'lead-1').validate(),
        contains('valid UUID'),
      );
      expect(
        const ConversationInput(
          channel: 'in_person',
          opportunityId: _leadUuid,
        ).validate(),
        isNull,
      );
    });

    test('message validation mirrors the schema', () {
      expect(const MessageInput(body: 'Hi').validate(), contains('direction'));
      expect(
        const MessageInput(direction: 'sideways', body: 'Hi').validate(),
        contains('direction'),
      );
      expect(
        const MessageInput(direction: 'inbound', body: '  ').validate(),
        contains('body'),
      );
      expect(
        const MessageInput(
          direction: 'inbound',
          body: 'Hi',
          status: 'sent',
        ).validate(),
        contains('recorded, draft, approved or discarded'),
      );
      expect(
        const MessageInput(
          direction: 'internal_note',
          body: 'Hi',
          channel: 'smoke_signal',
        ).validate(),
        contains('channel'),
      );
      expect(
        const MessageInput(direction: 'outbound', body: 'Hi').validate(),
        isNull,
      );
    });
  });

  group('widget gating and flows', () {
    testWidgets('customer fetches zero conversation calls', (tester) async {
      final repo = FakeOperationsRepository()
        ..conversationItems = [_conversation()]
        ..messageItems = [_message()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const ['customer.billing.view'],
          operationsPage: true,
          roleKey: 'customer',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Conversations'), findsNothing);
      expect(repo.conversationListCalls, 0);
      expect(repo.messageListCalls, 0);
      expect(repo.createdConversations, isEmpty);
      expect(repo.recordedMessages, isEmpty);
    });

    testWidgets('view-only: list and messages render, no write buttons', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..conversationItems = [_conversation()]
        ..messageItems = [_message()];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.conversationsView]),
      );
      await tester.pumpAndSettle();
      expect(repo.conversationListCalls, 1);
      expect(find.text('Pricing follow-up'), findsOneWidget);
      expect(find.textContaining('2 messages'), findsOneWidget);
      expect(find.text('New conversation'), findsNothing);
      await tester.tap(find.text('Pricing follow-up'));
      await tester.pumpAndSettle();
      expect(repo.messageListCalls, 1);
      expect(find.textContaining('Sent the quote details.'), findsOneWidget);
      expect(find.text('Record message'), findsNothing);
    });

    testWidgets('empty states are honest', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.conversationsView]),
      );
      await tester.pumpAndSettle();
      expect(find.text('No conversations'), findsOneWidget);
    });

    testWidgets('error state shows the failure verbatim', (tester) async {
      final repo = FakeOperationsRepository()
        ..conversationFailure = const ServerFailure(
          'Conversations exploded verbatim',
        );
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.conversationsView]),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Conversations exploded verbatim'),
        findsWidgets,
      );
    });

    testWidgets('status chip refilters through the server query', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..conversationItems = [
          _conversation(),
          _conversation(
            id: 'conversation-2',
            status: 'closed',
            subject: 'Old thread',
          ),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.conversationsView]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Closed'));
      await tester.pumpAndSettle();
      expect(repo.conversationListCalls, 2);
      expect(find.text('Old thread'), findsOneWidget);
      expect(find.text('Pricing follow-up'), findsNothing);
    });

    testWidgets('load more reaches conversations past page 1', (tester) async {
      final repo = FakeOperationsRepository()
        ..conversationItems = [
          for (var i = 0; i < 55; i++)
            _conversation(id: 'conversation-$i', subject: 'Thread $i'),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.conversationsView]),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more conversations'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Load more conversations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more conversations'));
      await tester.pumpAndSettle();
      expect(repo.conversationListCalls, 2);
      expect(find.text('Load more conversations'), findsNothing);
    });

    testWidgets('stale load-more is discarded on filter change', (
      tester,
    ) async {
      final gate = Completer<void>();
      final repo = FakeOperationsRepository()
        ..conversationLoadMoreGate = gate
        ..conversationItems = [
          for (var i = 0; i < 55; i++)
            _conversation(id: 'conversation-$i', subject: 'Thread $i'),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.conversationsView]),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more conversations'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Load more conversations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more conversations'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Closed'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Closed'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Closed'));
      await tester.pumpAndSettle();
      expect(find.text('No conversations'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('No conversations'), findsOneWidget);
      expect(find.text('Thread 54'), findsNothing);
    });

    testWidgets('load more reaches messages past page 1', (tester) async {
      final repo = FakeOperationsRepository()
        ..conversationItems = [_conversation()]
        ..messageItems = [
          for (var i = 0; i < 55; i++)
            _message(id: 'message-$i', body: 'Message body $i'),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.conversationsView]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pricing follow-up'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more messages'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Load more messages'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more messages'));
      await tester.pumpAndSettle();
      expect(repo.messageListCalls, 2);
      expect(find.text('Load more messages'), findsNothing);
    });

    testWidgets('manage: create validates link and UUID, then creates', (
      tester,
    ) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.conversationsView, Perm.conversationsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('New conversation'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Subject'),
        'Growth thread',
      );
      await tester.tap(find.text('Create conversation'));
      await tester.pumpAndSettle();
      expect(find.textContaining('lead, account, contact'), findsOneWidget);
      expect(repo.createdConversations, isEmpty);
      await tester.enterText(
        find.widgetWithText(TextField, 'Lead ID (UUID) *'),
        'lead-1',
      );
      await tester.tap(find.text('Create conversation'));
      await tester.pumpAndSettle();
      expect(find.textContaining('valid UUID'), findsOneWidget);
      expect(repo.createdConversations, isEmpty);
      await tester.enterText(
        find.widgetWithText(TextField, 'Lead ID (UUID) *'),
        _leadUuid,
      );
      await tester.tap(find.text('Create conversation'));
      await tester.pumpAndSettle();
      expect(repo.createdConversations.single.channel, 'email');
      expect(repo.createdConversations.single.subject, 'Growth thread');
      expect(repo.createdConversations.single.leadId, _leadUuid);
      expect(find.text('Growth thread'), findsOneWidget);
    });

    testWidgets('manage: record confirm-cancel never calls, confirm once', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..conversationItems = [_conversation()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.conversationsView, Perm.conversationsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pricing follow-up'));
      await tester.pumpAndSettle();
      expect(find.text('No messages recorded'), findsOneWidget);

      Future<void> openRecordForm() async {
        await tester.tap(find.text('Record message'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Body *'),
          'Called about pricing.',
        );
        await tester.tap(find.text('Review'));
        await tester.pumpAndSettle();
        expect(find.text('Record this message?'), findsOneWidget);
        expect(
          find.textContaining('Recorded only — nothing is sent'),
          findsWidgets,
        );
      }

      await openRecordForm();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.recordedMessages, isEmpty);

      await openRecordForm();
      await tester.tap(find.text('Record message').last);
      await tester.pumpAndSettle();
      expect(repo.recordedMessages.length, 1);
      expect(repo.recordedMessages.single.$1, 'conversation-1');
      expect(repo.recordedMessages.single.$2.body, 'Called about pricing.');
      expect(repo.recordedMessages.single.$2.direction, 'outbound');
      expect(find.textContaining('Called about pricing.'), findsOneWidget);
    });
  });
}
