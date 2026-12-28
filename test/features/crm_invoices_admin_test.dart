// Wave 39: staff invoice lifecycle (8 backend operations beyond
// the existing list: create, detail, PUT replace, PATCH, DELETE,
// print HTML, send, status). Payload-contract tests capture the
// exact method/path/body the real repository emits; widget tests
// prove customers fetch zero invoice-admin calls, write actions
// render only with payments.manage and only for legal server
// states, send shows the server outcome verbatim, and errors are
// verbatim.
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
import 'package:leadtend_app/features/crm_operations/presentation/pages/invoices_admin_tab.dart';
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
    final body = responseBody;
    if (body is String) {
      return ResponseBody.fromString(
        body,
        statusCode,
        headers: {
          Headers.contentTypeHeader: ['text/html; charset=utf-8'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(body),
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

const _invoiceJson = <String, Object?>{
  'id': 'inv-1',
  'workspace_id': 'ws-1',
  'number': 'INV-2026-001',
  'customer_name': 'Example Customer',
  'customer_email': 'customer@example.test',
  'customer_company': 'Example Co',
  'customer_address': null,
  'currency': 'USD',
  'status': 'draft',
  'subtotal_minor': 10000,
  'discount_percent': 10,
  'tax_percent': 0,
  'total_minor': 9000,
  'issue_date': '2026-12-28',
  'due_date': '2027-01-27',
  'paid_at': null,
  'sent_at': null,
  'notes': 'First invoice',
  'paddle_price_id': null,
  'moonpay_paylink_id': null,
  'moonpay_paylink_url': null,
  'created_at': '2026-12-28T10:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
  'items': [
    {
      'id': 'item-1',
      'description': 'Discovery package',
      'quantity': 1,
      'unit_amount_minor': 10000,
      'service_code': null,
      'sort_order': 0,
    },
  ],
};

AdminInvoice _invoice(String status) =>
    AdminInvoice(JsonRecord({..._invoiceJson, 'status': status}));

const _input = InvoiceInput(
  number: 'INV-2026-002',
  customerName: 'Example Customer',
  customerEmail: 'customer@example.test',
  discountPercent: 10,
  dueDate: '2027-01-27',
  notes: 'First invoice',
  items: [
    InvoiceLineInput(
      description: 'Discovery package',
      quantity: 2,
      unitAmountMinor: 5000,
    ),
  ],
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
            : const InvoicesAdminTab(),
      ),
    ),
  );
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('list GET parses AdminInvoice page', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_invoiceJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final page = (await _repo(adapter).adminInvoices()).valueOrNull!;
      expect(page.items.single.number, 'INV-2026-001');
      expect(page.items.single.totalMinor, 9000);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/invoices?limit=50&offset=0',
      );
    });

    test('detail GET parses line items', () async {
      final adapter = _CaptureAdapter()..responseBody = _invoiceJson;
      final invoice = (await _repo(adapter).adminInvoice('inv-1')).valueOrNull!;
      expect(invoice.items.single['description'], 'Discovery package');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/invoices/inv-1',
      );
    });

    test('create POST sends exact InvoiceInput keys', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = _invoiceJson
        ..statusCode = 201;
      await _repo(adapter).createAdminInvoice(_input);
      final call = adapter.calls.single;
      expect(call.$1, 'POST');
      expect(call.$2, 'https://api.example.test/api/v1/invoices');
      expect(call.$3, {
        'number': 'INV-2026-002',
        'customer_name': 'Example Customer',
        'customer_email': 'customer@example.test',
        'customer_company': null,
        'customer_address': null,
        'discount_percent': 10,
        'tax_percent': 0,
        'due_date': '2027-01-27',
        'notes': 'First invoice',
        'paddle_price_id': null,
        'moonpay_paylink_id': null,
        'moonpay_paylink_url': null,
        'items': [
          {
            'description': 'Discovery package',
            'quantity': 2.0,
            'unit_amount_minor': 5000,
            'service_code': null,
          },
        ],
      });
    });

    test('PUT replace and PATCH both send the full record', () async {
      final put = _CaptureAdapter()..responseBody = _invoiceJson;
      await _repo(put).replaceAdminInvoice('inv-1', _input);
      expect(put.calls.single.$1, 'PUT');
      expect(
        put.calls.single.$2,
        'https://api.example.test/api/v1/invoices/inv-1',
      );
      expect(
        (put.calls.single.$3! as Map)['customer_name'],
        'Example Customer',
      );

      final patch = _CaptureAdapter()..responseBody = _invoiceJson;
      await _repo(patch).patchAdminInvoice(
        'inv-1',
        _invoice('draft').toInput(notes: 'Updated notes'),
      );
      expect(patch.calls.single.$1, 'PATCH');
      final body = patch.calls.single.$3! as Map;
      expect(body['notes'], 'Updated notes');
      // No partial body exists server-side: items round-trip too.
      expect(
        (body['items'] as List).single['description'],
        'Discovery package',
      );
    });

    test('DELETE sends no body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = null
        ..statusCode = 204;
      final result = await _repo(adapter).deleteAdminInvoice('inv-1');
      expect(result.failureOrNull, isNull);
      expect(adapter.calls.single.$1, 'DELETE');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/invoices/inv-1',
      );
    });

    test('print GET returns the server HTML verbatim', () async {
      const html = '<!doctype html><html><body>Invoice INV-1</body></html>';
      final adapter = _CaptureAdapter()..responseBody = html;
      final result = await _repo(adapter).printAdminInvoice('inv-1');
      expect(result.valueOrNull, html);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/invoices/inv-1/print',
      );
    });

    test('send POST parses share link and email status', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'invoice': {..._invoiceJson, 'status': 'sent'},
          'shareable_url': 'https://leadtend.tech/invoice/abc',
          'email_status': 'not_configured',
        };
      final result = (await _repo(adapter).sendAdminInvoice('inv-1'))
          .valueOrNull!;
      expect(result.invoice.status, 'sent');
      expect(result.shareableUrl, 'https://leadtend.tech/invoice/abc');
      expect(result.emailStatus, 'not_configured');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/invoices/inv-1/send',
      );
    });

    test('status POST sends exactly {status}', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {..._invoiceJson, 'status': 'paid'};
      await _repo(adapter).setAdminInvoiceStatus('inv-1', 'paid');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/invoices/inv-1/status',
      );
      expect(adapter.calls.single.$3, {'status': 'paid'});
    });

    test('server refusal surfaces verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 422
        ..responseBody = {
          'error': {
            'code': 'validation',
            'message': 'only draft invoices can be deleted; void instead',
          },
        };
      final result = await _repo(adapter).deleteAdminInvoice('inv-1');
      expect(
        result.failureOrNull!.message,
        contains('only draft invoices can be deleted'),
      );
    });
  });

  group('status machine mirror', () {
    test('allowed transitions match the server table', () {
      expect(allowedInvoiceStatuses('draft'), [
        'sent',
        'unpaid',
        'paid',
        'void',
      ]);
      expect(allowedInvoiceStatuses('sent'), [
        'unpaid',
        'overdue',
        'paid',
        'void',
      ]);
      expect(allowedInvoiceStatuses('unpaid'), [
        'sent',
        'overdue',
        'paid',
        'void',
      ]);
      expect(allowedInvoiceStatuses('overdue'), [
        'sent',
        'unpaid',
        'paid',
        'void',
      ]);
      expect(allowedInvoiceStatuses('paid'), isEmpty);
      expect(allowedInvoiceStatuses('void'), isEmpty);
      expect(allowedInvoiceStatuses(null), isEmpty);
    });
  });

  group('widget gating and flows', () {
    testWidgets('customer fetches zero invoice-admin calls', (tester) async {
      final repo = FakeOperationsRepository()
        ..invoiceItems = [_invoice('draft')];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const ['customer.invoices.view'],
          operationsPage: true,
          roleKey: 'customer',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Invoices'), findsNothing);
      expect(repo.invoiceListCalls, 0);
      expect(repo.invoiceDetailCalls, 0);
      expect(repo.invoicePrintCalls, 0);
      expect(repo.sentInvoices, isEmpty);
    });

    testWidgets('view-only staff sees list and detail, no writes', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..invoiceItems = [_invoice('draft')];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.paymentsView]),
      );
      await tester.pumpAndSettle();
      expect(find.text('New invoice'), findsNothing);
      expect(find.textContaining('INV-2026-001'), findsOneWidget);
      await tester.tap(find.textContaining('INV-2026-001'));
      await tester.pumpAndSettle();
      expect(repo.invoiceDetailCalls, 1);
      expect(find.text('Discovery package'), findsOneWidget);
      expect(find.text('Print document'), findsOneWidget);
      expect(find.text('Send to customer'), findsNothing);
      expect(find.text('Edit draft'), findsNothing);
      expect(find.text('Delete draft'), findsNothing);
      expect(find.textContaining('Mark '), findsNothing);
    });

    testWidgets('manage: create draft sends form values', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No invoices'), findsOneWidget);
      await tester.tap(find.text('New invoice'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      // number, name, email, company, address, due, description,
      // qty, unit price, discount, tax, notes
      await tester.enterText(fields.at(1), 'Example Customer');
      await tester.enterText(fields.at(6), 'Discovery package');
      await tester.enterText(fields.at(8), '79.00');
      await tester.tap(find.text('Create draft'));
      await tester.pumpAndSettle();
      expect(repo.createdInvoices.single.customerName, 'Example Customer');
      expect(repo.createdInvoices.single.items.single.unitAmountMinor, 7900);
      expect(find.text('Invoice created as draft.'), findsOneWidget);
    });

    testWidgets('manage: send shows server outcome verbatim', (tester) async {
      final repo = FakeOperationsRepository()
        ..invoiceItems = [_invoice('draft')]
        ..invoiceEmailStatus = 'not_configured';
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('INV-2026-001'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send to customer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send to customer'));
      await tester.pumpAndSettle();
      expect(find.text('Send invoice to customer?'), findsOneWidget);
      await tester.tap(find.text('Send invoice'));
      await tester.pumpAndSettle();
      expect(repo.sentInvoices, ['inv-1']);
      expect(find.text('Email status: not_configured'), findsOneWidget);
      expect(
        find.text('https://leadtend.tech/invoice/test-token'),
        findsOneWidget,
      );
    });

    testWidgets('manage: status, notes patch and print flows', (tester) async {
      final repo = FakeOperationsRepository()
        ..invoiceItems = [_invoice('draft')];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('INV-2026-001'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Edit notes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit notes'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.byType(TextField),
        ),
        'Updated notes',
      );
      await tester.tap(find.text('Save notes'));
      await tester.pumpAndSettle();
      expect(repo.patchedInvoices.single.$2.notes, 'Updated notes');
      expect(
        repo.patchedInvoices.single.$2.items.single.description,
        'Discovery package',
      );

      await tester.ensureVisible(find.text('Print document'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Print document'));
      await tester.pumpAndSettle();
      expect(repo.invoicePrintCalls, 1);
      expect(find.textContaining('HTML document'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Mark paid'));
      await tester.tap(find.text('Mark paid'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Mark paid'));
      await tester.pumpAndSettle();
      expect(repo.invoiceStatuses, [('inv-1', 'paid')]);
      // Paid is terminal: no further transitions offered.
      expect(find.textContaining('Mark '), findsNothing);
    });

    testWidgets('manage: delete draft requires confirmation', (tester) async {
      final repo = FakeOperationsRepository()
        ..invoiceItems = [_invoice('draft')];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('INV-2026-001'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delete draft'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete draft'));
      await tester.pumpAndSettle();
      expect(find.text('Delete draft invoice?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete draft'));
      await tester.pumpAndSettle();
      expect(repo.deletedInvoices, ['inv-1']);
      expect(find.text('No invoices'), findsOneWidget);
    });

    testWidgets('non-draft offers no edit or delete', (tester) async {
      final repo = FakeOperationsRepository()
        ..invoiceItems = [_invoice('paid')];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('INV-2026-001'));
      await tester.pumpAndSettle();
      expect(find.text('Edit draft'), findsNothing);
      expect(find.text('Delete draft'), findsNothing);
      expect(find.textContaining('Only draft invoices'), findsOneWidget);
      // Paid is terminal but can still be re-sent/printable.
      expect(find.text('Print document'), findsOneWidget);
    });

    testWidgets('list error is verbatim with retry', (tester) async {
      final repo = FakeOperationsRepository()
        ..invoiceFailure = const ServerFailure(
          'Forbidden: role lacks the required permission',
          code: 'forbidden',
        );
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.paymentsView]),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('role lacks the required permission'),
        findsOneWidget,
      );
    });
  });
}
