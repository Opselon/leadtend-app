// Large-text layout on the customer dialogs and sheet opened
// from the billing, bookings and order-detail pages — manage
// subscription, cancel/reschedule booking, edit/cancel order:
// each is opened through its real production button and must
// render without overflow at accessibility text sizes on a
// narrow phone and on desktop, in both themes, and pass the
// tap-target and labeled-target guidelines. Card billing that
// is not activated yet stays honestly labelled in the sheet.
//
// Fixture rows are test-only (example.com people, long service
// and business names so wrapping is exercised); no real
// customer data. Dependencies: the pages under test plus their
// providers/repositories, overridden here so no network is
// touched.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/billing/domain/repositories/billing_repository.dart';
import 'package:leadtend_app/features/billing/presentation/controllers/billing_controller.dart';
import 'package:leadtend_app/features/billing/presentation/pages/billing_page.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/bookings/presentation/controllers/bookings_controller.dart';
import 'package:leadtend_app/features/bookings/presentation/pages/bookings_page.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/workspace_controller.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/customer_dashboard.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/usecases/orders_usecases.dart';
import 'package:leadtend_app/features/orders/presentation/controllers/orders_controller.dart';
import 'package:leadtend_app/features/orders/presentation/pages/order_detail_page.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/presentation/controllers/services_controller.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

Order _order() => const Order(
  JsonRecord({
    'id': 'order-1',
    'service_code': 'leadtend_crm',
    'service_name': 'LeadTend CRM with managed onboarding and support',
    'tier_key': 'starter',
    'status': 'draft',
    'payment_status': 'unpaid',
    'billing_period': 'monthly',
    'currency': 'USD',
    'total_minor': 7900,
    'created_at': '2026-12-01T00:00:00Z',
    'updated_at': '2026-12-01T00:00:00Z',
  }),
);

Booking _booking() => const Booking(
  JsonRecord({
    'id': 'booking-1',
    'status': 'confirmed',
    'slot_start': '2027-02-01T10:00:00Z',
    'slot_end': '2027-02-01T10:30:00Z',
    'timezone': 'Europe/Berlin',
    'event_type_name': 'Product walkthrough and onboarding planning call',
    'host_name': 'Example Host With A Long Display Name',
    'location': 'Video call',
    'created_at': '2026-12-01T00:00:00Z',
  }),
);

Billing _billing() => Billing(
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
      'provider_subscription_id': 'sub_1',
      'provider': 'paddle',
      'service_code': 'leadtend_crm',
      'service_name': 'LeadTend CRM with managed onboarding and support',
      'tier_key': 'starter',
      'status': 'active',
      'billing_period': 'monthly',
      'current_period_end': '2027-01-31T00:00:00Z',
    }),
  ],
);

CustomerProfile _profile() => const CustomerProfile(
  fields: {
    'full_name': 'Example Customer With A Long Name',
    'business_name': 'Example International Business Services Limited',
    'job_title': 'Operations Manager',
    'phone': '+49 30 0000000',
    'website': 'https://example.com',
    'city': 'Berlin',
    'country': 'Germany',
  },
  email: 'customer@example.com',
  emailVerified: true,
  phoneVerified: false,
  phoneVerification: 'unverified',
  verificationLevel: 'email',
  completionPercent: 70,
  missingEssentialFields: [],
  readyToOrder: true,
);

