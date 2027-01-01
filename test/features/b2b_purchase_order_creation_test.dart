// Why: purchase-order creation (`POST
// /customer/b2b/purchase-orders`, `customer.b2b.manage`) is the
// last unwired B2B document creation; these tests pin the exact
// PurchaseOrderInput payload for both server paths (active
// contract with proposal copy, direct qualified-supplier order),
// the manage-only affordance, and verbatim server refusals.
// Fixtures mirror the documented DTO shapes only; no sample
// business data ships in the app.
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

final class _FakeB2b extends Fake implements B2bRepository {
  JsonMap? createdBody;
  Failure? createFailure;

  JsonMap _list(List<JsonMap> items) => {
    'items': items,
    'total': items.length,
    'limit': 100,
    'offset': 0,
  };

  @override
  Future<Result<JsonMap>> stats() async => const Ok({
    'directory_public_businesses': 1,
    'relationships': 1,
    'rfqs_open_as_buyer': 0,
    'rfq_invites_pending_as_supplier': 0,
    'quotations_submitted_as_supplier': 0,
    'contracts_active': 1,
    'purchase_orders_open_as_buyer': 0,
    'purchase_orders_open_as_supplier': 0,
  });

  @override
  Future<Result<JsonMap>> directory({String? q, String? category}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> relationships({String? status}) async => Ok(
    _list([
      {
        'id': 'rel-1',
        'buyer_business_id': 'own-1',
        'supplier_business_id': 'sup-1',
        'supplier_name': 'Acme Supply',
        'supplier_verified': true,
        'status': 'qualified',
        'note_count': 0,
      },
      {
        'id': 'rel-2',
        'buyer_business_id': 'own-1',
        'supplier_business_id': 'sup-2',
        'supplier_name': 'Prospect Parts',
        'supplier_verified': true,
        'status': 'prospect',
        'note_count': 0,
      },
    ]),
  );

  @override
  Future<Result<JsonMap>> rfqs({String? status, String? side}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> quotations({String? status, String? side}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> contracts({String? status, String? side}) async => Ok(
    _list([
      {
        'id': 'contract-1',
        'buyer_business_id': 'own-1',
        'buyer_name': 'My Business',
        'supplier_business_id': 'sup-1',
        'supplier_name': 'Acme Supply',
        'title': 'Chairs supply',
        'status': 'active',
        'side': 'buyer',
        'currency': 'EUR',
        'total_minor': 50000,
      },
      {
        'id': 'contract-2',
        'buyer_business_id': 'other-1',
        'buyer_name': 'Other Buyer',
        'supplier_business_id': 'own-1',
        'supplier_name': 'My Business',
        'title': 'We supply them',
        'status': 'active',
        'side': 'supplier',
        'currency': 'USD',
        'total_minor': 10000,
      },
    ]),
  );

  @override
  Future<Result<JsonMap>> purchaseOrders({
    String? status,
    String? side,
  }) async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> createPurchaseOrder(JsonMap body) async {
    createdBody = body;
    if (createFailure != null) return Err(createFailure!);
    return Ok({
      'id': 'po-1',
      'reference': 'PO-000001',
      'status': body['status'],
      'side': 'buyer',
      'buyer_name': 'My Business',
      'supplier_name': 'Acme Supply',
      'currency': body['currency'] ?? 'EUR',
      'total_minor': 50000,
    });
  }

  @override
  Future<Result<JsonMap>> events() async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> ownBusinesses() async => Ok(
    _list([
      {'id': 'own-1', 'name': 'My Business'},
    ]),
  );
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
  await tester.ensureVisible(find.text('Purchase orders'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Purchase orders'));
  await tester.pumpAndSettle();
}

void main() {
  group('payload contract (backend PurchaseOrderInput)', () {
    test('direct order: priced items, milli/minor, currency '
        'uppercased, empties omitted', () {
      final payload = buildPurchaseOrderPayload(
        buyerBusinessId: 'own-1',
        supplierBusinessId: 'sup-1',
        reference: ' ',
        currency: 'eur',
        issued: true,
        items: const [
          B2bLineDraft(
            name: 'Chair',
            quantity: 2.5,
            unit: 'piece',
            unitPriceMinor: 1999,
          ),
        ],
      );
      expect(payload.error, isNull);
      expect(payload.body, {
        'buyer_business_id': 'own-1',
        'supplier_business_id': 'sup-1',
        'currency': 'EUR',
        'status': 'issued',
        'items': [
          {
            'name': 'Chair',
            'quantity_milli': 2500,
            'unit': 'piece',
            'unit_price_minor': 1999,
          },
        ],
      });
    });

    test('contract order: empty items allowed, currency omitted '
        '(contract currency wins server-side)', () {
      final payload = buildPurchaseOrderPayload(
        buyerBusinessId: 'own-1',
        supplierBusinessId: 'sup-1',
        contractId: 'contract-1',
        currency: 'USD',
        issued: false,
        items: const [],
      );
      expect(payload.error, isNull);
      expect(payload.body, {
        'buyer_business_id': 'own-1',
        'supplier_business_id': 'sup-1',
        'contract_id': 'contract-1',
        'status': 'draft',
        'items': <Object?>[],
      });
    });

    test('validation mirrors the server rules', () {
      const priced = B2bLineDraft(
        name: 'Chair',
        quantity: 1,
        unitPriceMinor: 100,
      );
      expect(
        buildPurchaseOrderPayload(
          buyerBusinessId: 'own-1',
          supplierBusinessId: 'own-1',
          issued: true,
          items: const [priced],
        ).error,
        'buyer and supplier must be different businesses',
      );
      expect(
        buildPurchaseOrderPayload(
          buyerBusinessId: 'own-1',
          supplierBusinessId: 'sup-1',
          issued: true,
          items: const [],
        ).error,
        'a purchase order needs at least one priced line item',
      );
      expect(
        buildPurchaseOrderPayload(
          buyerBusinessId: 'own-1',
          supplierBusinessId: 'sup-1',
          currency: 'US',
          issued: true,
          items: const [priced],
        ).error,
        'currency must be a 3-letter ISO 4217 code',
      );
      expect(
        buildPurchaseOrderPayload(
          buyerBusinessId: 'own-1',
          supplierBusinessId: 'sup-1',
          reference: 'x' * 81,
          issued: true,
          items: const [priced],
        ).error,
        contains('80 characters'),
      );
      expect(
        buildPurchaseOrderPayload(
          buyerBusinessId: 'own-1',
          supplierBusinessId: 'sup-1',
          issued: true,
          items: const [B2bLineDraft(name: 'Chair', quantity: 1)],
        ).error,
        contains('unit price'),
      );
    });
  });

  group('creation dialog', () {
    testWidgets('contract order with no typed items copies the '
        'proposal server-side', (tester) async {
      final fake = _FakeB2b();
      await _pump(tester, fake, ['customer.b2b.view', 'customer.b2b.manage']);
      await tester.tap(find.byKey(const Key('b2b-new-purchase-order')));
      await tester.pumpAndSettle();
      // Only the active buyer-side contract is offered.
      expect(find.textContaining('Chairs supply'), findsOneWidget);
      expect(find.textContaining('We supply them'), findsNothing);
      await tester.tap(find.text('Issue purchase order'));
      await tester.pumpAndSettle();
      expect(fake.createdBody, {
        'buyer_business_id': 'own-1',
        'supplier_business_id': 'sup-1',
        'contract_id': 'contract-1',
        'status': 'issued',
        'items': <Object?>[],
      });
      expect(find.textContaining('PO-000001'), findsWidgets);
    });

    testWidgets('direct order offers only qualified/active '
        'suppliers and sends priced items', (tester) async {
      final fake = _FakeB2b();
      await _pump(tester, fake, ['customer.b2b.view', 'customer.b2b.manage']);
      await tester.tap(find.byKey(const Key('b2b-new-purchase-order')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Direct order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supplier'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Acme Supply (Qualified)'), findsOneWidget);
      expect(find.textContaining('Prospect Parts'), findsNothing);
      await tester.tap(find.textContaining('Acme Supply (Qualified)'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Item 1 name'),
        'Chair',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Unit price'),
        '19.99',
      );
      await tester.tap(find.text('Issue purchase order'));
      await tester.pumpAndSettle();
      expect(fake.createdBody?['contract_id'], isNull);
      expect(fake.createdBody?['currency'], 'USD');
      expect(fake.createdBody?['items'], [
        {'name': 'Chair', 'quantity_milli': 1000, 'unit_price_minor': 1999},
      ]);
    });

    testWidgets('server refusal renders verbatim and keeps the '
        'dialog open', (tester) async {
      final fake = _FakeB2b()
        ..createFailure = const ValidationFailure(
          'purchase order reference already exists for this buyer',
        );
      await _pump(tester, fake, ['customer.b2b.view', 'customer.b2b.manage']);
      await tester.tap(find.byKey(const Key('b2b-new-purchase-order')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Issue purchase order'));
      await tester.pumpAndSettle();
      expect(
        find.text('purchase order reference already exists for this buyer'),
        findsOneWidget,
      );
      expect(find.text('Issue purchase order'), findsOneWidget);
    });

    testWidgets('comma decimal price is rejected, never '
        'mispriced', (tester) async {
      final fake = _FakeB2b();
      await _pump(tester, fake, ['customer.b2b.view', 'customer.b2b.manage']);
      await tester.tap(find.byKey(const Key('b2b-new-purchase-order')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Item 1 name'),
        'Chair',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Unit price'),
        '19,99',
      );
      await tester.tap(find.text('Issue purchase order'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Use a dot for decimal prices'),
        findsOneWidget,
      );
      expect(fake.createdBody, isNull);
    });

    testWidgets('view-only session sees no creation affordance', (
      tester,
    ) async {
      final fake = _FakeB2b();
      await _pump(tester, fake, ['customer.b2b.view']);
      expect(find.byKey(const Key('b2b-new-purchase-order')), findsNothing);
      expect(find.text('No purchase orders'), findsOneWidget);
      expect(fake.createdBody, isNull);
    });
  });
}
