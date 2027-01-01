import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:leadtend_app/features/b2b_commerce/presentation/pages/b2b_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

///: B2B RFQ creation, detail, invites and supplier
/// quotation submission, wired to the real `/customer/b2b/*`
/// contract (backend ADR 0048). Fixtures mirror the documented
/// DTO shapes only; no sample business data ships in the app.
final class _FakeB2b implements B2bRepository {
  int ownBusinessesCalls = 0;
  int rfqDetailCalls = 0;
  int inviteListCalls = 0;
  JsonMap? createdRfq;
  JsonMap? invitedBody;
  JsonMap? quotationBody;
  String? directoryEntryId;

  JsonMap _list(List<JsonMap> items) => {
    'items': items,
    'total': items.length,
    'limit': 100,
    'offset': 0,
  };

  @override
  Future<Result<JsonMap>> stats() async => const Ok({
    'directory_public_businesses': 2,
    'relationships': 0,
    'rfqs_open_as_buyer': 1,
    'rfq_invites_pending_as_supplier': 1,
    'quotations_submitted_as_supplier': 0,
    'contracts_active': 0,
    'purchase_orders_open_as_buyer': 0,
    'purchase_orders_open_as_supplier': 0,
  });

  @override
  Future<Result<JsonMap>> directory({String? q, String? category}) async => Ok(
    _list([
      {
        'business_id': 'sup-1',
        'name': 'Acme Supply',
        'verified': true,
        'currency': 'USD',
      },
      {
        'business_id': 'sup-2',
        'name': 'Beta Wholesale',
        'verified': true,
        'currency': 'USD',
      },
    ]),
  );

  @override
  Future<Result<JsonMap>> directoryEntry(String businessId) async {
    directoryEntryId = businessId;
    return const Ok({
      'business_id': 'sup-1',
      'name': 'Acme Supply',
      'verified': true,
      'headline': 'Industrial supplies',
      'capabilities': ['Fasteners'],
      'currency': 'USD',
    });
  }

  @override
  Future<Result<JsonMap>> relationships({String? status}) async =>
      Ok(_list(const []));

  @override
  @override
  Future<Result<JsonMap>> qualifyRelationship(String id) async => const Ok({});

  @override
  Future<Result<JsonMap>> createRelationship(JsonMap body) async =>
      const Ok({});

  @override
  Future<Result<JsonMap>> updateRelationshipStatus(
    String id,
    JsonMap body,
  ) async => const Ok({});

  @override
  Future<Result<JsonMap>> relationshipNotes(
    String id, {
    int offset = 0,
  }) async => const Ok({'items': [], 'total': 0, 'limit': 50, 'offset': 0});

  @override
  Future<Result<JsonMap>> addRelationshipNote(String id, JsonMap body) async =>
      const Ok({});

