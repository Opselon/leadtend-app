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

final class _FakeB2b implements B2bRepository {
  String? lastAction;

  JsonMap _list(List<JsonMap> items) => {
    'items': items,
    'total': items.length,
    'limit': 100,
    'offset': 0,
  };

  @override
  Future<Result<JsonMap>> stats() async => const Ok({
    'directory_public_businesses': 3,
    'relationships': 1,
    'rfqs_open_as_buyer': 1,
    'rfq_invites_pending_as_supplier': 0,
    'quotations_submitted_as_supplier': 1,
    'contracts_active': 1,
    'purchase_orders_open_as_buyer': 1,
    'purchase_orders_open_as_supplier': 0,
  });

  @override
  Future<Result<JsonMap>> directory({String? q, String? category}) async => Ok(
    _list([
      {
        'business_id': 'b1',
        'name': 'Acme Supply',
        'verified': true,
        'category': 'Wholesale',
        'city': 'Dubai',
        'country': 'AE',
        'min_order_minor': 50000,
        'currency': 'USD',
      },
    ]),
  );

  @override
  Future<Result<JsonMap>> relationships({String? status}) async => Ok(
    _list([
      {
        'id': 'r1',
        'supplier_name': 'Acme Supply',
        'supplier_verified': true,
        'status': 'qualified',
        'qualification_score': 82,
        'note_count': 2,
        'created_at': '2026-12-01T00:00:00Z',
      },
    ]),
  );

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
        'id': 'rfq1',
        'title': 'Office chairs x100',
        'side': 'buyer',
        'status': 'open',
        'budget_minor': 200000,
        'currency': 'USD',
        'invite_count': 2,
        'quotation_count': 1,
      },
    ]),
  );

  @override
  Future<Result<JsonMap>> quotations({String? status, String? side}) async =>
      Ok(
        _list([
          {
            'id': 'q1',
            'rfq_title': 'Office chairs x100',
            'supplier_name': 'Acme Supply',
            'side': 'buyer',
            'status': 'submitted',
            'total_minor': 180000,
            'currency': 'USD',
          },
        ]),
      );

  @override
  Future<Result<JsonMap>> contracts({String? status, String? side}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> purchaseOrders({
    String? status,
    String? side,
  }) async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> events() async => Ok(
    _list([
      {
        'id': 'e1',
        'entity_type': 'rfq',
        'from_status': 'draft',
        'to_status': 'open',
        'created_at': '2026-12-28T00:00:00Z',
      },
    ]),
  );
  @override
  Future<Result<JsonMap>> createPurchaseOrder(JsonMap body) async =>
      const Ok({});

  @override
  Future<Result<JsonMap>> directoryEntry(String businessId) async =>
      const Ok({'business_id': 'b1', 'name': 'Acme Supply'});

  @override
  Future<Result<JsonMap>> createRfq(JsonMap body) async => const Ok({});

  @override
  Future<Result<JsonMap>> rfq(String id) async => const Ok({});

  @override
  Future<Result<JsonMap>> rfqInvites(String id) async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> inviteSupplier(String rfqId, JsonMap body) async =>
      const Ok({});

  @override
  Future<Result<JsonMap>> submitQuotation(String rfqId, JsonMap body) async =>
      const Ok({});

  @override
  Future<Result<JsonMap>> ownBusinesses() async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> action(String path) async {
    lastAction = path;
    return const Ok({});
  }
}

void main() {
  testWidgets('B2B page renders live stats, directory, RFQs and '
      'quotations from the repository', (tester) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _FakeB2b();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          b2bRepositoryProvider.overrideWithValue(fake),
          capabilitiesProvider.overrideWithValue(
            const Capabilities(
              roleKey: 'customer',
              roleName: 'Customer',
              permissions: [
                GrantedPermission(key: 'customer.b2b.view', scope: 'own'),
                GrantedPermission(key: 'customer.b2b.manage', scope: 'own'),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: LtTheme.light(),
          home: const Scaffold(body: B2bPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('B2B commerce'), findsOneWidget);
    expect(find.text('Directory businesses'), findsOneWidget);
    expect(find.text('Recent activity'), findsOneWidget);

    await tester.tap(find.text('Directory'));
    await tester.pumpAndSettle();
    expect(find.text('Acme Supply'), findsOneWidget);

    await tester.tap(find.text('RFQs'));
    await tester.pumpAndSettle();
    expect(find.text('Office chairs x100'), findsOneWidget);

    await tester.tap(find.text('Quotations'));
    await tester.pumpAndSettle();
    expect(find.text('Accept quotation'), findsNothing);
    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    expect(find.text('Accept quotation'), findsOneWidget);
    await tester.tap(find.text('Accept quotation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(fake.lastAction, 'quotations/q1/accept');

    await tester.tap(find.text('Contracts'));
    await tester.pumpAndSettle();
    expect(find.text('No contracts'), findsOneWidget);
  });

  test('b2bItemsOf reads the paginated envelope', () {
    expect(
      b2bItemsOf({
        'items': [
          {'id': '1'},
        ],
      }).single['id'],
      '1',
    );
    expect(b2bItemsOf(const {}), isEmpty);
  });
}
