// Wave 55: mail delivery ledger (3 mail ops + step-up).
// Payload tests capture the exact method/path/query/body the
// real repository emits (verified against backend
// mail_delivery.rs + rbac_guard mail.view/mail.manage +
// middleware step-up gate; flat responses, no envelope).
// Widget tests prove permission gating with fetch counts:
// without mail.view the tab is absent and nothing is fetched;
// mail.view alone fetches once and shows no mutation actions;
// dispatch/retry need mail.manage and survive one
// step_up_required via the password/TOTP prompt.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/repositories/operations_repository.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/mail_admin_tab.dart';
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

OperationsRepository _repo(_CaptureAdapter adapter) {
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

const _listBody = <String, Object?>{
  'items': [
    {
      'id': 'm-1',
      'kind': 'invoice',
      'workspace_id': null,
      'recipient_user_id': null,
      'recipient_email': 'person@example.com',
      'subject': 'Your invoice is ready',
      'status': 'failed',
      'attempts': 3,
      'max_attempts': 5,
      'next_attempt_at': '2026-12-29T18:00:00Z',
      'last_error': 'smtp_timeout',
      'related_type': 'invoice',
      'related_id': null,
      'sent_at': null,
      'created_at': '2026-12-29T10:00:00Z',
      'updated_at': '2026-12-29T11:00:00Z',
    },
  ],
  'total': 1,
  'limit': 30,
  'offset': 0,
  'summary': {
    'queued': 2,
    'sending': 1,
    'sent': 40,
    'failed': 1,
    'not_configured': 0,
    'dead': 0,
    'smtp_configured': true,
    'encryption_configured': true,
  },
};

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: keys.isEmpty ? 'customer' : 'staff',
  roleName: 'Test',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

FakeOperationsRepository _fake() {
  final fake = FakeOperationsRepository();
  fake.mailPage = const MailOutboxPage(
    items: [
      MailOutboxItem({
        'id': 'm-1',
        'kind': 'invoice',
        'recipient_email': 'person@example.com',
        'subject': 'Your invoice is ready',
        'status': 'failed',
        'attempts': 3,
        'max_attempts': 5,
        'last_error': 'smtp_timeout',
        'created_at': '2026-12-29T10:00:00Z',
      }),
      MailOutboxItem({
        'id': 'm-2',
        'kind': 'password_reset',
        'recipient_email': 'other@example.com',
        'subject': 'Reset your password',
        'status': 'sent',
        'attempts': 1,
        'max_attempts': 5,
        'sent_at': '2026-12-29T09:00:00Z',
        'created_at': '2026-12-29T09:00:00Z',
      }),
    ],
    total: 2,
    limit: 30,
    offset: 0,
    summary: MailOutboxSummary({
      'queued': 0,
      'sending': 0,
      'sent': 1,
      'failed': 1,
      'not_configured': 0,
      'dead': 0,
      'smtp_configured': true,
      'encryption_configured': false,
    }),
  );
  return fake;
}

Widget _harness(FakeOperationsRepository fake, List<String> keys) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: const Scaffold(body: OperationsPage()),
    ),
  );
}

