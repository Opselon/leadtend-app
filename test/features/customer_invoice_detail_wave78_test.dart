// Wave 78: customer invoice detail + edit — the last two
// unwired ops of the customer invoices surface (GET one, PUT)
// plus permission gating (view-only read-only, manage-without-
// view fetches nothing), fresh-fetch-before-edit, verbatim
// refusals, delete confirmation, search/load-more, stale
// refresh, and the exact CustomerInvoiceInput payload contract.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/customer_workspace/data/migration_repository.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/customer_invoice.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/contacts_invoices_page.dart';
import 'package:material_ui/material_ui.dart';

const _invoiceId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _contactId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

const _invoiceJson = <String, Object?>{
  'id': _invoiceId,
  'contact_id': _contactId,
  'number': 'INV-1042',
  'customer_name': 'Acme GmbH',
  'customer_email': 'billing@acme.example',
  'status': 'issued',
  'currency': 'EUR',
  'subtotal_minor': 10000,
  'tax_minor': 1900,
  'total_minor': 11900,
  'issued_on': '2026-12-01',
  'due_on': '2026-12-31',
  'paid_on': null,
  'notes': 'Net 30',
  'external_ref': 'ext-7',
  'created_at': '2026-12-01T00:00:00Z',
  'updated_at': '2026-12-01T00:00:00Z',
};

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      200,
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

final class _FakeMigration extends Fake implements MigrationRepository {
  int contactCalls = 0;
  int invoiceListCalls = 0;
  int summaryCalls = 0;
  int detailCalls = 0;
  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  JsonMap? lastCreateBody;
  JsonMap? lastUpdateBody;
  String? lastQuery;
  int lastOffset = -1;
  int total = 1;
  Failure? updateFailure;
  Failure? listFailure;
  bool failListAfterFirst = false;

  @override
  Future<Result<Object?>> contacts({String? kind, String? query}) async {
    contactCalls++;
    return const Ok({
      'items': [
        {'id': _contactId, 'name': 'Acme GmbH', 'kind': 'customer'},
      ],
      'total': 1,
      'limit': 100,
      'offset': 0,
    });
  }

  @override
  Future<Result<Object?>> invoices({
    String? status,
    String? query,
    int offset = 0,
  }) async {
    invoiceListCalls++;
    lastQuery = query;
    lastOffset = offset;
    if (listFailure != null) return Err(listFailure!);
    if (failListAfterFirst && invoiceListCalls > 1) {
      return const Err(ServerFailure('refresh exploded'));
    }
    return Ok({
      'items': offset == 0 ? [_invoiceJson] : const <Object?>[],
      'total': total,
      'limit': 100,
      'offset': offset,
    });
  }

  @override
  Future<Result<JsonMap>> invoiceSummary() async {
    summaryCalls++;
    return const Ok({
      'summaries': [
        {
          'currency': 'EUR',
          'draft_count': 0,
          'issued_count': 1,
          'paid_count': 0,
          'overdue_count': 0,
          'void_count': 0,
          'outstanding_minor': 11900,
          'overdue_minor': 0,
          'paid_minor': 0,
          'collection_rate_percent': null,
        },
      ],
    });
  }

  @override
  Future<Result<JsonMap>> invoice(String id) async {
    detailCalls++;
    return const Ok(_invoiceJson);
  }

  @override
  Future<Result<JsonMap>> createInvoice(JsonMap body) async {
    createCalls++;
    lastCreateBody = body;
    return const Ok(_invoiceJson);
  }

  @override
  Future<Result<JsonMap>> updateInvoice(String id, JsonMap body) async {
    updateCalls++;
    lastUpdateBody = body;
    final failure = updateFailure;
    if (failure != null) return Err(failure);
    return const Ok(_invoiceJson);
  }

  @override
  Future<Result<void>> deleteInvoice(String id) async {
    deleteCalls++;
    return const Ok(null);
  }
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'customer',
  roleName: 'customer',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'own'),
  ],
);

Widget _harness(_FakeMigration repo, List<String> keys) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    migrationRepositoryProvider.overrideWithValue(repo),
    capabilitiesProvider.overrideWithValue(_caps(keys)),
  ],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: const Scaffold(body: ContactsInvoicesPage(initialTab: 1)),
  ),
);

