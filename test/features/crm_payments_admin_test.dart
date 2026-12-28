// Wave 40: staff payments lifecycle (5 payments operations +
// contracts list as the record-payment picker). Payload-contract
// tests capture the exact method/path/query/body the real
// repository emits; widget tests prove customers fetch zero
// payment calls, segments fetch lazily, the contract picker
// fetches only on dialog open and only with contracts.view,
// write actions render only with payments.manage, the
// platform-admin 403 surfaces verbatim, and reprocess needs
// confirmation and shows the server note verbatim.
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
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/payments_admin_tab.dart';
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

const _paymentJson = <String, Object?>{
  'id': 'pay-1',
  'workspace_id': 'ws-1',
  'contract_id': 'contract-1',
  'opportunity_id': null,
  'amount_usd': 316,
  'status': 'recorded',
  'paid_at': '2026-12-28T10:00:00Z',
  'method': 'bank transfer',
  'reference': 'REF-1',
  'notes': null,
  'created_by': 'user-1',
  'created_at': '2026-12-28T10:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
};

const _contractJson = <String, Object?>{
  'id': 'contract-1',
  'workspace_id': 'ws-1',
  'opportunity_id': 'opp-1',
  'proposal_id': null,
  'lead_id': 'lead-1',
  'account_id': null,
  'service_code': null,
  'title': 'Growth retainer',
  'status': 'active',
  'contract_value_usd': 5000,
  'pricing_model': 'retainer',
  'starts_on': '2026-12-01',
  'ends_on': null,
  'signed_at': null,
  'notes': null,
  'created_by': 'user-1',
  'created_at': '2026-12-28T10:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
};

AdminPayment _payment(String status) =>
    AdminPayment(JsonRecord({..._paymentJson, 'status': status}));

AdminContract _contract() => const AdminContract(JsonRecord(_contractJson));

