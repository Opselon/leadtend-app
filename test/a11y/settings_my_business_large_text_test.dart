// Large-text layout on the remaining customer pages that no
// earlier probe covered: settings, my services, activity, and
// the whole My Business class (hub, business profile,
// onboarding, accounting, inventory, marketing, documents,
// trade orders, warehouses and variants, CRM customization,
// marketing depth, operations reports, tax rates, businesses,
// B2B commerce, migration, contacts and invoices, KPIs).
//
// Denominator by grep over lib/app/router.dart page widgets
// against test/a11y/*.dart: of the named surfaces, customer
// dashboard, staff dashboard, analytics, BI and the support
// chat pages were already probed (customer_large_text,
// admin_large_text, staff_insights_library_large_text,
// staff_templates_support_content_large_text,
// public_guest_dialogs_large_text); settings was only a dialog
// host, and my services / activity were unprobed. The full
// router denominator left exactly these 21 pages unprobed, so
// this file closes it: 21 surfaces x 6 checks = 126 checks
// (360dp at 1.3x/2.0x light and dark, 1280dp at 2.0x dark,
// tap-target and labeled-target guidelines at 360dp 1.3x).
// Each page renders through its real production widget and is
// proven by a content marker.
//
// Fixture rows are test-only (example.com people, long business
// and service names so wrapping is exercised); no real customer
// data and no network — every repository/provider is overridden.
// Dependencies: the pages under test plus their providers.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:leadtend_app/features/b2b_commerce/presentation/pages/b2b_page.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/businesses_page.dart';
import 'package:leadtend_app/features/customer_onboarding/customer_onboarding.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:leadtend_app/features/customer_workspace/data/migration_repository.dart';
import 'package:leadtend_app/features/customer_workspace/data/ops_repository.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/app_notification.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/customer_dashboard.dart';
import 'package:leadtend_app/features/dashboard/domain/repositories/notifications_repository.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/my_services_page.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/notifications_page.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/usecases/orders_usecases.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';
import 'package:leadtend_app/features/settings/domain/repositories/settings_repository.dart';
import 'package:leadtend_app/features/settings/presentation/pages/settings_page.dart';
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

final class _Auth extends Fake implements AuthRepository {
  @override
  Future<Result<List<UserSessionInfo>>> sessions() async => Ok([
    UserSessionInfo(
      id: 'session-1',
      workspaceName: _longBusiness,
      createdAt: DateTime.utc(2026, 12, 1, 10),
      expiresAt: DateTime.utc(2027, 1, 30, 10),
      current: true,
      userAgent: 'Mozilla/5.0 (fixture browser with a long user agent)',
    ),
  ]);

  @override
  Future<Result<List<Workspace>>> workspaces() async =>
      Ok([_session.workspace]);
}

final class _Settings extends Fake implements SettingsRepository {
  @override
  Future<AppSettings> load() async =>
      const AppSettings(loaded: true, onboardingSeen: true);

  @override
  Future<void> save(AppSettings settings) async {}
}

final class _Notifications extends Fake implements NotificationsRepository {
  @override
  Future<Result<NotificationInbox>> inbox({
    bool unreadOnly = false,
    int limit = 30,
    int offset = 0,
  }) async => Ok(
    NotificationInbox(
      items: [
        AppNotification(
          id: 'n1',
          kind: 'order_created',
          title:
              'Your order for LeadTend CRM with managed onboarding '
              'and support was created',
          body:
              'We will email customer.with.a.long.address@example.com '
              'when the next step is ready for your business.',
          linkPath: '/app/orders',
          createdAt: DateTime.utc(2026, 12, 20, 10),
        ),
        AppNotification(
          id: 'n2',
          kind: 'payment_succeeded',
          title: 'Payment received for your outstanding invoice',
          body: 'Thank you — the balance for this invoice is settled.',
          linkPath: '/app/invoices',
          readAt: DateTime.utc(2026, 12, 21, 10),
          createdAt: DateTime.utc(2026, 12, 19, 10),
        ),
      ],
      total: 2,
      unreadTotal: 1,
      limit: limit,
      offset: offset,
    ),
  );