void main() {
  group('payload contract', () {
    test('list emits status/limit/offset and parses flat page', () async {
      final adapter = _CaptureAdapter()..responseBody = _listBody;
      final result = await _repo(adapter).mailOutbox(status: 'failed');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/mail-outbox'
        '?status=failed&limit=30&offset=0',
      );
      final page = result.valueOrNull!;
      expect(page.total, 1);
      expect(page.items.single.recipientEmail, 'person@example.com');
      expect(page.items.single.canRetry, isTrue);
      expect(page.summary.sent, 40);
      expect(page.summary.smtpConfigured, isTrue);
    });

    test('dispatch and retry POST exact paths, step-up body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {
          'claimed': 2,
          'sent': 1,
          'failed': 1,
          'not_configured': 0,
          'dead': 0,
        };
      final repo = _repo(adapter);
      final dispatch = await repo.dispatchMail();
      expect(dispatch.valueOrNull!.claimed, 2);
      adapter.responseBody = const {
        'id': 'm-1',
        'kind': 'invoice',
        'subject': 'Your invoice is ready',
        'status': 'queued',
        'attempts': 0,
        'max_attempts': 5,
      };
      final retry = await repo.retryMail('m-1');
      expect(retry.valueOrNull!.status, 'queued');
      adapter.responseBody = const {
        'step_up_at': '2026-12-29T17:00:00Z',
        'window_minutes': 10,
      };
      await repo.stepUp(code: '123456');
      expect(adapter.calls.map((c) => '${c.$1} ${c.$2}'), [
        'POST https://api.example.test/api/v1/mail-outbox/dispatch',
        'POST https://api.example.test/api/v1/mail-outbox/m-1/retry',
        'POST https://api.example.test/api/v1/auth/step-up',
      ]);
      expect(adapter.calls.last.$3, {'code': '123456'});
    });

    test('step_up_required surfaces with its code', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 403
        ..responseBody = const {
          'error': {
            'code': 'step_up_required',
            'message': 'Please re-enter your password.',
          },
        };
      final result = await _repo(adapter).dispatchMail();
      expect(result.failureOrNull, isA<ForbiddenFailure>());
      expect(result.failureOrNull!.code, 'step_up_required');
    });
  });

  group('widget gating', () {
    testWidgets('customer without mail.view fetches nothing', (tester) async {
      final fake = _fake();
      await tester.pumpWidget(_harness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('Mail'), findsNothing);
      expect(find.byType(MailAdminTab), findsNothing);
      expect(fake.mailCalls, 0);
    });

    testWidgets('mail.view alone: ledger, no mutation actions', (tester) async {
      final fake = _fake();
      await tester.pumpWidget(_harness(fake, const [Perm.mailView]));
      await tester.pumpAndSettle();
      expect(find.text('Mail'), findsOneWidget);
      expect(fake.mailCalls, 1);
      expect(find.text('Your invoice is ready'), findsOneWidget);
      expect(find.textContaining('person@example.com'), findsOneWidget);
      expect(find.text('Dispatch now'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      // Honest config state: encryption off is named.
      expect(
        find.textContaining('encryption is not configured'),
        findsOneWidget,
      );
    });

    testWidgets('mail.manage dispatch survives step-up prompt', (tester) async {
      final fake = _fake()..stepUpOnce = true;
      await tester.pumpWidget(
        _harness(fake, const [Perm.mailView, Perm.mailManage]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dispatch now'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Authenticator code'),
        '123456',
      );
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(fake.stepUpCalls, 1);
      expect(fake.dispatchCalls, 2);
      expect(find.textContaining('Dispatch pass: 2 claimed'), findsOneWidget);
    });

    testWidgets('mail.manage alone: dispatch surface, zero fetches', (
      tester,
    ) async {
      final fake = _fake();
      await tester.pumpWidget(_harness(fake, const [Perm.mailManage]));
      await tester.pumpAndSettle();
      expect(find.text('Mail'), findsOneWidget);
      expect(find.text('Dispatch now'), findsOneWidget);
      expect(find.textContaining('cannot view'), findsOneWidget);
      expect(fake.mailCalls, 0);
      await tester.tap(find.text('Dispatch now'));
      await tester.pumpAndSettle();
      expect(fake.dispatchCalls, 1);
      expect(fake.mailCalls, 0);
    });

    testWidgets('load more appends the next offset page', (tester) async {
      final fake = _fake();
      fake.mailPage = MailOutboxPage(
        items: fake.mailPage.items,
        total: 3,
        limit: 30,
        offset: 0,
        summary: fake.mailPage.summary,
      );
      fake.mailMorePage = const MailOutboxPage(
        items: [
          MailOutboxItem({
            'id': 'm-3',
            'kind': 'booking',
            'recipient_email': 'third@example.com',
            'subject': 'Booking confirmed',
            'status': 'queued',
            'attempts': 0,
            'max_attempts': 5,
            'created_at': '2026-12-28T09:00:00Z',
          }),
        ],
        total: 3,
        limit: 30,
        offset: 2,
        summary: MailOutboxSummary({}),
      );
      await tester.pumpWidget(_harness(fake, const [Perm.mailView]));
      await tester.pumpAndSettle();
      expect(find.text('Showing 2 of 3'), findsOneWidget);
      await tester.ensureVisible(find.text('Load more'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(fake.mailOffsets, [0, 2]);
      expect(find.text('Booking confirmed'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
    });

    testWidgets('retry only on retryable rows, requeues via server', (
      tester,
    ) async {
      final fake = _fake();
      await tester.pumpWidget(
        _harness(fake, const [Perm.mailView, Perm.mailManage]),
      );
      await tester.pumpAndSettle();
      // One failed row (retryable), one sent row (not).
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(fake.retryIds, ['m-1']);
      expect(find.textContaining('Requeued'), findsOneWidget);
    });
  });
}
