// Why: document detail/receipts/draft-delete and the marketing
// calendar wire GET /customer/ops/documents/{id}, GET
// .../documents/{id}/payments, DELETE .../documents/{id} and GET
// /customer/ops/marketing/calendar; these tests pin the exact
// paths/query, the manage-only draft delete, honest empty and
// verbatim refusal states, and the RFQ/quotation comma-decimal
// rejection. Depends on OpsRepository, DocumentsPage,
// MarketingDepthPage and the B2B RFQ dialogs. Fixtures are
// labelled test data mirroring the documented DTO shapes; no
// sample business data ships in the app.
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
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:leadtend_app/features/b2b_commerce/presentation/pages/b2b_page.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:leadtend_app/features/customer_workspace/data/ops_repository.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _FakeOpsRepository extends OpsRepository {
  _FakeOpsRepository({
    this.status = 'draft',
    this.receipts = const [],
    this.calendarEvents = const [],
    this.deleteFailure,
    this.detailFailure,
  }) : super(ApiClient(cookieStore: SecureCookieStore())) {
    docs = [
      {
        'id': 'doc-1',
        'kind': 'invoice',
        'status': status,
        'number': 'INV-0002',
        'currency': 'USD',
        'total_minor': 22000,
        'paid_minor': 5000,
        'balance_minor': 17000,
      },
    ];
  }

  final String status;
  final List<JsonMap> receipts;
  final List<JsonMap> calendarEvents;
  final Failure? deleteFailure;
  final Failure? detailFailure;
  late List<JsonMap> docs;
  int detailCalls = 0;
  int paymentsCalls = 0;
  int calendarCalls = 0;
  String? deletedId;
  String? calendarFrom;
  String? calendarTo;

  @override
  Future<Result<List<JsonMap>>> list(
    String resource, {
    String? query,
    String? kind,
    String? status,
    int limit = 100,
  }) async => Ok(resource == 'documents' ? [...docs] : const <JsonMap>[]);

  @override
  Future<Result<JsonMap>> documentDetail(String id) async {
    detailCalls++;
    if (detailFailure != null) return Err(detailFailure!);
    return Ok({
      'id': id,
      'kind': 'invoice',
      'status': status,
      'number': 'INV-0002',
      'party_name': 'Acme Retail',
      'currency': 'USD',
      'subtotal_minor': 20000,
      'discount_minor': 0,
      'tax_minor': 2000,
      'total_minor': 22000,
      'paid_minor': 5000,
      'balance_minor': 17000,
      'issued_on': '2026-12-01',
      'due_on': '2026-12-31',
      'lines': [
        {
          'id': 'line-1',
          'description': 'Consulting hours',
          'quantity': 2,
          'unit_price_minor': 10000,
          'tax_rate_bps': 1000,
          'line_subtotal_minor': 20000,
          'line_tax_minor': 2000,
        },
      ],
    });
  }

  @override
  Future<Result<Page<JsonMap>>> documentPayments(
    String id, {
    int limit = 100,
    int offset = 0,
  }) async {
    paymentsCalls++;
    return Ok(
      Page(items: receipts, total: receipts.length, limit: limit, offset: 0),
    );
  }

  @override
  Future<Result<void>> deleteDocument(String id) async {
    if (deleteFailure != null) return Err(deleteFailure!);
    deletedId = id;
    docs.removeWhere((doc) => doc['id'] == id);
    return const Ok(null);
  }

  @override
  Future<Result<Page<JsonMap>>> marketingCalendar({
    required String from,
    required String to,
    int limit = 100,
    int offset = 0,
  }) async {
    calendarCalls++;
    calendarFrom = from;
    calendarTo = to;
    return Ok(
      Page(
        items: calendarEvents,
        total: calendarEvents.length,
        limit: limit,
        offset: 0,
      ),
    );
  }
}

final class _FakeB2b extends Fake implements B2bRepository {
  JsonMap? createdRfq;
  JsonMap? quotationBody;

  JsonMap _list(List<JsonMap> items) => {
    'items': items,
    'total': items.length,
    'limit': 100,
    'offset': 0,
  };

  @override
  Future<Result<JsonMap>> stats() async => const Ok({
    'directory_public_businesses': 0,
    'relationships': 0,
    'rfqs_open_as_buyer': 0,
    'rfq_invites_pending_as_supplier': 1,
    'quotations_submitted_as_supplier': 0,
    'contracts_active': 0,
    'purchase_orders_open_as_buyer': 0,
    'purchase_orders_open_as_supplier': 0,
  });

