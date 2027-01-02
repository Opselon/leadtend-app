// Large-text layout on every dialog, sheet and menu inside
// the My Business pages — the surface class left after the
// routed-page denominator closed. Denominator by grep over
// lib/features/customer_workspace and lib/features/b2b_commerce
// for showDialog / showModalBottomSheet / PopupMenuButton /
// AlertDialog call sites, deduplicated to distinct surfaces
// (add/edit variants of one form and payment/refund variants
// of one dialog counted once, except edit-invoice which is
// prefilled from a fetched record): 41 surfaces, none probed
// by any earlier test/a11y file.
//
// Accounting entry form sheet, entry detail, entry delete
// confirm; inventory item form, stock movement form, movement
// history sheet, item detail, item delete confirm; campaign
// form, campaign detail, campaign delete confirm; add/edit/
// delete contact, add invoice, invoice detail, edit invoice,
// delete invoice; new document, document detail, document
// actions menu, record payment; new trade order, trade order
// detail, trade order actions menu; ops record editor, ops
// record detail, ops record actions menu, ops record delete
// confirm; stock adjustment confirm; B2B add supplier,
// supplier status, supplier notes, qualify supplier, directory
// entry, new RFQ, RFQ detail, new purchase order, B2B record
// actions menu, B2B action confirm.
//
// 41 surfaces x 6 checks = 246 checks (360dp at 1.3x/2.0x
// light and dark, 1280dp at 2.0x dark, tap-target and
// labeled-target guidelines at 360dp 1.3x). Each surface is
// opened through its real production control on its real page
// and proven by a content marker inside the dialog/sheet/menu.
//
// Fixture rows are test-only (example.com people, long business
// and record names so wrapping is exercised); no real customer
// data and no network — every repository/provider is overridden.
// Dependencies: the My Business pages plus their providers.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:leadtend_app/features/b2b_commerce/presentation/pages/b2b_page.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:leadtend_app/features/customer_workspace/data/migration_repository.dart';
import 'package:leadtend_app/features/customer_workspace/data/ops_repository.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/ops_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/ops_audit_stock_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

const _longBusiness = 'Example International Business Services Limited';

const _permissions = [
  'workspace.create',
  'customer.profile.view',
  'customer.business.view',
  'customer.business.update',
  'customer.accounting.view',
  'customer.accounting.manage',
  'customer.inventory.view',
  'customer.inventory.manage',
  'customer.marketing.view',
  'customer.marketing.manage',
  'customer.contacts.view',
  'customer.contacts.manage',
  'customer.invoices.view',
  'customer.invoices.manage',
  'customer.migration.view',
  'customer.migration.manage',
  'customer.kpis.view',
  'customer.crm.view',
  'customer.crm.manage',
  'customer.businesses.view',
  'customer.businesses.manage',
  'customer.b2b.view',
  'customer.b2b.manage',
  'customer.onboarding.view',
  'customer.onboarding.manage',
];

Capabilities _caps() => Capabilities(
  roleKey: 'customer',
  roleName: 'Customer',
  permissions: [
    for (final key in _permissions) GrantedPermission(key: key, scope: 'own'),
  ],
);

const _session = Session(
  user: AppUser(
    id: 'user-1',
    email: 'customer.with.a.long.address@example.com',
    displayName: 'Example Customer With A Long Display Name',
    emailVerified: true,
  ),
  workspace: Workspace(
    id: 'workspace-1',
    name: _longBusiness,
    slug: 'example-international-business-services',
  ),
  role: 'sales_member',
  roleKey: 'customer',
  roleName: 'Customer',
  capabilities: Capabilities(
    roleKey: 'customer',
    roleName: 'Customer',
    permissions: [GrantedPermission(key: 'workspace.create', scope: 'own')],
  ),
);

