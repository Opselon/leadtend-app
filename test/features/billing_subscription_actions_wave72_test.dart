// Wave 72: customer billing subscription actions —
// GET upgrade-options (customer.billing.view) + POST upgrade /
// plan-change / cancel (customer.billing.manage) under
// /customer/billing/subscriptions/{provider_subscription_id}/...
// Payload tests pin exact paths/bodies against the real backend
// contract; widget tests prove permission gating with zero
// fetches, honest disabled-provider state, confirm dialogs,
// verbatim server refusals and refresh only after confirmation.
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

const _optionsBody = {
  'provider_subscription_id': 'sub_1',
  'service_code': 'leadtend_crm',
  'current_tier_key': 'starter',
  'current_price_usd': 79,
  'billing_period': 'monthly',
  'current_period_start': '2026-12-01T00:00:00Z',
  'current_period_end': '2026-12-31T00:00:00Z',
  'options': [
    {
      'service_code': 'leadtend_crm',
      'tier_key': 'growth',
      'tier_name': 'Growth',
      'billing_period': 'monthly',
      'price_usd': 149,
      'estimated_prorated_due_minor': 3500,
      'currency': 'USD',
      'provider_ready': true,
    },
    {
      'service_code': 'leadtend_crm',
      'tier_key': 'scale',
      'tier_name': 'Scale',
      'billing_period': 'monthly',
      'price_usd': 316,
      'estimated_prorated_due_minor': null,
      'currency': 'USD',
      'provider_ready': false,
    },
  ],
  'note': 'Prorated amounts are estimates.',
};

final class _FakeBilling implements BillingRepository {
  int billingCalls = 0;
  int optionsCalls = 0;
  int tiersCalls = 0;
  final List<String> actionCalls = [];
  Failure? actionFailure;
  bool stale = false;
  String provider = 'paddle';

  @override
  Future<Result<Cached<Billing>>> billing() async {
    billingCalls++;
    final value = Billing(
      invoices: const [],
      payments: const [],
      subscriptions: [
        JsonRecord({
          'provider': provider,
          'provider_subscription_id': 'sub_1',
          'plan_key': 'leadtend_crm',
          'status': 'active',
          'current_period_end': '2026-12-31T00:00:00Z',
        }),
      ],
    );
    return Ok(
      stale
          ? Cached.stale(value, fetchedAt: DateTime(2026, 12, 30))
          : Cached.fresh(value),
    );
  }

  // Wave 73 additions to the interface; unused by wave-72 tests.
  @override
  Future<Result<CustomerPaymentsPage>> payments({
    PaymentLifecycle? status,
    int limit = 20,
    int offset = 0,
  }) async =>
      const Ok(CustomerPaymentsPage(items: [], total: 0, limit: 20, offset: 0));

  @override
  Future<Result<List<PurchasedService>>> purchasedServices() async =>
      const Ok([]);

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
          UpgradeOption(
            serviceCode: 'leadtend_crm',
            tierKey: 'scale',
            tierName: 'Scale',
            billingPeriod: 'monthly',
            priceUsd: 316,
            currency: 'USD',
            providerReady: false,
          ),
        ],
        note: 'Prorated amounts are estimates.',
      ),
    );
  }

  @override
  Future<Result<List<PlanTierOption>>> servicePlanTiers(String code) async {
    tiersCalls++;
    return const Ok([
      PlanTierOption(
        tierKey: 'starter',
        name: 'Starter',
        priceUsd: 79,
        billingPeriod: 'monthly',
      ),
      PlanTierOption(
        tierKey: 'lite',
        name: 'Lite',
        priceUsd: 39,
        billingPeriod: 'monthly',
      ),
      PlanTierOption(
        tierKey: 'growth',
        name: 'Growth',
        priceUsd: 149,
        billingPeriod: 'monthly',
      ),
    ]);
  }

  Result<SubscriptionActionResult> _action(String label) {
    actionCalls.add(label);
    final failure = actionFailure;
    if (failure != null) return Err(failure);
    return const Ok(
      SubscriptionActionResult(
        status: 'active',
        confirmation:
            'Cancellation is confirmed by the provider webhook; '
            'access continues until the period end unless canceled '
            'immediately.',
      ),
    );
  }

  @override
  Future<Result<SubscriptionActionResult>> upgradeSubscription({
    required String providerSubscriptionId,
    required String tierKey,
    required ProrationMode proration,
  }) async => _action('upgrade:$tierKey:${proration.wireValue}');

  @override
  Future<Result<SubscriptionActionResult>> changePlan({
    required String providerSubscriptionId,
    required String serviceCode,
    required String tierKey,
    required ProrationMode proration,
  }) async => _action('plan-change:$serviceCode:$tierKey');

  @override
  Future<Result<SubscriptionActionResult>> cancelSubscription({
    required String providerSubscriptionId,
    required CancelEffectiveFrom effectiveFrom,
  }) async => _action('cancel:${effectiveFrom.wireValue}');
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
  List<String> permissions,
) async {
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
  await tester.tap(find.widgetWithText(Tab, 'Subscriptions'));
  await tester.pumpAndSettle();
}