UnreconciledEvent _event() => const UnreconciledEvent({
  'provider': 'paddle',
  'event_id': 'evt_1',
  'event_type': 'transaction.completed',
  'reconciliation_status': 'unreconciled',
  'processing_note': 'no matching order',
  'occurred_at': '2026-12-28T09:00:00Z',
  'received_at': '2026-12-28T09:01:00Z',
  'processed_at': '2026-12-28T09:01:00Z',
  'reprocess_count': 0,
  'last_reprocessed_at': null,
});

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
            : const PaymentsAdminTab(),
      ),
    ),
  );
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('recorded list GET sends status/lead/account filters', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_paymentJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final page = (await _repo(adapter).adminPayments(
        status: 'recorded',
        leadId: 'lead-1',
        accountId: 'account-1',
      )).valueOrNull!;
      expect(page.items.single.amountUsd, 316);
      expect(page.items.single.contractId, 'contract-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/payments'
        '?status=recorded&lead_id=lead-1&account_id=account-1'
        '&limit=50&offset=0',
      );
    });

    test('record POST omits null optionals, parses {data} 201', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {'data': _paymentJson}
        ..statusCode = 201;
      final payment = (await _repo(adapter).recordAdminPayment(
        const PaymentInput(contractId: 'contract-1', amountUsd: 316),
      )).valueOrNull!;
      expect(payment.id, 'pay-1');
      final call = adapter.calls.single;
      expect(call.$1, 'POST');
      expect(call.$2, 'https://api.example.test/api/v1/payments');
      expect(call.$3, {'contract_id': 'contract-1', 'amount_usd': 316});
    });

    test('record POST sends provided optionals exactly', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {'data': _paymentJson}
        ..statusCode = 201;
      await _repo(adapter).recordAdminPayment(
        PaymentInput(
          contractId: 'contract-1',
          amountUsd: 100,
          opportunityId: 'opp-1',
          status: 'pending',
          paidAt: DateTime.utc(2026, 12, 28, 10),
          method: ' bank transfer ',
          reference: 'REF-2',
          notes: 'First instalment',
        ),
      );
      expect(adapter.calls.single.$3, {
        'contract_id': 'contract-1',
        'amount_usd': 100,
        'opportunity_id': 'opp-1',
        'status': 'pending',
        'paid_at': '2026-12-28T10:00:00.000Z',
        'method': 'bank transfer',
        'reference': 'REF-2',
        'notes': 'First instalment',
      });
    });

    test('contracts list GET parses picker rows', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_contractJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final page = (await _repo(adapter).adminContracts(status: 'active'))
          .valueOrNull!;
      expect(page.items.single.title, 'Growth retainer');
      expect(page.items.single.contractValueUsd, 5000);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/contracts'
        '?status=active&limit=50&offset=0',
      );
    });

    test('checkout ledger GET parses payments/subscriptions/count', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'payments': [
            {
              'provider': 'paddle',
              'provider_payment_id': 'txn_1',
              'plan_key': 'growth',
              'status': 'paid',
              'amount_minor': 31600,
              'refunded_minor': 0,
              'currency': 'USD',
              'buyer_email': 'buyer@example.test',
              'workspace_id': 'ws-1',
              'user_id': 'user-1',
              'order_id': 'order-1',
              'invoice_id': null,
              'reconciled_at': '2026-12-28T10:00:00Z',
              'reconciliation_note': 'matched',
              'created_at': '2026-12-28T10:00:00Z',
              'updated_at': '2026-12-28T10:00:00Z',
            },
          ],
          'subscriptions': [
            {
              'provider': 'paddle',
              'provider_subscription_id': 'sub_1',
              'plan_key': 'growth',
              'status': 'active',
              'buyer_email': 'buyer@example.test',
              'current_period_start': '2026-12-01T00:00:00Z',
              'current_period_end': '2027-01-01T00:00:00Z',
              'next_billed_at': '2027-01-01T00:00:00Z',
              'cancel_at': null,
              'order_id': 'order-1',
              'created_at': '2026-12-01T00:00:00Z',
              'updated_at': '2026-12-01T00:00:00Z',
            },
          ],
          'unreconciled_count': 2,
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final ledger = (await _repo(adapter).checkoutLedger()).valueOrNull!;
      expect(ledger.payments.single.amountMinor, 31600);
      expect(ledger.subscriptions.single.planKey, 'growth');
      expect(ledger.unreconciledCount, 2);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/payments/checkout'
        '?limit=50&offset=0',
      );
    });

    test('unreconciled GET parses events page', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'events': [
            {
              'provider': 'moonpay',
              'event_id': 'evt_9',
              'event_type': 'payment.completed',
              'reconciliation_status': 'pending',
              'processing_note': null,
              'occurred_at': null,
              'received_at': '2026-12-28T09:01:00Z',
              'processed_at': null,
              'reprocess_count': 1,
              'last_reprocessed_at': '2026-12-28T09:30:00Z',
            },
          ],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final page = (await _repo(adapter).unreconciledEvents()).valueOrNull!;
      expect(page.items.single.provider, 'moonpay');
      expect(page.items.single.reprocessCount, 1);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/payments/checkout/unreconciled'
        '?limit=50&offset=0',
      );
    });

    test('reprocess POST sends no body, parses note verbatim', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'ok': true,
          'provider': 'paddle',
          'event_id': 'evt_1',
          'reconciliation': 'reconciled: matched order order-1',
          'status': 'reconciled',
        };
      final result = (await _repo(
        adapter,
      ).reprocessUnreconciled('paddle', 'evt_1')).valueOrNull!;
      expect(result.ok, isTrue);
      expect(result.reconciliation, 'reconciled: matched order order-1');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/payments/checkout'
        '/unreconciled/paddle/evt_1/reprocess',
      );
      expect(adapter.calls.single.$3, isNull);
    });

    test('platform-admin 403 surfaces verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 403
        ..responseBody = {
          'error': {'code': 'forbidden', 'message': 'platform admin required'},
        };
      final result = await _repo(adapter).checkoutLedger();
      expect(result.failureOrNull!.message, contains('platform admin'));
    });
  });

  group('widget gating and flows', () {
    testWidgets('customer fetches zero payment calls', (tester) async {
      final repo = FakeOperationsRepository()
        ..paymentItems = [_payment('recorded')];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const ['customer.billing.view'],
          operationsPage: true,
          roleKey: 'customer',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payments'), findsNothing);
      expect(repo.paymentListCalls, 0);
      expect(repo.contractListCalls, 0);
      expect(repo.checkoutCalls, 0);
      expect(repo.unreconciledCalls, 0);
      expect(repo.recordedPayments, isEmpty);
      expect(repo.reprocessedEvents, isEmpty);
    });

    testWidgets('segments fetch lazily, only when selected', (tester) async {
      final repo = FakeOperationsRepository()
        ..paymentItems = [_payment('recorded')];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.paymentsView]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Recorded payments'), findsOneWidget);
      expect(repo.paymentListCalls, 1);
      expect(repo.checkoutCalls, 0);
      expect(repo.unreconciledCalls, 0);
      expect(repo.contractListCalls, 0);

      await tester.tap(find.text('Checkout'));
      await tester.pumpAndSettle();
      expect(repo.checkoutCalls, 1);
      expect(repo.unreconciledCalls, 0);
      expect(find.text('No checkout payments'), findsOneWidget);
      expect(find.textContaining('platform-admin only'), findsOneWidget);

      await tester.tap(find.text('Unreconciled'));
      await tester.pumpAndSettle();
      expect(repo.unreconciledCalls, 1);
      expect(find.text('Nothing unreconciled'), findsOneWidget);
    });

    testWidgets('view-only: no record or reprocess buttons', (tester) async {
      final repo = FakeOperationsRepository()
        ..paymentItems = [_payment('recorded')]
        ..unreconciledItems = [_event()];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.paymentsView]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Record payment'), findsNothing);
      expect(find.textContaining(r'$316'), findsOneWidget);
      await tester.tap(find.text('Unreconciled'));
      await tester.pumpAndSettle();
      expect(find.textContaining('evt_1'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Reprocess'), findsNothing);
    });

    testWidgets('status chip refilters through the server query', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..paymentItems = [_payment('recorded'), _payment('failed')];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.paymentsView]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Failed'));
      await tester.pumpAndSettle();
      expect(repo.paymentListCalls, 2);
      expect(find.text('Failed'), findsWidgets);
    });

    testWidgets('load more reaches payments and contracts past page 1', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..paymentItems = [
          for (var i = 0; i < 55; i++)
            AdminPayment(
              JsonRecord({
                ..._paymentJson,
                'id': 'pay-$i',
                'amount_usd': 1000 + i,
              }),
            ),
        ]
        ..contractItems = [
          for (var i = 0; i < 55; i++)
            AdminContract(
              JsonRecord({
                ..._contractJson,
                'id': 'contract-$i',
                'title': 'Contract $i',
              }),
            ),
        ];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [
            Perm.paymentsView,
            Perm.paymentsManage,
            Perm.contractsView,
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more payments'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Showing 50 of 55'), findsOneWidget);
      await tester.ensureVisible(find.text('Load more payments'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more payments'));
      await tester.pumpAndSettle();
      expect(repo.paymentListCalls, 2);
      expect(find.text('Load more payments'), findsNothing);

      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, 10000),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Record payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record payment'));
      await tester.pumpAndSettle();
      expect(repo.contractListCalls, 1);
      await tester.ensureVisible(find.textContaining('Load more contracts'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Load more contracts'));
      await tester.pumpAndSettle();
      expect(repo.contractListCalls, 2);
      expect(find.textContaining('Load more contracts'), findsNothing);
    });

    testWidgets(
      'manage without contracts.view: honest note, zero contract fetch',
      (tester) async {
        final repo = FakeOperationsRepository();
        await tester.pumpWidget(
          _harness(
            repo,
            permissions: const [Perm.paymentsView, Perm.paymentsManage],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('needs contracts.view'), findsOneWidget);
        await tester.tap(find.text('Record payment'));
        await tester.pumpAndSettle();
        expect(repo.contractListCalls, 0);
        expect(
          find.textContaining('no contract list was loaded'),
          findsOneWidget,
        );
      },
    );

    testWidgets('manage: picker fetches on dialog open, records payment', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()..contractItems = [_contract()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [
            Perm.paymentsView,
            Perm.paymentsManage,
            Perm.contractsView,
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.contractListCalls, 0);
      await tester.tap(find.text('Record payment'));
      await tester.pumpAndSettle();
      expect(repo.contractListCalls, 1);
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Growth retainer').last);
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, '316');
      await tester.tap(
        find.widgetWithText(FilledButton, 'Record payment').last,
      );
      await tester.pumpAndSettle();
      expect(repo.recordedPayments.single.contractId, 'contract-1');
      expect(repo.recordedPayments.single.amountUsd, 316);
      expect(repo.recordedPayments.single.status, 'recorded');
      expect(find.text('Payment recorded.'), findsOneWidget);
    });

    testWidgets('checkout 403 is honest, tab not hidden', (tester) async {
      final repo = FakeOperationsRepository()
        ..checkoutFailure = const ServerFailure(
          'platform admin required',
          code: 'forbidden',
        );
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.paymentsView]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Checkout'));
      await tester.pumpAndSettle();
      expect(find.textContaining('platform admin required'), findsOneWidget);
      expect(find.textContaining('platform-admin only'), findsOneWidget);
    });

    testWidgets('manage: reprocess confirms and shows note verbatim', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..unreconciledItems = [_event()]
        ..reprocessNote = 'reconciled: matched order order-1';
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unreconciled'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reprocess'));
      await tester.pumpAndSettle();
      expect(find.text('Reprocess webhook event?'), findsOneWidget);
      expect(repo.reprocessedEvents, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Reprocess').last);
      await tester.pumpAndSettle();
      expect(repo.reprocessedEvents, [('paddle', 'evt_1')]);
      expect(
        find.textContaining('reconciled: matched order order-1'),
        findsOneWidget,
      );
    });
  });
}