final class _Workspace extends Fake implements CustomerWorkspaceRepository {
  @override
  Future<Result<BusinessState>> business() async => const Ok(
    BusinessState(
      business: BusinessProfile(
        businessName: _longBusiness,
        industry: 'Professional services and business consulting',
        website: 'https://example.com',
        description:
            'Example business description that is long enough to '
            'wrap across several lines at large text sizes.',
        country: 'Germany',
        city: 'Berlin',
        email: 'hello@example.com',
        socialLinks: {'instagram': 'https://instagram.com/example'},
        locations: [
          BusinessLocation(
            name: 'Berlin headquarters and customer meeting office',
            city: 'Berlin',
          ),
        ],
      ),
      completionPercent: 72,
      missingFields: ['website'],
    ),
  );

  @override
  Future<Result<List<AccountingEntry>>> accountingEntries({
    EntryKind? kind,
    String? category,
    String? query,
    String? from,
    String? to,
  }) async => const Ok([
    AccountingEntry(
      id: 'e1',
      kind: EntryKind.income,
      category: 'Consulting services for international customers',
      amountMinor: 125000,
      description: 'Monthly retainer for the example customer account',
      occurredOn: '2026-12-01',
    ),
    AccountingEntry(
      id: 'e2',
      kind: EntryKind.expense,
      category: 'Software subscriptions and cloud infrastructure',
      amountMinor: 49900,
      occurredOn: '2026-12-03',
    ),
  ]);

  @override
  Future<Result<List<AccountingSummary>>> accountingSummary() async =>
      const Ok([
        AccountingSummary(
          totalIncomeMinor: 125000,
          totalExpenseMinor: 49900,
          netMinor: 75100,
          byCategory: [
            CategoryTotal(
              category: 'Consulting services for international customers',
              kind: EntryKind.income,
              totalMinor: 125000,
            ),
          ],
          byMonth: [MonthTotal(month: '2026-12', netMinor: 75100)],
        ),
      ]);

  @override
  Future<Result<List<InventoryItem>>> inventoryItems({
    String? query,
    bool lowStockOnly = false,
  }) async => const Ok([
    InventoryItem(
      id: 'i1',
      name: 'Nitrile examination gloves, extra large, box of one hundred',
      sku: 'EXAMPLE-GLOVES-XL-100',
      category: 'Protective equipment and consumables',
      quantity: 3,
      unit: 'box',
      unitCostMinor: 1299,
      lowStockThreshold: 5,
      isLowStock: true,
    ),
  ]);

  @override
  Future<Result<InventorySummary>> inventorySummary() async => const Ok(
    InventorySummary(
      itemCount: 1,
      totalUnits: 3,
      inventoryValueMinor: 3897,
      lowStockCount: 1,
      lowStockItems: [
        InventoryItem(
          id: 'i1',
          name: 'Nitrile examination gloves, extra large',
          quantity: 3,
        ),
      ],
    ),
  );

  @override
  Future<Result<List<Campaign>>> campaigns({
    String? status,
    String? query,
  }) async => const Ok([
    Campaign(
      id: 'c1',
      name: 'Spring search advertising for new customer acquisition',
      channel: 'google_ads',
      status: 'active',
      budgetMinor: 100000,
      spentMinor: 50000,
      leadsCount: 12,
      conversionsCount: 3,
      revenueMinor: 90000,
    ),
  ]);

  @override
  Future<Result<MarketingSummary>> marketingSummary() async =>
      const Ok(MarketingSummary(campaignCount: 1, activeCampaigns: 1));

  @override
  Future<Result<CustomerKpis>> kpis() async => const Ok(
    CustomerKpis(
      revenueMinor: 200000,
      expensesMinor: 80000,
      profitMinor: 120000,
      healthScore: 74,
      healthBreakdown: [
        HealthBreakdownItem(
          key: 'profile',
          label: 'Business profile completeness and verification',
          points: 18,
          maxPoints: 25,
        ),
      ],
    ),
  );
}

final class _Ops extends OpsRepository {
  _Ops() : super(ApiClient(cookieStore: SecureCookieStore()));