Widget _app(Widget page, {required bool light, required double scale}) {
  final order = _order();
  final booking = _booking();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'customer',
          roleName: 'Customer',
          permissions: [
            GrantedPermission(key: 'customer.dashboard.view', scope: 'own'),
            GrantedPermission(key: 'customer.orders.view', scope: 'own'),
            GrantedPermission(key: 'orders.update', scope: 'own'),
            GrantedPermission(key: 'customer.billing.view', scope: 'own'),
            GrantedPermission(key: 'customer.billing.manage', scope: 'own'),
            GrantedPermission(key: 'customer.bookings.view', scope: 'own'),
            GrantedPermission(key: 'customer.profile.view', scope: 'own'),
          ],
        ),
      ),
      customerDashboardProvider.overrideWith(
        (ref) async => Cached.fresh(
          CustomerDashboard(
            orders: [order],
            analytics: DeriveOrderAnalytics.call([order]),
            billing: _billing(),
            bookings: [booking],
            profile: _profile(),
            timeline: const [],
            upcoming: [booking],
          ),
        ),
      ),
      customerKpisProvider.overrideWith((ref) async => const CustomerKpis()),
      catalogProvider.overrideWith(
        (ref) async => Cached.fresh(
          const Page<ServiceOffering>(
            items: [],
            total: 0,
            limit: 100,
            offset: 0,
          ),
        ),
      ),
      billingRepositoryProvider.overrideWithValue(_FixtureBillingRepository()),
      bookingsRepositoryProvider.overrideWithValue(
        _FixtureBookingsRepository(),
      ),
      orderDetailProvider.overrideWith((ref, id) async => order),
      ordersProvider.overrideWith(
        (ref) async => Cached.fresh(
          Page<Order>(items: [order], total: 1, limit: 100, offset: 0),
        ),
      ),
      billingProvider.overrideWith((ref) async => Cached.fresh(_billing())),
      profileProvider.overrideWith((ref) async => _profile()),
      identitiesProvider.overrideWith(
        (ref) async => const IdentityList(identities: [], hasPassword: true),
      ),
      consentProvider.overrideWith(
        (ref) async => const ConsentStatus(
          currentVersion: '1',
          mandatoryDocuments: [],
          missing: [],
          consentCurrent: true,
          acceptances: [],
          marketingGranted: false,
        ),
      ),
      apiKeysProvider.overrideWith(
        (ref) async => const ApiKeyList(items: [], total: 0),
      ),
      webhookEndpointsProvider.overrideWith(
        (ref) async => const WebhookEndpointList(items: [], total: 0),
      ),
      mfaStatusProvider.overrideWith(
        (ref) async => const MfaStatus(
          configured: false,
          enabled: false,
          pending: false,
          recoveryCodesRemaining: 0,
        ),
      ),
      myBookingsProvider.overrideWith(
        (ref) async => Cached.fresh(
          Page<Booking>(items: [booking], total: 1, limit: 100, offset: 0),
        ),
      ),
      bookingAvailabilityProvider.overrideWith(
        (ref) async => const BookingAvailability(
          configured: true,
          slots: [],
          timezone: 'Europe/Berlin',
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
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  // Dashboard charts animate continuously, so settle never returns;
  // fixed pumps render the same layout deterministically.
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

final class _FixtureBillingRepository extends Fake
    implements BillingRepository {
  @override
  Future<Result<UpgradeOptions>> upgradeOptions(
    String providerSubscriptionId,
  ) async => Ok(
    UpgradeOptions(
      providerSubscriptionId: providerSubscriptionId,
      serviceCode: 'leadtend_crm',
      currentTierKey: 'starter',
      currentPriceUsd: 79,
      billingPeriod: 'monthly',
      currentPeriodEnd: DateTime.utc(2027, 1, 31),
      options: const [
        UpgradeOption(
          serviceCode: 'leadtend_crm',
          tierKey: 'growth',
          tierName: 'Growth with managed onboarding and priority support',
          billingPeriod: 'monthly',
          priceUsd: 149,
          currency: 'USD',
          providerReady: false,
          estimatedProratedDueMinor: 4200,
        ),
      ],
      note:
          'Card billing is not activated yet, so plan changes are '
          'shown for review only and cannot be completed here.',
    ),
  );
}

final class _FixtureBookingsRepository extends Fake
    implements BookingsRepository {
  @override
  Future<Result<BookingAvailability>> availability() async => Ok(
    BookingAvailability(
      configured: true,
      timezone: 'Europe/Berlin',
      slots: [
        (
          startsAt: DateTime.utc(2027, 2, 2, 10),
          endsAt: DateTime.utc(2027, 2, 2, 10, 30),
        ),
        (
          startsAt: DateTime.utc(2027, 2, 3, 14, 30),
          endsAt: DateTime.utc(2027, 2, 3, 15),
        ),
      ],
    ),
  );
}

/// One dialog probe: the customer page it opens from, its real
/// opener label, and a content marker proving the dialog or
/// sheet itself rendered.
typedef _DialogProbe = ({
  String name,
  Widget Function() page,
  String opener,
  String marker,
  bool sheet,
  String? preTap,
});

Future<void> _openDialog(WidgetTester tester, _DialogProbe probe) async {
  if (probe.preTap != null) {
    final tab = find
        .descendant(of: find.byType(TabBar), matching: find.text(probe.preTap!))
        .first;
    await tester.ensureVisible(tab);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(tab);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }
  final opener = find.text(probe.opener).first;
  await tester.ensureVisible(opener);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(opener);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
  if (!probe.sheet) {
    expect(
      find.byWidgetPredicate(
        (widget) => widget is AlertDialog || widget is SimpleDialog,
      ),
      findsOneWidget,
      reason: '${probe.name} dialog did not open',
    );
  }
  expect(
    find.textContaining(probe.marker),
    findsWidgets,
    reason: '${probe.name} marker "${probe.marker}" missing',
  );
}

void main() {
  setUpAll(loadGoldenFonts);

  final probes = <_DialogProbe>[
    (
      name: 'manage subscription sheet',
      page: BillingPage.new,
      opener: 'Manage',
      marker: 'Manage subscription',
      sheet: true,
      preTap: 'Subscriptions',
    ),
    (
      name: 'cancel booking',
      page: BookingsPage.new,
      opener: 'Cancel',
      marker: 'Cancel this booking?',
      sheet: false,
      preTap: null,
    ),
    (
      name: 'reschedule booking picker',
      page: BookingsPage.new,
      opener: 'Reschedule',
      marker: 'Pick a new time',
      sheet: false,
      preTap: null,
    ),
    (
      name: 'edit order',
      page: () => const OrderDetailPage(orderId: 'order-1'),
      opener: 'Edit order',
      marker: 'Requirements',
      sheet: false,
      preTap: null,
    ),
    (
      name: 'cancel order',
      page: () => const OrderDetailPage(orderId: 'order-1'),
      opener: 'Cancel order',
      marker: 'Cancel this order?',
      sheet: false,
      preTap: null,
    ),
  ];

  for (final probe in probes) {
    group('${probe.name} dialog at large text', () {
      Future<void> pumpDialog(
        WidgetTester tester, {
        required bool light,
        required double scale,
        Size size = const Size(360, 4000),
      }) async {
        await _pump(
          tester,
          _app(probe.page(), light: light, scale: scale),
          size: size,
        );
        await _openDialog(tester, probe);
      }

      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await pumpDialog(tester, light: light, scale: scale);
              expect(
                tester.takeException(),
                isNull,
                reason: '${probe.name} dialog overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await pumpDialog(
          tester,
          light: false,
          scale: 2,
          size: const Size(1280, 4000),
        );
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpDialog(tester, light: true, scale: 1.3);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