const _viewKeys = [Perm.customerContactsView, Perm.customerInvoicesView];
const _manageKeys = [
  Perm.customerContactsView,
  Perm.customerContactsManage,
  Perm.customerInvoicesView,
  Perm.customerInvoicesManage,
];

void main() {
  group('payload contracts', () {
    test('GET one and PUT hit the exact customer invoice paths', () async {
      final adapter = _CaptureAdapter()..responseBody = _invoiceJson;
      final repo = MigrationRepository(_api(adapter));
      await repo.invoice(_invoiceId);
      await repo.updateInvoice(_invoiceId, const {'number': 'INV-1'});
      expect(adapter.calls[0].$1, 'GET');
      expect(
        adapter.calls[0].$2,
        'https://leadtend.tech/api/v1/customer/invoices/$_invoiceId',
      );
      expect(adapter.calls[1].$1, 'PUT');
      expect(
        adapter.calls[1].$2,
        'https://leadtend.tech/api/v1/customer/invoices/$_invoiceId',
      );
    });

    test('draft emits exactly CustomerInvoiceInput keys, no total', () {
      const draft = CustomerInvoiceDraft(
        contactId: _contactId,
        number: ' INV-9 ',
        customerName: 'Acme GmbH',
        customerEmail: 'billing@acme.example',
        status: 'issued',
        currency: 'eur',
        subtotalMinor: 10000,
        taxMinor: 1900,
        issuedOn: '2026-12-01',
        dueOn: '2026-12-31',
        notes: 'Net 30',
        externalRef: 'ext-7',
      );
      final json = draft.toInputJson();
      expect(json.keys.toSet(), {
        'contact_id',
        'number',
        'customer_name',
        'customer_email',
        'status',
        'currency',
        'subtotal_minor',
        'tax_minor',
        'issued_on',
        'due_on',
        'notes',
        'external_ref',
      });
      expect(json['number'], 'INV-9');
      expect(json['currency'], 'EUR');
      expect(draft.totalMinor, 11900);
      expect(draft.validate(), isNull);
    });

    test('validation mirrors backend rules', () {
      String? problem(CustomerInvoiceDraft draft) => draft.validate();
      expect(problem(const CustomerInvoiceDraft()), contains('number'));
      expect(
        problem(
          const CustomerInvoiceDraft(
            number: 'A',
            customerName: 'B',
            status: 'paid',
          ),
        ),
        contains('paid date'),
      );
      expect(
        problem(
          const CustomerInvoiceDraft(
            number: 'A',
            customerName: 'B',
            issuedOn: '2026-12-31',
            dueOn: '2026-12-01',
          ),
        ),
        contains('Due date'),
      );
      expect(
        problem(
          const CustomerInvoiceDraft(
            number: 'A',
            customerName: 'B',
            currency: 'EURO',
          ),
        ),
        contains('ISO'),
      );
      expect(
        problem(
          const CustomerInvoiceDraft(
            number: 'A',
            customerName: 'B',
            subtotalMinor: -1,
          ),
        ),
        contains('Subtotal'),
      );
      expect(
        problem(
          const CustomerInvoiceDraft(
            number: 'A',
            customerName: 'B',
            issuedOn: '2026-02-31',
          ),
        ),
        contains('Issued date'),
      );
      expect(
        problem(
          const CustomerInvoiceDraft(
            number: 'A',
            customerName: 'B',
            customerEmail: 'not-an-email',
          ),
        ),
        contains('email'),
      );
    });

    test('missing figures stay unknown, never zero', () {
      final invoice = CustomerInvoice.fromJson(const {
        'id': _invoiceId,
        'number': 'INV-1',
        'customer_name': 'Acme',
      });
      expect(invoice.totalMinor, isNull);
      expect(invoice.status, isEmpty);
      expect(invoice.toDraft().status, 'draft');
    });
  });

  group('widget gating and flows', () {
    testWidgets('manage-without-view fetches nothing, shows lock', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeMigration();
      await tester.pumpWidget(
        _harness(repo, const [Perm.customerInvoicesManage]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Not available for your account'), findsOneWidget);
      expect(find.textContaining('customer.invoices.view'), findsOneWidget);
      expect(repo.invoiceListCalls, 0);
      expect(repo.summaryCalls, 0);
      expect(repo.contactCalls, 0);
    });

    testWidgets('view-only sees invoices but no manage actions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeMigration();
      await tester.pumpWidget(_harness(repo, _viewKeys));
      await tester.pumpAndSettle();
      expect(find.text('INV-1042 · Acme GmbH'), findsOneWidget);
      expect(find.byKey(const Key('invoice-add-button')), findsNothing);
      expect(find.byTooltip('Delete invoice'), findsNothing);
      // Detail still opens (fresh GET) with no Edit action.
      await tester.tap(find.text('INV-1042 · Acme GmbH'));
      await tester.pumpAndSettle();
      expect(repo.detailCalls, 1);
      expect(find.text('Invoice INV-1042'), findsOneWidget);
      expect(find.byKey(const Key('invoice-edit-button')), findsNothing);
    });

    testWidgets('edit starts from fresh GET and PUTs the full input', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeMigration();
      await tester.pumpWidget(_harness(repo, _manageKeys));
      await tester.pumpAndSettle();
      await tester.tap(find.text('INV-1042 · Acme GmbH'));
      await tester.pumpAndSettle();
      expect(repo.detailCalls, 1);
      await tester.tap(find.byKey(const Key('invoice-edit-button')));
      await tester.pumpAndSettle();
      expect(find.text('Edit invoice'), findsOneWidget);
      // Prefilled from the fetched record, not the list row.
      expect(find.text('Net 30'), findsOneWidget);
      await tester.tap(find.byKey(const Key('invoice-save-button')));
      await tester.pumpAndSettle();
      expect(repo.updateCalls, 1);
      expect(repo.lastUpdateBody?['number'], 'INV-1042');
      expect(repo.lastUpdateBody?['contact_id'], _contactId);
      expect(repo.lastUpdateBody?['subtotal_minor'], 10000);
      expect(repo.lastUpdateBody?['tax_minor'], 1900);
      expect(repo.lastUpdateBody?.containsKey('total_minor'), isFalse);
      // Reloaded only after server confirmation.
      expect(repo.invoiceListCalls, 2);
    });

    testWidgets('server refusal stays in the dialog verbatim', (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeMigration()
        ..updateFailure = const ValidationFailure(
          'An invoice with this number or external_ref already exists',
        );
      await tester.pumpWidget(_harness(repo, _manageKeys));
      await tester.pumpAndSettle();
      await tester.tap(find.text('INV-1042 · Acme GmbH'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invoice-edit-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invoice-save-button')));
      await tester.pumpAndSettle();
      expect(
        find.text('An invoice with this number or external_ref already exists'),
        findsOneWidget,
      );
      expect(find.text('Edit invoice'), findsOneWidget);
      expect(repo.invoiceListCalls, 1);
    });

    testWidgets('delete requires confirmation naming the invoice', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeMigration();
      await tester.pumpWidget(_harness(repo, _manageKeys));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete invoice'));
      await tester.pumpAndSettle();
      expect(find.text('Delete invoice?'), findsOneWidget);
      expect(find.textContaining('INV-1042'), findsWidgets);
      expect(repo.deleteCalls, 0);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, 0);
      await tester.tap(find.byTooltip('Delete invoice'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, 1);
      expect(repo.invoiceListCalls, 2);
    });

    testWidgets('search and load-more page through the server total', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeMigration()..total = 3;
      await tester.pumpWidget(_harness(repo, _manageKeys));
      await tester.pumpAndSettle();
      expect(find.text('1 of 3 shown'), findsOneWidget);
      await tester.tap(find.byKey(const Key('invoice-load-more')));
      await tester.pumpAndSettle();
      expect(repo.lastOffset, 1);
      await tester.enterText(
        find.byKey(const Key('invoice-search-field')),
        'acme',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(repo.lastQuery, 'acme');
      expect(repo.lastOffset, 0);
    });

    testWidgets('failed refresh after save marks stale, pauses edit', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeMigration()..failListAfterFirst = true;
      await tester.pumpWidget(_harness(repo, _manageKeys));
      await tester.pumpAndSettle();
      await tester.tap(find.text('INV-1042 · Acme GmbH'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invoice-edit-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invoice-save-button')));
      await tester.pumpAndSettle();
      expect(find.text('Data may be stale'), findsOneWidget);
      expect(find.byKey(const Key('invoice-add-button')), findsNothing);
      expect(find.byTooltip('Delete invoice'), findsNothing);
    });
  });
}