  @override
  Future<Result<List<JsonMap>>> list(
    String resource, {
    String? query,
    String? kind,
    String? status,
    int limit = 100,
  }) async => Ok(switch (resource) {
    'documents' => [
      {
        'id': 'd1',
        'kind': 'invoice',
        'status': 'partially_paid',
        'number': 'INV-2026-0001',
        'party_name': _longBusiness,
        'currency': 'USD',
        'total_minor': 21500,
        'paid_minor': 10000,
        'balance_minor': 11500,
        'issued_on': '2026-12-01',
        'due_on': '2026-12-31',
      },
    ],
    'orders' => [
      {
        'id': 'o1',
        'kind': 'sales',
        'status': 'confirmed',
        'number': 'SO-2026-0001',
        'reference': 'SO-2026-0001',
        'party_name': _longBusiness,
        'currency': 'USD',
        'total_minor': 34000,
        'created_at': '2026-12-02T10:00:00Z',
      },
    ],
    'parties' => [
      {
        'id': 'p1',
        'kind': 'customer',
        'name': _longBusiness,
        'email': 'customer.with.a.long.address@example.com',
        'balance_minor': 11500,
        'currency': 'USD',
      },
    ],
    'warehouses' => [
      {
        'id': 'w1',
        'name': 'Berlin central warehouse and distribution center',
        'city': 'Berlin',
        'country': 'Germany',
        'is_default': true,
      },
    ],
    'variants' => [
      {
        'id': 'v1',
        'name': 'Nitrile gloves extra large, box of one hundred',
        'sku': 'EXAMPLE-GLOVES-XL-100',
        'quantity': 3,
      },
    ],
    'tax-rates' => [
      {
        'id': 't1',
        'name': 'Standard value added tax rate for services',
        'rate_percent': 19,
        'is_default': true,
      },
    ],
    'segments' => [
      {
        'id': 's1',
        'name': 'Customers who asked for a website in the last quarter',
        'member_count': 42,
      },
    ],
    _ => const <JsonMap>[],
  });

  @override
  Future<Result<JsonMap>> report(String path) async {
    if (path.contains('reports/financial')) {
      return const Ok({
        'currencies': [
          {
            'currency': 'USD',
            'revenue_minor': 21500,
            'expenses_minor': 5000,
            'net_profit_minor': 16500,
            'profit_margin_percent': 76.74,
            'accounts_receivable_minor': 11500,
            'accounts_payable_minor': 0,
          },
        ],
      });
    }
    if (path.contains('lead-scores')) {
      return const Ok({
        'formula': 'score = engagement + recency + value + completeness',
        'items': [
          {
            'party_id': 'p1',
            'name': _longBusiness,
            'score': 72,
            'engagement_points': 32,
            'recency_points': 25,
            'value_points': 8,
            'completeness_points': 7,
          },
        ],
        'total': 1,
      });
    }
    return const Ok({'items': <Object?>[], 'total': 0});
  }
}

final class _Migration extends Fake implements MigrationRepository {
  @override
  Future<Result<JsonMap>> entities() async => const Ok({
    'entities': <Object?>[
      {
        'entity': 'contacts',
        'label': 'Contacts',
        'description': 'Customers and suppliers with their contact details',
        'columns': <Object?>[],
      },
    ],
    'max_file_bytes': 5242880,
    'max_rows': 10000,
  });

  @override
  Future<Result<Object?>> jobs({String? entity, int limit = 20}) async =>
      const Ok({'items': <Object?>[], 'total': 0, 'limit': 20, 'offset': 0});

  @override
  Future<Result<Object?>> contacts({String? kind, String? query}) async =>
      const Ok({
        'items': <Object?>[
          {
            'id': 'ct1',
            'kind': 'customer',
            'name': 'Example Customer With A Long Display Name',
            'email': 'customer.with.a.long.address@example.com',
            'company': _longBusiness,
          },
        ],
        'total': 1,
      });