  @override
  Future<Result<JsonMap>> rfqs({String? status, String? side}) async => Ok(
    _list([
      {
        'id': 'rfq-buyer',
        'title': 'Office chairs',
        'side': 'buyer',
        'status': 'open',
        'buyer_business_id': 'own-1',
        'buyer_name': 'My Business',
        'currency': 'USD',
        'invite_count': 1,
        'quotation_count': 0,
      },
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
  Future<Result<JsonMap>> rfq(String id) async {
    rfqDetailCalls++;
    return Ok({
      'id': id,
      'title': id == 'rfq-supplier' ? 'Steel rods' : 'Office chairs',
      'side': id == 'rfq-supplier' ? 'supplier' : 'buyer',
      'status': 'open',
      'buyer_business_id': id == 'rfq-supplier' ? 'buyer-9' : 'own-1',
      'buyer_name': id == 'rfq-supplier' ? 'Builder Co' : 'My Business',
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
  }

  @override
  Future<Result<JsonMap>> rfqInvites(String id) async {
    inviteListCalls++;
    return Ok(
      _list([
        {
          'id': 'inv-1',
          'rfq_id': id,
          'supplier_business_id': 'sup-1',
          'supplier_name': 'Acme Supply',
          'status': 'invited',
        },
      ]),
    );
  }

  @override
  Future<Result<JsonMap>> inviteSupplier(String rfqId, JsonMap body) async {
    invitedBody = body;
    return const Ok({'id': 'inv-2', 'status': 'invited'});
  }

  @override
  Future<Result<JsonMap>> submitQuotation(String rfqId, JsonMap body) async {
    quotationBody = body;
    return const Ok({'id': 'q-1', 'status': 'submitted'});
  }

  @override
  Future<Result<JsonMap>> ownBusinesses() async {
    ownBusinessesCalls++;
    return Ok(
      _list([
        {'id': 'own-1', 'name': 'My Business', 'status': 'verified'},
      ]),
    );
  }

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
  Future<Result<JsonMap>> createPurchaseOrder(JsonMap body) async =>
      const Ok({});

  @override
  Future<Result<JsonMap>> events() async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> action(String path) async => const Ok({});
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'customer',
  roleName: 'Customer',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'own'),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  _FakeB2b fake,
  List<String> keys,
) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        b2bRepositoryProvider.overrideWithValue(fake),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: const Scaffold(body: B2bPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (backend RfqInput/RfqInviteInput/'
      'QuotationInput)', () {
    test('RFQ payload omits empties, converts milli/minor, '
        'uppercases currency', () {
      final payload = buildRfqPayload(
        buyerBusinessId: 'own-1',
        title: '  Chairs  ',
        description: ' ',
        currency: 'eur',
        budgetMinor: 200000,
        open: true,
        supplierBusinessIds: const ['sup-1'],
        items: const [
          B2bLineDraft(name: 'Chair', quantity: 2.5, unit: 'piece'),
        ],
      );
      expect(payload.error, isNull);
      expect(payload.body, {
        'buyer_business_id': 'own-1',
        'title': 'Chairs',
        'currency': 'EUR',
        'budget_minor': 200000,
        'status': 'open',
        'supplier_business_ids': ['sup-1'],
        'items': [
          {'name': 'Chair', 'quantity_milli': 2500, 'unit': 'piece'},
        ],
      });
    });

    test('RFQ validation mirrors the server rules', () {
      const item = B2bLineDraft(name: 'Chair', quantity: 1);
      expect(
        buildRfqPayload(
          buyerBusinessId: null,
          title: 'T',
          open: false,
          supplierBusinessIds: const [],
          items: const [item],
        ).error,
        contains('buying business'),
      );
      expect(
        buildRfqPayload(
          buyerBusinessId: 'own-1',
          title: 'T',
          open: true,
          supplierBusinessIds: const [],
          items: const [item],
        ).error,
        contains('at least one invited supplier'),
      );
      expect(
        buildRfqPayload(
          buyerBusinessId: 'own-1',
          title: 'T',
          open: false,
          supplierBusinessIds: const ['own-1'],
          items: const [item],
        ).error,
        contains('own business'),
      );
      expect(
        buildRfqPayload(
          buyerBusinessId: 'own-1',
          title: 'T',
          currency: 'US',
          open: false,
          supplierBusinessIds: const [],
          items: const [item],
        ).error,
        contains('3-letter'),
      );
      expect(
        buildRfqPayload(
          buyerBusinessId: 'own-1',
          title: 'T',
          open: false,
          supplierBusinessIds: const [],
          items: const [],
        ).error,
        contains('at least one line item'),
      );
      expect(
        buildRfqPayload(
          buyerBusinessId: 'own-1',
          title: 'T',
          open: false,
          supplierBusinessIds: const [],
          items: const [B2bLineDraft(name: 'Chair', quantity: 0)],
        ).error,
        contains('greater than zero'),
      );
    });

    test('invite and quotation payloads are exact', () {
      expect(buildRfqInvitePayload('sup-1').body, {
        'supplier_business_id': 'sup-1',
      });
      expect(buildRfqInvitePayload(null).error, isNotNull);
      final quote = buildQuotationPayload(
        supplierBusinessId: 'own-1',
        submitted: true,
        leadTimeDays: 7,
        items: const [
          B2bLineDraft(name: 'Chair', quantity: 100, unitPriceMinor: 1800),
        ],
      );
      expect(quote.error, isNull);
      expect(quote.body, {
        'supplier_business_id': 'own-1',
        'status': 'submitted',
        'lead_time_days': 7,
        'items': [
          {'name': 'Chair', 'quantity_milli': 100000, 'unit_price_minor': 1800},
        ],
      });
      expect(
        buildQuotationPayload(
          supplierBusinessId: 'own-1',
          submitted: true,
          leadTimeDays: 4000,
          items: const [
            B2bLineDraft(name: 'Chair', quantity: 1, unitPriceMinor: 1),
          ],
        ).error,
        contains('3650'),
      );
      expect(
        buildQuotationPayload(
          supplierBusinessId: 'own-1',
          submitted: true,
          items: const [B2bLineDraft(name: 'Chair', quantity: 1)],
        ).error,
        contains('unit price'),
      );
    });
  });

  testWidgets('view-only session: no trading controls, no own-'
      'business fetch', (tester) async {
    final fake = _FakeB2b();
    await _pump(tester, fake, const ['customer.b2b.view']);
    expect(fake.ownBusinessesCalls, 0);
    await tester.tap(find.text('RFQs'));
    await tester.pumpAndSettle();
    expect(find.text('Office chairs'), findsOneWidget);
    expect(find.text('New RFQ'), findsNothing);
    expect(find.byTooltip('Actions'), findsNothing);
  });

  testWidgets('manage session creates an open RFQ with invited '
      'supplier', (tester) async {
    final fake = _FakeB2b();
    await _pump(tester, fake, const [
      'customer.b2b.view',
      'customer.b2b.manage',
    ]);
    expect(fake.ownBusinessesCalls, 1);
    await tester.tap(find.text('RFQs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New RFQ'));
    await tester.pumpAndSettle();
    expect(find.text('New request for quotation'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Desks for HQ',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Item 1 name'),
      'Desk',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '10');
    await tester.tap(find.widgetWithText(FilterChip, 'Acme Supply'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create and open'));
    await tester.pumpAndSettle();
    expect(fake.createdRfq, isNotNull);
    expect(fake.createdRfq!['buyer_business_id'], 'own-1');
    expect(fake.createdRfq!['title'], 'Desks for HQ');
    expect(fake.createdRfq!['status'], 'open');
    expect(fake.createdRfq!['supplier_business_ids'], ['sup-1']);
    expect(fake.createdRfq!['items'], [
      {'name': 'Desk', 'quantity_milli': 10000},
    ]);
  });

  testWidgets('buyer opens RFQ detail, sees invites, invites '
      'another supplier', (tester) async {
    final fake = _FakeB2b();
    await _pump(tester, fake, const [
      'customer.b2b.view',
      'customer.b2b.manage',
    ]);
    await tester.tap(find.text('RFQs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Office chairs'));
    await tester.pumpAndSettle();
    expect(fake.rfqDetailCalls, 1);
    expect(fake.inviteListCalls, 1);
    expect(find.text('Invited suppliers'), findsOneWidget);
    expect(find.text('Acme Supply'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beta Wholesale').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Invite'));
    await tester.pumpAndSettle();
    expect(fake.invitedBody, {'supplier_business_id': 'sup-2'});
  });

  testWidgets('invited supplier submits a priced quotation', (tester) async {
    final fake = _FakeB2b();
    await _pump(tester, fake, const [
      'customer.b2b.view',
      'customer.b2b.manage',
    ]);
    await tester.tap(find.text('RFQs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Steel rods'));
    await tester.pumpAndSettle();
    expect(find.text('Your quotation'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Unit price'), '18');
    await tester.tap(find.text('Submit quotation'));
    await tester.pumpAndSettle();
    expect(fake.quotationBody, isNotNull);
    expect(fake.quotationBody!['supplier_business_id'], 'own-1');
    expect(fake.quotationBody!['status'], 'submitted');
    expect(fake.quotationBody!['items'], [
      {
        'name': 'Chair',
        'quantity_milli': 100000,
        'unit': 'piece',
        'unit_price_minor': 1800,
      },
    ]);
  });

  testWidgets('directory tap fetches the verified profile detail', (
    tester,
  ) async {
    final fake = _FakeB2b();
    await _pump(tester, fake, const ['customer.b2b.view']);
    await tester.tap(find.text('Directory'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Acme Supply'));
    await tester.pumpAndSettle();
    expect(fake.directoryEntryId, 'sup-1');
    expect(find.text('Verified business'), findsOneWidget);
    expect(find.textContaining('Industrial supplies'), findsOneWidget);
  });

  testWidgets('malformed budget is rejected, never silently '
      'dropped (Codex P2)', (tester) async {
    final fake = _FakeB2b();
    await _pump(tester, fake, const [
      'customer.b2b.view',
      'customer.b2b.manage',
    ]);
    await tester.tap(find.text('RFQs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New RFQ'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Desks');
    await tester.enterText(
      find.widgetWithText(TextField, 'Item 1 name'),
      'Desk',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Budget (optional)'),
      'not-a-number',
    );
    await tester.tap(find.text('Create draft'));
    await tester.pumpAndSettle();
    expect(find.text('Budget must be a number.'), findsOneWidget);
    expect(fake.createdRfq, isNull);
  });
}