Future<void> _openManage(WidgetTester tester) async {
  await tester.tap(find.text('Manage'));
  await tester.pumpAndSettle();
}

void main() {
  group('payload contract', () {
    test('upgrade-options path + parsing incl. provider_ready', () async {
      final adapter = _CaptureAdapter()..responseBody = _optionsBody;
      final result = await _repo(adapter).upgradeOptions('sub_1');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/customer/billing/'
        'subscriptions/sub_1/upgrade-options',
      );
      final options = result.valueOrNull!;
      expect(options.currentTierKey, 'starter');
      expect(options.options.length, 2);
      expect(options.options.first.providerReady, isTrue);
      expect(options.options.first.estimatedProratedDueMinor, 3500);
      expect(options.options.last.providerReady, isFalse);
      expect(options.options.last.estimatedProratedDueMinor, isNull);
    });

    test('upgrade posts tier_key + proration only', () async {
      final adapter = _CaptureAdapter()..responseBody = {'status': 'active'};
      await _repo(adapter).upgradeSubscription(
        providerSubscriptionId: 'sub_1',
        tierKey: 'growth',
        proration: ProrationMode.immediate,
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(adapter.calls.single.$2, endsWith('/subscriptions/sub_1/upgrade'));
      expect(adapter.calls.single.$3, {
        'tier_key': 'growth',
        'proration': 'immediate',
      });
    });

    test('plan-change posts service_code + tier_key + proration', () async {
      final adapter = _CaptureAdapter()..responseBody = {'status': 'active'};
      await _repo(adapter).changePlan(
        providerSubscriptionId: 'sub_1',
        serviceCode: 'leadtend_crm',
        tierKey: 'lite',
        proration: ProrationMode.nextPeriod,
      );
      expect(
        adapter.calls.single.$2,
        endsWith('/subscriptions/sub_1/plan-change'),
      );
      expect(adapter.calls.single.$3, {
        'service_code': 'leadtend_crm',
        'tier_key': 'lite',
        'proration': 'next_period',
      });
    });

    test('cancel posts effective_from; refusal verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 422
        ..responseBody = {
          'error': {
            'code': 'validation',
            'message':
                'This subscription cannot be canceled self-serve '
                '(crypto paylinks do not auto-renew); contact support '
                'if you need help',
          },
        };
      final result = await _repo(adapter).cancelSubscription(
        providerSubscriptionId: 'sub_1',
        effectiveFrom: CancelEffectiveFrom.nextBillingPeriod,
      );
      expect(adapter.calls.single.$2, endsWith('/subscriptions/sub_1/cancel'));
      expect(adapter.calls.single.$3, {
        'effective_from': 'next_billing_period',
      });
      expect(
        result.failureOrNull?.message,
        contains('cannot be canceled self-serve'),
      );
    });
  });

  group('billing UI gating and flows', () {
    testWidgets('no billing.view: no Manage, zero option fetches', (
      tester,
    ) async {
      final fake = _FakeBilling();
      await _pumpBilling(tester, fake, const []);
      expect(find.text('Manage'), findsNothing);
      expect(fake.optionsCalls, 0);
      expect(fake.actionCalls, isEmpty);
    });

    testWidgets('stale billing never offers Manage', (tester) async {
      final fake = _FakeBilling()..stale = true;
      await _pumpBilling(tester, fake, const [
        Perm.customerBillingView,
        Perm.customerBillingManage,
      ]);
      expect(find.text('Manage'), findsNothing);
      expect(fake.optionsCalls, 0);
    });

    testWidgets('view-only: options read-only, zero actions', (tester) async {
      final fake = _FakeBilling();
      await _pumpBilling(tester, fake, const [Perm.customerBillingView]);
      await _openManage(tester);
      expect(fake.optionsCalls, 1);
      expect(find.text('Growth'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Upgrade'), findsNothing);
      expect(find.text('Cancel subscription'), findsNothing);
      expect(find.textContaining('billing-manage permission'), findsOneWidget);
      expect(fake.actionCalls, isEmpty);
    });

    testWidgets('manage: disabled provider tier cannot upgrade; ready tier '
        'confirms then refreshes after server confirmation', (tester) async {
      final fake = _FakeBilling();
      await _pumpBilling(tester, fake, const [
        Perm.customerBillingView,
        Perm.customerBillingManage,
      ]);
      await _openManage(tester);
      expect(find.textContaining('not activated yet'), findsOneWidget);
      final upgradeButtons = find.widgetWithText(FilledButton, 'Upgrade');
      expect(upgradeButtons, findsNWidgets(2));
      // Scale (provider not ready) button is disabled.
      final scaleButton = tester.widget<FilledButton>(upgradeButtons.last);
      expect(scaleButton.onPressed, isNull);
      final billingBefore = fake.billingCalls;
      await tester.tap(upgradeButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Upgrade to Growth?'), findsOneWidget);
      expect(fake.actionCalls, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Upgrade').last);
      await tester.pumpAndSettle();
      expect(fake.actionCalls, ['upgrade:growth:next_period']);
      expect(find.textContaining('provider webhook'), findsOneWidget);
      expect(fake.billingCalls, greaterThan(billingBefore));
    });

    testWidgets('plan change lists downgrades only, posts plan-change', (
      tester,
    ) async {
      final fake = _FakeBilling();
      await _pumpBilling(tester, fake, const [
        Perm.customerBillingView,
        Perm.customerBillingManage,
      ]);
      await _openManage(tester);
      await tester.tap(find.text('Show other plans (including downgrades)'));
      await tester.pumpAndSettle();
      expect(fake.tiersCalls, 1);
      expect(find.text('Lite'), findsOneWidget);
      // Current tier and upgrade tiers are not duplicated here.
      expect(find.text('Starter'), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Change'));
      await tester.pumpAndSettle();
      expect(find.text('Change to Lite?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Change plan'));
      await tester.pumpAndSettle();
      expect(fake.actionCalls, ['plan-change:leadtend_crm:lite']);
    });

    testWidgets(
      'cancel needs confirm; refusal verbatim, no refresh on failure',
      (tester) async {
        final fake = _FakeBilling()
          ..actionFailure = const ValidationFailure(
            'Only an active subscription can change plan',
          );
        await _pumpBilling(tester, fake, const [
          Perm.customerBillingView,
          Perm.customerBillingManage,
        ]);
        await _openManage(tester);
        final billingBefore = fake.billingCalls;
        await tester.tap(find.text('Cancel subscription'));
        await tester.pumpAndSettle();
        expect(find.text('Cancel this subscription?'), findsOneWidget);
        expect(fake.actionCalls, isEmpty);
        await tester.tap(
          find.widgetWithText(FilledButton, 'Cancel subscription'),
        );
        await tester.pumpAndSettle();
        expect(fake.actionCalls, ['cancel:next_billing_period']);
        expect(
          find.text('Only an active subscription can change plan'),
          findsOneWidget,
        );
        expect(fake.billingCalls, billingBefore);
      },
    );

    testWidgets('crypto subscription: honest note, no self-serve actions', (
      tester,
    ) async {
      final fake = _FakeBilling()..provider = 'moonpay';
      await _pumpBilling(tester, fake, const [
        Perm.customerBillingView,
        Perm.customerBillingManage,
      ]);
      await _openManage(tester);
      expect(find.textContaining('not a card subscription'), findsOneWidget);
      expect(find.text('Cancel subscription'), findsNothing);
      expect(fake.actionCalls, isEmpty);
    });
  });
}