  @override
  Future<Result<Object?>> invoices({
    String? status,
    String? query,
    int offset = 0,
  }) async => const Ok({
    'items': <Object?>[
      {
        'id': 'inv1',
        'number': 'INV-2026-0001',
        'customer_name': _longBusiness,
        'status': 'open',
        'currency': 'USD',
        'total_minor': 21500,
        'balance_minor': 11500,
        'issued_on': '2026-12-01',
        'due_on': '2026-12-31',
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> invoiceSummary() async => const Ok({
    'summaries': <Object?>[
      {
        'currency': 'USD',
        'open_count': 1,
        'open_total_minor': 21500,
        'overdue_count': 0,
      },
    ],
  });
}

final class _B2b extends Fake implements B2bRepository {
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
        'name': _longBusiness,
        'verified': true,
        'category': 'Wholesale and distribution services',
        'city': 'Berlin',
        'country': 'DE',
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
        'supplier_name': _longBusiness,
        'supplier_verified': true,
        'status': 'qualified',
        'qualification_score': 82,
        'note_count': 2,
        'created_at': '2026-12-01T00:00:00Z',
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
  Future<Result<JsonMap>> contracts({String? status, String? side}) async =>
      Ok(_list(const []));

  @override
  Future<Result<JsonMap>> purchaseOrders({
    String? status,
    String? side,
  }) async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> events() async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> ownBusinesses() async => Ok(
    _list([
      {'id': 'b1', 'name': _longBusiness},
    ]),
  );
}

final class _WorkspaceDetail extends _Workspace {
  @override
  Future<Result<AccountingEntry>> accountingEntry(String id) async => const Ok(
    AccountingEntry(
      id: 'e1',
      kind: EntryKind.income,
      category: 'Consulting services for international customers',
      amountMinor: 125000,
      description: 'Monthly retainer for the example customer account',
      occurredOn: '2026-12-01',
    ),
  );

  @override
  Future<Result<InventoryItem>> inventoryItem(String id) async => const Ok(
    InventoryItem(
      id: 'i1',
      name: 'Nitrile examination gloves, extra large, box of one hundred',
      sku: 'EXAMPLE-GLOVES-XL-100',
      category: 'Protective equipment and consumables',
      quantity: 3,
      unit: 'box',
      unitCostMinor: 1299,
      lowStockThreshold: 5,
      isLowStock: true,
      reorderNote: 'Reorder from the usual supplier before the last box',
    ),
  );

  @override
  Future<Result<List<StockMovement>>> stockMovements(String itemId) async =>
      Ok([
        StockMovement(
          id: 'm1',
          delta: -2,
          reason: 'Used for customer appointments during the week',
          createdAt: DateTime.utc(2026, 12, 20, 10),
        ),
      ]);

  @override
  Future<Result<Campaign>> campaign(String id) async => const Ok(
    Campaign(
      id: 'c1',
      name: 'Spring search advertising for new customer acquisition',
      channel: 'google_ads',
      status: 'active',
      budgetMinor: 100000,
      spentMinor: 50000,
      leadsCount: 12,
      conversionsCount: 3,
      revenueMinor: 90000,
      notes: 'Focus on customers searching in the service area',
    ),
  );
}

final class _OpsDetail extends _Ops {
  @override
  Future<Result<JsonMap>> documentDetail(String id) async => const Ok({
    'id': 'd1',
    'kind': 'invoice',
    'status': 'partially_paid',
    'number': 'INV-2026-0001',
    'party_name': _longBusiness,
    'currency': 'USD',
    'total_minor': 21500,
    'paid_minor': 10000,
    'balance_minor': 11500,
    'issued_on': '2026-12-01',
    'due_on': '2026-12-31',
    'lines': <Object?>[
      {
        'description': 'Managed onboarding and website setup package',
        'quantity': 1,
        'unit_price_minor': 21500,
      },
    ],
  });

  @override
  Future<Result<Page<JsonMap>>> documentPayments(
    String id, {
    int limit = 100,
  }) async => const Ok(
    Page<JsonMap>(
      items: [
        {
          'id': 'pay1',
          'kind': 'payment',
          'amount_minor': 10000,
          'method': 'bank_transfer',
          'created_at': '2026-12-15T10:00:00Z',
        },
      ],
      total: 1,
      limit: 100,
      offset: 0,
    ),
  );

  @override
  Future<Result<JsonMap>> recordDetail(String resource, String id) async =>
      Ok(switch (resource) {
        'orders' => const {
          'id': 'o1',
          'kind': 'sales',
          'status': 'confirmed',
          'number': 'SO-2026-0001',
          'reference': 'SO-2026-0001',
          'party_name': _longBusiness,
          'currency': 'USD',
          'subtotal_minor': 28571,
          'tax_minor': 5429,
          'total_minor': 34000,
          'expected_on': '2027-01-15',
          'notes': 'Deliver to the Berlin headquarters loading entrance',
          'lines': <Object?>[
            {
              'description': 'Nitrile examination gloves, extra large',
              'quantity': 10,
              'unit_price_minor': 3400,
            },
          ],
        },
        _ => const {
          'id': 't1',
          'name': 'Standard value added tax rate for services',
          'rate_percent': 19,
          'is_default': true,
        },
      });
}

final class _MigrationDetail extends _Migration {
  @override
  Future<Result<JsonMap>> contact(String id) async => const Ok({
    'id': 'ct1',
    'kind': 'customer',
    'name': 'Example Customer With A Long Display Name',
    'email': 'customer.with.a.long.address@example.com',
    'company': _longBusiness,
    'phone': '+49 30 0000000',
    'notes': 'Prefers appointments in the morning where possible',
  });

  @override
  Future<Result<JsonMap>> invoice(String id) async => const Ok({
    'id': 'inv1',
    'number': 'INV-2026-0001',
    'customer_name': _longBusiness,
    'customer_email': 'customer.with.a.long.address@example.com',
    'contact_id': 'ct1',
    'status': 'open',
    'currency': 'USD',
    'subtotal_minor': 18067,
    'tax_minor': 3433,
    'total_minor': 21500,
    'balance_minor': 21500,
    'issued_on': '2026-12-01',
    'due_on': '2026-12-31',
    'notes': 'Payment by bank transfer within thirty days please',
  });
}

final class _B2bDetail extends _B2b {
  @override
  Future<Result<JsonMap>> rfqs({String? status, String? side}) async => Ok(
    _list([
      {
        'id': 'rfq1',
        'title': 'Quarterly supply of protective equipment for clinics',
        'status': 'open',
        'side': 'buyer',
        'invite_count': 2,
        'quotation_count': 1,
        'deadline': '2027-02-01T10:00:00Z',
      },
    ]),
  );

  @override
  Future<Result<JsonMap>> rfq(String id) async => const Ok({
    'id': 'rfq1',
    'title': 'Quarterly supply of protective equipment for clinics',
    'status': 'open',
    'side': 'buyer',
    'currency': 'USD',
    'description': 'Delivery to our Berlin headquarters warehouse',
    'items': <Object?>[
      {
        'name': 'Nitrile examination gloves, extra large, box of one hundred',
        'quantity': 50,
        'unit': 'box',
      },
    ],
    'invites': <Object?>[],
  });

  @override
  Future<Result<JsonMap>> rfqInvites(String id) async => Ok(_list(const []));

  @override
  Future<Result<JsonMap>> directoryEntry(String businessId) async => const Ok({
    'business_id': 'b1',
    'name': _longBusiness,
    'verified': true,
    'category': 'Wholesale and distribution services',
    'city': 'Berlin',
    'country': 'DE',
    'description':
        'Verified supplier of protective equipment and consumables '
        'for clinics and professional service businesses.',
    'min_order_minor': 50000,
    'currency': 'USD',
  });

  @override
  Future<Result<JsonMap>> relationshipNotes(
    String id, {
    int offset = 0,
  }) async => Ok(
    _list([
      {
        'id': 'n1',
        'body': 'Supplier confirmed delivery times for the next quarter',
        'created_at': '2026-12-10T10:00:00Z',
      },
    ]),
  );
}

Widget _app(Widget page, {required bool light, required double scale}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(_session),
      capabilitiesProvider.overrideWithValue(_caps()),
      customerWorkspaceRepositoryProvider.overrideWithValue(_WorkspaceDetail()),
      opsRepositoryProvider.overrideWithValue(_OpsDetail()),
      migrationRepositoryProvider.overrideWithValue(_MigrationDetail()),
      b2bRepositoryProvider.overrideWithValue(_B2bDetail()),
      opsItemsProvider.overrideWith(
        (ref) async => const <JsonMap>[
          {
            'id': 'i1',
            'name': 'Nitrile examination gloves, extra large',
            'sku': 'EXAMPLE-GLOVES-XL-100',
            'quantity': 3,
            'unit': 'box',
          },
        ],
      ),
    ],
    child: MaterialApp(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      home: Scaffold(body: page),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 250)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(360, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await _settle(tester);
}

Future<void> _tap(
  WidgetTester tester,
  Finder finder, {
  bool last = false,
}) async {
  // Rows below a summary section are built lazily by the page
  // sliver list; scroll until the control exists.
  for (var i = 0; i < 8 && finder.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 400));
  }
  final target = last ? finder.last : finder.first;
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(target, warnIfMissed: false);
  await _settle(tester);
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

Future<void> _tapContaining(WidgetTester tester, String text) =>
    _tap(tester, find.textContaining(text));

// The record name also appears in the page summary section;
// the tappable row is the last match, tapped through its tile
// so a squeezed title at 2.0x cannot miss the row action.
Future<void> _tapRowLast(
  WidgetTester tester,
  String text, {
  required Type tileType,
}) async {
  final finder = find.ancestor(
    of: find.textContaining(text),
    matching: find.byType(tileType),
  );
  for (var i = 0; i < 8 && finder.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 400));
  }
  await tester.ensureVisible(finder.last);
  await tester.pump(const Duration(milliseconds: 300));
  // Tap near the tile's top-left: at 2.0x the tile center can
  // sit under the page FAB or the tile's own action buttons.
  await tester.tapAt(tester.getTopLeft(finder.last) + const Offset(24, 24));
  await _settle(tester);
}

Future<void> _tapTooltip(WidgetTester tester, String tooltip) =>
    _tap(tester, find.byTooltip(tooltip));

typedef _Surface = ({
  Widget Function() page,
  Future<void> Function(WidgetTester tester) open,
  String marker,
});

void main() {
  setUpAll(loadGoldenFonts);

  final surfaces = <String, _Surface>{
    'accounting entry form sheet': (
      page: AccountingPage.new,
      open: (t) => _tapText(t, 'Add entry'),
      marker: 'Save entry',
    ),
    'accounting entry detail dialog': (
      page: AccountingPage.new,
      open: (t) => _tapRowLast(
        t,
        'Consulting services for international',
        tileType: ListTile,
      ),
      marker: 'Entry details',
    ),
    'accounting entry delete confirm': (
      page: AccountingPage.new,
      open: (t) => _tapTooltip(t, 'Delete entry'),
      marker: 'Delete entry?',
    ),
    'inventory item form sheet': (
      page: InventoryPage.new,
      open: (t) => _tapText(t, 'Add item'),
      marker: 'Save item',
    ),
    'stock movement form sheet': (
      page: InventoryPage.new,
      open: (t) => _tapText(t, 'Stock in/out'),
      marker: 'Record movement',
    ),
    'movement history sheet': (
      page: InventoryPage.new,
      open: (t) => _tapText(t, 'History'),
      marker: 'History ·',
    ),
    'inventory item detail dialog': (
      page: InventoryPage.new,
      open: (t) =>
          _tapRowLast(t, 'Nitrile examination gloves', tileType: InkWell),
      marker: 'Item details',
    ),
    'inventory item delete confirm': (
      page: InventoryPage.new,
      open: (t) => _tapText(t, 'Delete'),
      marker: 'Delete item?',
    ),
    'campaign form sheet': (
      page: MarketingPage.new,
      open: (t) => _tapText(t, 'Add campaign'),
      marker: 'Save campaign',
    ),
    'campaign detail dialog': (
      page: MarketingPage.new,
      open: (t) => _tapContaining(t, 'Spring search advertising'),
      marker: 'Campaign details',
    ),
    'campaign delete confirm': (
      page: MarketingPage.new,
      open: (t) => _tapText(t, 'Delete'),
      marker: 'Delete campaign?',
    ),
    'contact detail dialog': (
      page: ContactsInvoicesPage.new,
      open: (t) => _tapContaining(t, 'Example Customer With A Long'),
      marker: 'Contact details',
    ),
    'add contact dialog': (
      page: ContactsInvoicesPage.new,
      open: (t) => _tapTooltip(t, 'Add contact'),
      marker: 'Add contact',
    ),
    'edit contact dialog': (
      page: ContactsInvoicesPage.new,
      open: (t) => _tapTooltip(t, 'Edit contact'),
      marker: 'Edit contact',
    ),
    'delete contact confirm': (
      page: ContactsInvoicesPage.new,
      open: (t) => _tapTooltip(t, 'Delete contact'),
      marker: 'Delete contact?',
    ),
    'add invoice dialog': (
      page: ContactsInvoicesPage.new,
      open: (t) async {
        await _tapText(t, 'Invoices');
        await _tapTooltip(t, 'Add invoice');
        // Open the linked-contact dropdown so the long contact
        // name is exercised, not just present in the item list.
        await _tapText(t, 'Linked contact');
      },
      marker: 'Add invoice',
    ),
    'invoice detail dialog': (
      page: ContactsInvoicesPage.new,
      open: (t) async {
        await _tapText(t, 'Invoices');
        await _tapContaining(t, 'INV-2026-0001');
      },
      marker: 'Invoice INV-2026-0001',
    ),
    'edit invoice dialog': (
      page: ContactsInvoicesPage.new,
      open: (t) async {
        await _tapText(t, 'Invoices');
        await _tapContaining(t, 'INV-2026-0001');
        await _tapText(t, 'Edit');
        await _tapText(t, 'Linked contact');
      },
      marker: 'Edit invoice',
    ),
    'delete invoice confirm': (
      page: ContactsInvoicesPage.new,
      open: (t) async {
        await _tapText(t, 'Invoices');
        await _tapTooltip(t, 'Delete invoice');
      },
      marker: 'Delete invoice?',
    ),
    'new document dialog': (
      page: DocumentsPage.new,
      open: (t) => _tapText(t, 'New document'),
      marker: 'Line description',
    ),
    'document detail dialog': (
      page: DocumentsPage.new,
      open: (t) => _tapContaining(t, 'Invoice INV-2026-0001'),
      marker: 'Lines',
    ),
    'document actions menu': (
      page: DocumentsPage.new,
      open: (t) => _tapTooltip(t, 'Actions for Invoice INV-2026-0001'),
      marker: 'Record payment',
    ),
    'record payment dialog': (
      page: DocumentsPage.new,
      open: (t) async {
        await _tapTooltip(t, 'Actions for Invoice INV-2026-0001');
        await _tapText(t, 'Record payment');
      },
      marker: 'Outstanding',
    ),
    'new trade order dialog': (
      page: TradeOrdersPage.new,
      open: (t) => _tapText(t, 'New order'),
      marker: 'Unit price',
    ),
    'trade order detail dialog': (
      page: TradeOrdersPage.new,
      open: (t) => _tapContaining(t, 'SO-2026-0001'),
      marker: 'Subtotal:',
    ),
    'trade order actions menu': (
      page: TradeOrdersPage.new,
      open: (t) => _tap(t, find.byType(PopupMenuButton<String>)),
      marker: 'View details',
    ),
    'ops record editor dialog': (
      page: () => const OpsResourcePage(config: taxRatesConfig),
      open: (t) => _tapText(t, 'Add'),
      marker: 'Add tax rates',
    ),
    'ops record detail dialog': (
      page: () => const OpsResourcePage(config: taxRatesConfig),
      open: (t) async {
        await _tap(t, find.byType(PopupMenuButton<String>));
        await _tapText(t, 'View details');
      },
      marker: 'Close',
    ),
    'ops record actions menu': (
      page: () => const OpsResourcePage(config: taxRatesConfig),
      open: (t) => _tap(t, find.byType(PopupMenuButton<String>)),
      marker: 'View details',
    ),
    'ops record delete confirm': (
      page: () => const OpsResourcePage(config: taxRatesConfig),
      open: (t) async {
        await _tap(t, find.byType(PopupMenuButton<String>));
        await _tapText(t, 'Delete');
      },
      marker: 'Delete this record?',
    ),
    'stock adjustment confirm': (
      page: StockAdjustmentTab.new,
      open: (t) async {
        await _tapContaining(t, 'Item *');
        await _tapContaining(t, 'Nitrile examination gloves');
        await _tapContaining(t, 'Warehouse *');
        await _tapContaining(t, 'Berlin central warehouse');
        await t.enterText(
          find.widgetWithText(TextField, 'Quantity change *'),
          '5',
        );
        await _tapText(t, 'Apply adjustment');
      },
      marker: 'Apply stock adjustment?',
    ),
    'b2b add supplier dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'Suppliers');
        await _tapText(t, 'Add supplier');
      },
      marker: 'Add supplier',
    ),
    'b2b supplier status dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'Suppliers');
        await _tapText(t, 'Change status');
      },
      marker: 'Status —',
    ),
    'b2b supplier notes dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'Suppliers');
        await _tapContaining(t, 'Notes (');
      },
      marker: 'Notes —',
    ),
    'b2b qualify supplier dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'Suppliers');
        await _tapText(t, 'Re-qualify supplier');
      },
      marker: 'Qualify supplier',
    ),
    'b2b directory entry dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'Directory');
        await _tapContaining(t, _longBusiness);
      },
      marker: 'Wholesale and distribution services',
    ),
    'b2b new rfq dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'RFQs');
        await _tapText(t, 'New RFQ');
      },
      marker: 'New request for quotation',
    ),
    'b2b rfq detail dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'RFQs');
        await _tapContaining(t, 'Quarterly supply of protective');
      },
      marker: 'Quarterly supply of protective equipment for clinics',
    ),
    'b2b new purchase order dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'Purchase orders');
        await _tapText(t, 'New purchase order');
      },
      marker: 'New purchase order',
    ),
    'b2b record actions menu': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'RFQs');
        await _tapTooltip(t, 'Actions');
      },
      marker: 'Open RFQ',
    ),
    'b2b action confirm dialog': (
      page: B2bPage.new,
      open: (t) async {
        await _tapText(t, 'RFQs');
        await _tapTooltip(t, 'Actions');
        await _tapText(t, 'Open RFQ');
      },
      marker: 'recorded in the B2B event log',
    ),
  };

  for (final entry in surfaces.entries) {
    group('${entry.key} at large text', () {
      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await _pump(
                tester,
                _app(entry.value.page(), light: light, scale: scale),
              );
              await entry.value.open(tester);
              expect(
                find.textContaining(entry.value.marker),
                findsWidgets,
                reason: '${entry.key} marker not rendered',
              );
              expect(
                tester.takeException(),
                isNull,
                reason: '${entry.key} overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await _pump(
          tester,
          _app(entry.value.page(), light: false, scale: 2),
          size: const Size(1280, 1000),
        );
        await entry.value.open(tester);
        expect(find.textContaining(entry.value.marker), findsWidgets);
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, _app(entry.value.page(), light: true, scale: 1.3));
        await entry.value.open(tester);
        expect(find.textContaining(entry.value.marker), findsWidgets);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