  @override
  Future<Result<int>> unreadCount() async => const Ok(1);
}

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

final class _Businesses extends Fake implements ContentBusinessRepository {
  @override
  Future<Result<JsonMap>> businesses({String? q, String? status}) async =>
      const Ok({
        'items': <Object?>[
          {
            'id': 'b1',
            'name': _longBusiness,
            'status': 'verified',
            'verification_status': 'verified',
            'city': 'Berlin',
            'country': 'Germany',
            'industry': 'Professional services and business consulting',
          },
        ],
        'total': 1,
      });

  @override
  Future<Result<JsonMap>> myInvitations() async =>
      const Ok({'items': <Object?>[], 'total': 0});

  @override
  Future<Result<JsonMap>> businessStats() async => const Ok({
    'total_businesses': 1,
    'verified_businesses': 1,
    'pending_documents': 0,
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

final class _Onboarding extends Fake implements CustomerOnboardingRepository {
  @override
  Future<Result<OnboardingState>> state() async => const Ok(
    OnboardingState(
      email: 'owner.with.a.long.address@example.com',
      emailVerified: false,
      phone: '+49 30 0000000',
      phoneVerification: 'not_configured',
      source: 'support_invite',
      inviteReference: 'inv-1',
      currentStep: 'needs',
      goals: ['More bookings from customers in our service area'],
      needs: ['website'],
      timeframe: '30_days',
      fastTrack: true,
      engine: OnboardingEngine(
        status: 'in_progress',
        progressPercent: 40,
        steps: [
          EngineStep(key: 'email_verified', done: false),
          EngineStep(key: 'phone_added', done: true),
          EngineStep(key: 'business_claimed', done: false),
          EngineStep(key: 'needs_captured', done: true),
          EngineStep(key: 'ownership_verified', done: false),
        ],
        nextActions: ['email_verified'],
        topNeeds: ['website'],
        offers: [
          OnboardingOffer(
            need: 'website',
            serviceSlug: 'business-website-design',
            title: 'Build or upgrade the business website',
            basis: 'selected_need',
            price: 'see_pricing_api',
          ),
        ],
        phoneVerified: false,
        claimStatus: 'none',
        timeframeEstimate: TimeframeEstimate(
          label: 'Within thirty days of getting started',
        ),
      ),
    ),
  );
}

Order _order() => const Order(
  JsonRecord({
    'id': 'order-1',
    'service_code': 'leadtend_crm',
    'service_name': 'LeadTend CRM with managed onboarding and support',
    'tier_key': 'starter',
    'status': 'pending_payment',
    'payment_status': 'unpaid',
    'billing_period': 'monthly',
    'currency': 'USD',
    'total_minor': 7900,
    'created_at': '2026-12-01T00:00:00Z',
    'updated_at': '2026-12-01T00:00:00Z',
  }),
);

Widget _app(Widget page, {required bool light, required double scale}) {
  final order = _order();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(_session),
      capabilitiesProvider.overrideWithValue(_caps()),
      authRepositoryProvider.overrideWithValue(_Auth()),
      settingsRepositoryProvider.overrideWithValue(_Settings()),
      notificationsRepositoryProvider.overrideWithValue(_Notifications()),
      customerWorkspaceRepositoryProvider.overrideWithValue(_Workspace()),
      opsRepositoryProvider.overrideWithValue(_Ops()),
      migrationRepositoryProvider.overrideWithValue(_Migration()),
      contentBusinessRepositoryProvider.overrideWithValue(_Businesses()),
      b2bRepositoryProvider.overrideWithValue(_B2b()),
      customerOnboardingRepositoryProvider.overrideWithValue(_Onboarding()),
      customerDashboardProvider.overrideWith(
        (ref) async => Cached.fresh(
          CustomerDashboard(
            orders: [order],
            analytics: DeriveOrderAnalytics.call([order]),
            billing: Billing(
              invoices: const [
                JsonRecord({
                  'id': 'invoice-1',
                  'status': 'open',
                  'total_minor': 7900,
                  'currency': 'USD',
                  'created_at': '2026-12-01T00:00:00Z',
                }),
              ],
              payments: const [],
              subscriptions: const [
                JsonRecord({
                  'id': 'sub-1',
                  'service_name':
                      'LeadTend CRM with managed onboarding and support',
                  'tier_key': 'starter',
                  'status': 'active',
                  'billing_period': 'monthly',
                  'current_period_end': '2027-01-31T00:00:00Z',
                }),
              ],
            ),
            bookings: const [
              Booking(
                JsonRecord({
                  'id': 'booking-1',
                  'status': 'confirmed',
                  'slot_start': '2027-02-01T10:00:00Z',
                  'slot_end': '2027-02-01T10:30:00Z',
                  'timezone': 'Europe/Berlin',
                  'event_type_name':
                      'Product walkthrough and onboarding planning call',
                  'host_name': 'Example Host With A Long Display Name',
                  'location': 'Video call',
                  'created_at': '2026-12-01T00:00:00Z',
                }),
              ),
            ],
            profile: const CustomerProfile(
              fields: {
                'full_name': 'Example Customer With A Long Name',
                'business_name': _longBusiness,
                'website': 'https://example.com',
              },
              email: 'customer@example.com',
              emailVerified: true,
              phoneVerified: false,
              phoneVerification: 'unverified',
              verificationLevel: 'email',
              completionPercent: 70,
              missingEssentialFields: [],
              readyToOrder: true,
            ),
            timeline: const [],
          ),
        ),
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

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(360, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadGoldenFonts);

  final surfaces = <String, (Widget Function(), String)>{
    'settings': (SettingsPage.new, 'Settings'),
    'my services': (MyServicesPage.new, 'My Services'),
    'activity': (NotificationsPage.new, 'Activity'),
    'my business hub': (MyBusinessPage.new, 'My Business'),
    'business profile': (BusinessPage.new, 'Business profile'),
    'onboarding': (CustomerOnboardingPage.new, 'Get set up'),
    'accounting': (AccountingPage.new, 'Accounting'),
    'inventory': (InventoryPage.new, 'Inventory'),
    'marketing': (MarketingPage.new, 'Marketing'),
    'documents': (DocumentsPage.new, 'Quotes & invoices'),
    'trade orders': (TradeOrdersPage.new, 'Purchase & sales orders'),
    'warehouses': (InventoryDepthPage.new, 'Warehouses & variants'),
    'crm customization': (CrmCustomizationPage.new, 'CRM'),
    'marketing depth': (MarketingDepthPage.new, 'Marketing depth'),
    'operations reports': (OpsReportsPage.new, 'Reports'),
    'tax rates': (
      () => const OpsResourcePage(config: taxRatesConfig),
      'Tax rates',
    ),
    'businesses': (BusinessesPage.new, 'My businesses'),
    'b2b commerce': (B2bPage.new, 'B2B commerce'),
    'migration': (MigrationPage.new, 'Bring your business over'),
    'contacts and invoices': (ContactsInvoicesPage.new, 'Contacts & invoices'),
    'kpis': (KpiPage.new, 'KPIs & progress'),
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
                _app(entry.value.$1(), light: light, scale: scale),
              );
              expect(
                find.textContaining(entry.value.$2),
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
          _app(entry.value.$1(), light: false, scale: 2),
          size: const Size(1280, 1000),
        );
        expect(find.textContaining(entry.value.$2), findsWidgets);
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, _app(entry.value.$1(), light: true, scale: 1.3));
        expect(find.textContaining(entry.value.$2), findsWidgets);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
