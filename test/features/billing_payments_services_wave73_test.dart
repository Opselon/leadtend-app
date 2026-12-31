// Wave 73: customer payments + purchased services —
// GET /customer/payments (typed lifecycle, status filter,
// limit/offset) + GET /customer/services (subscriptions plus paid
// one-time orders, upgrade_available), both
// `customer.billing.view` (exact rbac_guard key). Payload tests
// pin exact paths/queries against the real backend contract;
// widget tests prove zero fetches without the view permission,
// honest lifecycle states, filtering, pagination and the
// upgrade_available link into the wave-72 manage sheet.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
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
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/billing/billing.dart';
import 'package:leadtend_app/features/billing/data/datasources/billing_remote_datasource.dart';
import 'package:leadtend_app/features/billing/data/repositories/billing_repository_impl.dart';
import 'package:material_ui/material_ui.dart';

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

BillingRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return BillingRepositoryImpl(
    BillingRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _paymentsBody = {
  'items': [
    {
      'provider': 'paddle',
      'provider_payment_id': 'pay_1',
      'status': 'paid',
      'lifecycle_status': 'successful',
      'amount_minor': 7900,
      'currency': 'USD',
      'plan_key': 'starter',
      'order_id': '11111111-1111-1111-1111-111111111111',
      'invoice_id': null,
      'created_at': '2026-12-01T10:00:00Z',
      'updated_at': '2026-12-01T10:01:00Z',
    },
    {
      'provider': 'nowpayments',
      'provider_payment_id': 'pay_2',
      'status': 'waiting',
      'lifecycle_status': 'pending',
      'amount_minor': 14900,
      'currency': 'USD',
      'plan_key': 'growth',
      'order_id': null,
      'invoice_id': null,
      'created_at': '2026-12-02T10:00:00Z',
      'updated_at': '2026-12-02T10:00:00Z',
    },
    {
      'provider': 'paddle',
      'provider_payment_id': 'pay_3',
      'status': 'paid',
      'lifecycle_status': 'partially_refunded',
      'amount_minor': 7900,
      'currency': 'USD',
      'plan_key': null,
      'order_id': null,
      'invoice_id': null,
      'created_at': '2026-12-03T10:00:00Z',
      'updated_at': '2026-12-04T10:00:00Z',
    },
  ],
  'total': 3,
  'limit': 20,
  'offset': 0,
};

const _servicesBody = {
  'items': [
    {
      'kind': 'subscription',
      'service_code': 'leadtend_crm',
      'service_title': 'LeadTend CRM',
      'tier_key': 'starter',
      'tier_name': 'Starter',
      'billing_period': 'monthly',
      'price_usd': 79,
      'status': 'active',
      'access_state': 'granted',
      'dunning_state': null,
      'provider': 'paddle',
      'provider_subscription_id': 'sub_1',
      'order_id': '11111111-1111-1111-1111-111111111111',
      'current_period_start': '2026-12-01T00:00:00Z',
      'current_period_end': '2026-12-31T00:00:00Z',
      'cancel_at': null,
      'next_billed_at': '2026-12-31T00:00:00Z',
      'upgrade_available': true,
    },
    {
      'kind': 'one_time_order',
      'service_code': 'website_audit',
      'service_title': 'Website Audit',
      'tier_key': null,
      'tier_name': null,
      'billing_period': null,
      'price_usd': null,
      'status': 'completed',
      'access_state': null,
      'dunning_state': null,
      'provider': 'nowpayments',
      'provider_subscription_id': null,
      'order_id': '22222222-2222-2222-2222-222222222222',
      'current_period_start': null,
      'current_period_end': null,
      'cancel_at': null,
      'next_billed_at': null,
      'upgrade_available': false,
    },
  ],
};

final class _FakeBilling implements BillingRepository {
  int paymentsCalls = 0;
  int servicesCalls = 0;
  int optionsCalls = 0;
  final List<PaymentLifecycle?> paymentFilters = [];
  final List<int> paymentOffsets = [];
  bool empty = false;
  int totalOverride = 2;

  CustomerPayment _payment(int n, PaymentLifecycle state) => CustomerPayment(
    provider: 'paddle',
    providerPaymentId: 'pay_$n',
    status: state == PaymentLifecycle.successful ? 'paid' : 'waiting',
    lifecycle: state,
    amountMinor: 7900,
    currency: 'USD',
    planKey: 'starter',
    createdAt: DateTime(2026, 12, 2),
    updatedAt: DateTime(2026, 12, 2),
  );

  @override
  Future<Result<Cached<Billing>>> billing() async => Ok(
    Cached.fresh(
      Billing(
        invoices: const [],
        payments: const [],
        subscriptions: [
          const JsonRecord({
            'provider': 'paddle',
            'provider_subscription_id': 'sub_1',
            'plan_key': 'starter',
            'status': 'active',
          }),
        ],
      ),
    ),
  );

  @override
  Future<Result<CustomerPaymentsPage>> payments({
    PaymentLifecycle? status,
    int limit = 20,
    int offset = 0,
  }) async {
    paymentsCalls++;
    paymentFilters.add(status);
    paymentOffsets.add(offset);
    if (empty) {
      return const Ok(
        CustomerPaymentsPage(items: [], total: 0, limit: 20, offset: 0),
      );
    }
    final items = offset == 0
        ? [
            _payment(1, PaymentLifecycle.successful),
            _payment(2, PaymentLifecycle.pending),
          ]
        : [_payment(3, PaymentLifecycle.failed)];
    return Ok(
      CustomerPaymentsPage(
        items: items,
        total: totalOverride,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<List<PurchasedService>>> purchasedServices() async {
    servicesCalls++;
    if (empty) return const Ok([]);
    return const Ok([
      PurchasedService(
        kind: PurchasedServiceKind.subscription,
        serviceCode: 'leadtend_crm',
        serviceTitle: 'LeadTend CRM',
        tierKey: 'starter',
        tierName: 'Starter',
        billingPeriod: 'monthly',
        priceUsd: 79,
        status: 'active',
        provider: 'paddle',
        providerSubscriptionId: 'sub_1',
        upgradeAvailable: true,
      ),
      PurchasedService(
        kind: PurchasedServiceKind.oneTimeOrder,
        serviceCode: 'website_audit',
        serviceTitle: 'Website Audit',
        status: 'completed',
        provider: 'nowpayments',
        upgradeAvailable: false,
      ),
    ]);
  }

  @override
  Future<Result<UpgradeOptions>> upgradeOptions(String id) async {
    optionsCalls++;
    return const Ok(
      UpgradeOptions(
        providerSubscriptionId: 'sub_1',
        serviceCode: 'leadtend_crm',
        currentTierKey: 'starter',
        currentPriceUsd: 79,
        billingPeriod: 'monthly',
        options: [
          UpgradeOption(
            serviceCode: 'leadtend_crm',
            tierKey: 'growth',
            tierName: 'Growth',
            billingPeriod: 'monthly',
            priceUsd: 149,
            currency: 'USD',
            providerReady: true,
            estimatedProratedDueMinor: 3500,
          ),
        ],
        note: 'Prorated amounts are estimates.',
      ),
    );
  }

  @override
  Future<Result<List<PlanTierOption>>> servicePlanTiers(String code) async =>
      const Ok([]);

  @override
  Future<Result<SubscriptionActionResult>> upgradeSubscription({
    required String providerSubscriptionId,
    required String tierKey,
    required ProrationMode proration,
  }) async => const Ok(SubscriptionActionResult(status: 'active'));

  @override
  Future<Result<SubscriptionActionResult>> changePlan({
    required String providerSubscriptionId,
    required String serviceCode,
    required String tierKey,
    required ProrationMode proration,
  }) async => const Ok(SubscriptionActionResult(status: 'active'));

  @override
  Future<Result<SubscriptionActionResult>> cancelSubscription({
    required String providerSubscriptionId,
    required CancelEffectiveFrom effectiveFrom,
  }) async => const Ok(SubscriptionActionResult(status: 'active'));
}

Session _session(List<String> permissions) => Session(
  user: const AppUser(
    id: 'u1',
    email: 'user@example.com',
    displayName: 'Test User',
  ),
  workspace: const Workspace(id: 'w1', name: 'Main', slug: 'main'),
  role: 'customer',
  roleKey: 'customer',
  roleName: 'customer',
  capabilities: Capabilities(
    roleKey: 'customer',
    roleName: 'customer',
    permissions: [
      for (final key in permissions) GrantedPermission(key: key, scope: 'own'),
    ],
  ),
);

Future<void> _pumpBilling(
  WidgetTester tester,
  _FakeBilling fake,
  List<String> permissions, {
  String tab = 'Payments',
}) async {
  tester.view.physicalSize = const Size(860, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        billingRepositoryProvider.overrideWithValue(fake),
        sessionProvider.overrideWithValue(_session(permissions)),
      ],
      child: MaterialApp(
        theme: LtTheme.dark(),
        home: const Scaffold(body: BillingPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, tab));
  await tester.pumpAndSettle();
}

void main() {
  group('payload contract', () {
    test('payments path + lifecycle parsing', () async {
      final adapter = _CaptureAdapter()..responseBody = _paymentsBody;
      final result = await _repo(adapter).payments();
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/customer/payments'
        '?limit=20&offset=0',
      );
      final page = result.valueOrNull!;
      expect(page.total, 3);
      expect(page.items.length, 3);
      expect(page.items[0].lifecycle, PaymentLifecycle.successful);
      expect(page.items[0].status, 'paid');
      expect(page.items[1].lifecycle, PaymentLifecycle.pending);
      expect(page.items[2].lifecycle, PaymentLifecycle.partiallyRefunded);
      expect(page.items[0].amountMinor, 7900);
      expect(page.hasMore, isFalse);
    });

    test('payments status filter + pagination query', () async {
      final adapter = _CaptureAdapter()..responseBody = _paymentsBody;
      await _repo(adapter)
          .payments(status: PaymentLifecycle.refunded, offset: 40);
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/customer/payments'
        '?limit=20&offset=40&status=refunded',
      );
    });

    test('all six lifecycle wire values parse; unknown stays unknown', () {
      for (final state in PaymentLifecycle.filters) {
        expect(PaymentLifecycle.parse(state.wireValue), state);
      }
      expect(PaymentLifecycle.filters.length, 6);
      expect(PaymentLifecycle.parse('chargeback'), PaymentLifecycle.unknown);
      expect(PaymentLifecycle.parse(null), PaymentLifecycle.unknown);
    });

    test('services path + parsing incl. upgrade_available', () async {
      final adapter = _CaptureAdapter()..responseBody = _servicesBody;
      final result = await _repo(adapter).purchasedServices();
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/customer/services',
      );
      final items = result.valueOrNull!;
      expect(items.length, 2);
      expect(items[0].kind, PurchasedServiceKind.subscription);
      expect(items[0].serviceTitle, 'LeadTend CRM');
      expect(items[0].priceUsd, 79);
      expect(items[0].upgradeAvailable, isTrue);
      expect(items[0].providerSubscriptionId, 'sub_1');
      expect(items[1].kind, PurchasedServiceKind.oneTimeOrder);
      expect(items[1].priceUsd, isNull);
      expect(items[1].upgradeAvailable, isFalse);
    });
  });

  group('widget gating and states', () {
    testWidgets('no billing view: zero payments/services fetches', (
      tester,
    ) async {
      final fake = _FakeBilling();
      await _pumpBilling(tester, fake, const []);
      expect(find.text('No access'), findsWidgets);
      expect(fake.paymentsCalls, 0);
      await tester.tap(find.widgetWithText(Tab, 'Services'));
      await tester.pumpAndSettle();
      expect(fake.servicesCalls, 0);
      expect(fake.paymentsCalls, 0);
    });

    testWidgets('payments show lifecycle states honestly', (tester) async {
      final fake = _FakeBilling();
      await _pumpBilling(tester, fake, const [Perm.customerBillingView]);
      expect(find.text('Successful'), findsWidgets);
      expect(find.text('Pending'), findsWidgets);
      expect(find.textContaining('pending is not paid'), findsOneWidget);
      expect(find.textContaining('Showing 2 of 2'), findsOneWidget);
    });

    testWidgets('lifecycle filter refetches with the status', (tester) async {
      final fake = _FakeBilling();
      await _pumpBilling(tester, fake, const [Perm.customerBillingView]);
      final before = fake.paymentsCalls;
      await tester.tap(find.widgetWithText(ChoiceChip, 'Failed'));
      await tester.pumpAndSettle();
      expect(fake.paymentsCalls, before + 1);
      expect(fake.paymentFilters.last, PaymentLifecycle.failed);
      expect(fake.paymentOffsets.last, 0);
    });

    testWidgets('load more appends the next page', (tester) async {
      final fake = _FakeBilling()..totalOverride = 3;
      await _pumpBilling(tester, fake, const [Perm.customerBillingView]);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(fake.paymentOffsets.last, 2);
      expect(find.textContaining('Showing 3 of 3'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
    });

    testWidgets('empty payments and services are honest', (tester) async {
      final fake = _FakeBilling()..empty = true;
      await _pumpBilling(tester, fake, const [Perm.customerBillingView]);
      expect(find.text('No payments yet'), findsOneWidget);
      await tester.tap(find.widgetWithText(Tab, 'Services'));
      await tester.pumpAndSettle();
      expect(find.text('No purchased services yet'), findsOneWidget);
    });

    testWidgets('services list + upgrade_available opens manage sheet', (
      tester,
    ) async {
      final fake = _FakeBilling();
      await _pumpBilling(tester, fake, const [
        Perm.customerBillingView,
        Perm.customerBillingManage,
      ], tab: 'Services');
      expect(find.text('LeadTend CRM'), findsOneWidget);
      expect(find.text('Website Audit'), findsOneWidget);
      expect(find.text('Upgrade'), findsOneWidget);
      await tester.tap(find.text('Upgrade'));
      await tester.pumpAndSettle();
      // The wave-72 sheet fetched live upgrade options for sub_1.
      expect(fake.optionsCalls, 1);
      expect(find.textContaining('Growth'), findsWidgets);
    });
  });
}