  @override
  Future<Result<JsonMap>> directory({String? q, String? category}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> relationships({String? status}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> rfqs({String? status, String? side}) async => Ok(
    _list([
      {
        'id': 'rfq-supplier',
        'title': 'Steel rods',
        'side': 'supplier',
        'status': 'open',
        'buyer_business_id': 'buyer-9',
        'buyer_name': 'Builder Co',
        'currency': 'USD',
        'invite_count': 1,
        'quotation_count': 0,
      },
    ]),
  );

  @override
  Future<Result<JsonMap>> createRfq(JsonMap body) async {
    createdRfq = body;
    return const Ok({'id': 'rfq-new', 'status': 'draft'});
  }

  @override
  Future<Result<JsonMap>> rfq(String id) async => Ok({
    'id': id,
    'title': 'Steel rods',
    'side': 'supplier',
    'status': 'open',
    'buyer_business_id': 'buyer-9',
    'buyer_name': 'Builder Co',
    'currency': 'USD',
    'items': [
      {
        'id': 'item-1',
        'name': 'Chair',
        'quantity_milli': 100000,
        'unit': 'piece',
      },
    ],
    'invite_count': 1,
    'quotation_count': 0,
  });

  @override
  Future<Result<JsonMap>> rfqInvites(String id) async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> submitQuotation(String rfqId, JsonMap body) async {
    quotationBody = body;
    return const Ok({'id': 'q-1', 'status': 'submitted'});
  }

  @override
  Future<Result<JsonMap>> ownBusinesses() async => Ok(
    _list([
      {'id': 'own-1', 'name': 'My Business', 'status': 'verified'},
    ]),
  );

  @override
  Future<Result<JsonMap>> quotations({String? status, String? side}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> contracts({String? status, String? side}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> purchaseOrders({
    String? status,
    String? side,
  }) async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> events() async => Ok(_list(const []));
}

final class _CaptureAdapter implements HttpClientAdapter {
  final List<String> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      '${options.method} ${options.path} ${options.queryParameters}',
    );
    final Object body = switch (options.path) {
      final path when path.contains('/payments') => {
        'items': [
          {'id': 'pay-1', 'kind': 'payment', 'amount_minor': 5000},
        ],
        'total': 1,
        'limit': 100,
        'offset': 0,
      },
      final path when path.contains('/marketing/calendar') => {
        'items': [
          {'event_kind': 'campaign', 'id': 'camp-1', 'title': 'Launch'},
        ],
        'total': 1,
        'limit': 100,
        'offset': 0,
      },
      _ when options.method == 'DELETE' => <String, Object?>{},
      _ => {
        'item': {'id': 'doc-1', 'number': 'INV-0002', 'lines': <Object?>[]},
      },
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Serves three rows over two pages (limit 2) for both paged
/// endpoints, so the repository must follow hasMore.
final class _PagedAdapter implements HttpClientAdapter {
  final List<String> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final offset = options.queryParameters['offset'] as int? ?? 0;
    requests.add('${options.path} offset=$offset');
    final ids = offset == 0 ? ['row-1', 'row-2'] : ['row-3'];
    return ResponseBody.fromString(
      jsonEncode({
        'items': [
          for (final id in ids) {'id': id},
        ],
        'total': 3,
        'limit': 2,
        'offset': offset,
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'customer',
  roleName: 'Customer',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'own'),
  ],
);

Future<void> _pumpOps(
  WidgetTester tester,
  _FakeOpsRepository repo,
  List<String> keys,
  Widget home,
) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        opsRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _receipt = <String, Object?>{
  'id': 'pay-1',
  'document_id': 'doc-1',
  'kind': 'payment',
  'amount_minor': 5000,
  'currency': 'USD',
  'method': 'bank_transfer',
  'receipt_number': 'RCP-0001',
  'paid_on': '2026-12-05',
};

void main() {
  test('repository hits exact document and calendar endpoints', () async {
    final adapter = _CaptureAdapter();
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://example.invalid',
        validateStatus: (_) => true,
      ),
    )..httpClientAdapter = adapter;
    final repo = OpsRepository(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    );

    final detail = await repo.documentDetail('doc/1 x');
    final payments = await repo.documentPayments('doc/1 x');
    final deleted = await repo.deleteDocument('doc/1 x');
    final calendar = await repo.marketingCalendar(
      from: '2026-12-02',
      to: '2027-04-01',
    );

    expect(detail.valueOrNull?['number'], 'INV-0002');
    expect(payments.valueOrNull?.total, 1);
    expect(payments.valueOrNull?.items.single['id'], 'pay-1');
    expect(deleted.failureOrNull, isNull);
    expect(calendar.valueOrNull?.items.single['event_kind'], 'campaign');
    expect(adapter.requests, [
      'GET /api/v1/customer/ops/documents/doc%2F1%20x {}',
      'GET /api/v1/customer/ops/documents/doc%2F1%20x/payments '
          '{limit: 100, offset: 0}',
      'DELETE /api/v1/customer/ops/documents/doc%2F1%20x {}',
      'GET /api/v1/customer/ops/marketing/calendar '
          '{from: 2026-12-02, to: 2027-04-01, limit: 100, offset: 0}',
    ]);
  });

  test('payments and calendar follow pagination to the total', () async {
    final adapter = _PagedAdapter();
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://example.invalid',
        validateStatus: (_) => true,
      ),
    )..httpClientAdapter = adapter;
    final repo = OpsRepository(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    );

    final payments = await repo.documentPayments('doc-1', limit: 2);
    final calendar = await repo.marketingCalendar(
      from: '2026-12-02',
      to: '2027-04-01',
      limit: 2,
    );

    expect(payments.valueOrNull?.items.map((row) => row['id']), [
      'row-1',
      'row-2',
      'row-3',
    ]);
    expect(calendar.valueOrNull?.items.length, 3);
    expect(adapter.requests, [
      '/api/v1/customer/ops/documents/doc-1/payments offset=0',
      '/api/v1/customer/ops/documents/doc-1/payments offset=2',
      '/api/v1/customer/ops/marketing/calendar offset=0',
      '/api/v1/customer/ops/marketing/calendar offset=2',
    ]);
  });

  testWidgets('tapping a document opens fresh detail with receipts', (
    tester,
  ) async {
    final repo = _FakeOpsRepository(receipts: const [_receipt]);
    await _pumpOps(tester, repo, const [
      'customer.accounting.view',
      'customer.accounting.manage',
    ], const DocumentsPage());
    await tester.tap(find.text('Invoice INV-0002'));
    await tester.pumpAndSettle();
    expect(repo.detailCalls, 1);
    expect(repo.paymentsCalls, 1);
    expect(find.textContaining('Acme Retail'), findsOneWidget);
    expect(find.text('Consulting hours'), findsOneWidget);
    expect(find.textContaining('tax 10%'), findsOneWidget);
    expect(find.text('Subtotal'), findsOneWidget);
    expect(find.text('Balance'), findsOneWidget);
    expect(find.textContaining('RCP-0001'), findsOneWidget);
    expect(find.textContaining('Bank transfer'), findsOneWidget);
    expect(find.text('Delete draft'), findsOneWidget);
  });

  testWidgets('detail shows honest empty receipts state', (tester) async {
    final repo = _FakeOpsRepository();
    await _pumpOps(tester, repo, const [
      'customer.accounting.view',
    ], const DocumentsPage());
    await tester.tap(find.text('Invoice INV-0002'));
    await tester.pumpAndSettle();
    expect(find.text('No payments recorded yet.'), findsOneWidget);
  });

  testWidgets('detail failure renders verbatim', (tester) async {
    final repo = _FakeOpsRepository(
      detailFailure: const ServerFailure('Document service unavailable'),
    );
    await _pumpOps(tester, repo, const [
      'customer.accounting.view',
    ], const DocumentsPage());
    await tester.tap(find.text('Invoice INV-0002'));
    await tester.pumpAndSettle();
    expect(find.text('Document service unavailable'), findsOneWidget);
  });

  testWidgets('manage session deletes a draft after confirmation '
      'and the list refreshes', (tester) async {
    final repo = _FakeOpsRepository();
    await _pumpOps(tester, repo, const [
      'customer.accounting.view',
      'customer.accounting.manage',
    ], const DocumentsPage());
    await tester.tap(find.text('Invoice INV-0002'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete draft'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Only draft documents can be deleted'),
      findsOneWidget,
    );
    expect(find.textContaining('void it instead'), findsOneWidget);
    await tester.tap(find.text('Delete draft').last);
    await tester.pumpAndSettle();
    expect(repo.deletedId, 'doc-1');
    expect(find.text('Receipts'), findsNothing);
    expect(find.text('No documents yet'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('view-only session sees no delete affordance', (tester) async {
    final repo = _FakeOpsRepository();
    await _pumpOps(tester, repo, const [
      'customer.accounting.view',
    ], const DocumentsPage());
    await tester.tap(find.text('Invoice INV-0002'));
    await tester.pumpAndSettle();
    expect(find.text('Delete draft'), findsNothing);
  });

  testWidgets('non-draft document offers no delete even with manage', (
    tester,
  ) async {
    final repo = _FakeOpsRepository(status: 'sent');
    await _pumpOps(tester, repo, const [
      'customer.accounting.view',
      'customer.accounting.manage',
    ], const DocumentsPage());
    await tester.tap(find.text('Invoice INV-0002'));
    await tester.pumpAndSettle();
    expect(find.text('Delete draft'), findsNothing);
  });

  testWidgets('delete refusal renders verbatim and detail stays open', (
    tester,
  ) async {
    final repo = _FakeOpsRepository(
      deleteFailure: const ValidationFailure(
        'only draft documents can be deleted; void it instead',
      ),
    );
    await _pumpOps(tester, repo, const [
      'customer.accounting.view',
      'customer.accounting.manage',
    ], const DocumentsPage());
    await tester.tap(find.text('Invoice INV-0002'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete draft').last);
    await tester.pumpAndSettle();
    expect(
      find.text('only draft documents can be deleted; void it instead'),
      findsOneWidget,
    );
    expect(find.text('Receipts'), findsOneWidget);
    expect(repo.deletedId, isNull);
  });

  testWidgets('calendar tab lists campaign and content events '
      'for the labelled range', (tester) async {
    final repo = _FakeOpsRepository(
      calendarEvents: const [
        {
          'event_kind': 'campaign',
          'id': 'camp-1',
          'title': 'Winter launch',
          'channel': 'email',
          'status': 'active',
          'starts_at': '2026-12-20T00:00:00Z',
          'ends_at': '2027-01-10T00:00:00Z',
        },
        {
          'event_kind': 'content',
          'id': 'content-1',
          'title': 'Product story',
          'channel': 'blog',
          'status': 'scheduled',
          'starts_at': '2026-12-22T09:00:00Z',
          'ends_at': '2026-12-22T09:00:00Z',
        },
      ],
    );
    await _pumpOps(tester, repo, const [
      'customer.marketing.view',
    ], const MarketingDepthPage());
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Winter launch'), findsOneWidget);
    expect(find.text('Product story'), findsOneWidget);
    expect(find.textContaining('Campaign · Email · Active'), findsOneWidget);
    expect(find.textContaining('Content · Blog · Scheduled'), findsOneWidget);
    expect(
      find.textContaining('Campaigns and scheduled content from'),
      findsOneWidget,
    );
    expect(repo.calendarCalls, 1);
    final from = DateTime.parse(repo.calendarFrom!);
    final to = DateTime.parse(repo.calendarTo!);
    expect(to.difference(from).inDays, 120);
  });

  testWidgets('calendar tab shows honest empty state', (tester) async {
    final repo = _FakeOpsRepository();
    await _pumpOps(tester, repo, const [
      'customer.marketing.view',
    ], const MarketingDepthPage());
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('No marketing events in this range'), findsOneWidget);
  });

  testWidgets('calendar fetches nothing without marketing view', (
    tester,
  ) async {
    final repo = _FakeOpsRepository();
    await _pumpOps(tester, repo, const [], const MarketingDepthPage());
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Not available for your account'), findsOneWidget);
    expect(repo.calendarCalls, 0);
  });

  Future<void> pumpB2b(WidgetTester tester, _FakeB2b fake) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          b2bRepositoryProvider.overrideWithValue(fake),
          capabilitiesProvider.overrideWithValue(
            _caps(const ['customer.b2b.view', 'customer.b2b.manage']),
          ),
        ],
        child: MaterialApp(
          theme: LtTheme.light(),
          home: const Scaffold(body: B2bPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('RFQs'));
    await tester.pumpAndSettle();
  }

  testWidgets('comma decimal RFQ budget is rejected with guidance', (
    tester,
  ) async {
    final fake = _FakeB2b();
    await pumpB2b(tester, fake);
    await tester.tap(find.text('New RFQ'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Desks');
    await tester.enterText(
      find.widgetWithText(TextField, 'Item 1 name'),
      'Desk',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Budget (optional)'),
      '19,99',
    );
    await tester.tap(find.text('Create draft'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Use a dot for decimal amounts'),
      findsOneWidget,
    );
    expect(fake.createdRfq, isNull);
  });

  testWidgets('comma decimal quotation price blocks submission', (
    tester,
  ) async {
    final fake = _FakeB2b();
    await pumpB2b(tester, fake);
    await tester.tap(find.text('Steel rods'));
    await tester.pumpAndSettle();
    expect(find.text('Your quotation'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Unit price'),
      '19,99',
    );
    await tester.tap(find.text('Submit quotation'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Use a dot for decimal prices'), findsOneWidget);
    expect(fake.quotationBody, isNull);
  });
}
