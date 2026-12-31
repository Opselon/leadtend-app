// Pricing item detail/edit: payload-contract tests capture
// the exact method/path/body the real repository emits for
// GET+PUT /service-prices/{id} and GET+PUT
// /pricing-ranges/{id} (OpenAPI PriceInput /
// UpdatePricingRangeRequest, never invented fields); widget
// tests prove no pricing.view = zero fetch (manage-only
// included), view-only cannot edit, the PUT edit flow is
// prefilled from the fresh GET, step-up prompts and retries
// once, refusals show verbatim, and a failed refresh keeps
// the record stale with editing paused. Fixtures are
// labelled test data only.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/pricing_item_detail_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  int status = 200;
  Object? responseBody = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.path, options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

OperationsRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example.invalid',
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = adapter;
  return OperationsRepositoryImpl(
    OperationsRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _priceFixture = JsonRecord({
  'id': 'price-1',
  'service_code': 'website',
  'service_name': 'Website',
  'service_group': 'build',
  'tagline': 'Fixture tagline',
  'currency': 'USD',
  'base_price_usd': 590,
  'discount_percent': 10,
  'effective_price_usd': 531,
  'price_label': r'$531',
  'billing_period': 'one_time',
  'price_type': 'starting',
  'is_active': true,
  'sort_order': 3,
  'paddle_price_id': 'pri_fixture',
  'notes': 'fixture note',
  'created_at': '2026-12-01T00:00:00Z',
  'updated_at': '2026-12-02T00:00:00Z',
});

const _rangeFixture = PricingRange(
  JsonRecord({
    'id': 'range-1',
    'workspace_id': 'ws-1',
    'service_code': 'website',
    'min_usd': 490,
    'max_usd': 990,
    'currency': 'USD',
    'notes': 'approved fixture',
    'is_active': true,
    'approved_by': 'user-1',
    'approved_at': '2026-12-01T00:00:00Z',
    'created_at': '2026-12-01T00:00:00Z',
    'updated_at': '2026-12-02T00:00:00Z',
  }),
);

Widget _harness(
  FakeOperationsRepository repo, {
  required List<String> permissions,
  required Widget page,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(repo),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'staff',
          permissions: [
            for (final key in permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(home: page),
  );
}

FakeOperationsRepository _seeded() => FakeOperationsRepository()
  ..servicePriceDetail = _priceFixture
  ..pricingRangeDetail = _rangeFixture;

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('service price GET parses and PUT sends exact PriceInput', () async {
      final adapter = _CaptureAdapter()..responseBody = _priceFixture.fields;
      final repo = _repo(adapter);
      final got = await repo.servicePrice('price-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/service-prices/price-1');
      expect(adapter.calls.single.$3, isNull);
      expect(got.valueOrNull?.fields.str('service_code'), 'website');
      expect(got.valueOrNull?.fields.integer('effective_price_usd'), 531);

      await repo.replaceServicePrice(
        'price-1',
        const ServicePriceInput(
          serviceCode: 'website',
          basePriceUsd: 640,
          discountPercent: 5,
          billingPeriod: 'monthly',
          priceType: 'fixed',
          isActive: false,
          sortOrder: 7,
          paddlePriceId: 'pri_fixture',
          notes: 'repriced',
        ),
      );
      expect(adapter.calls.last.$1, 'PUT');
      expect(adapter.calls.last.$2, '/api/v1/service-prices/price-1');
      expect(adapter.calls.last.$3, {
        'service_code': 'website',
        'base_price_usd': 640,
        'discount_percent': 5,
        'billing_period': 'monthly',
        'price_type': 'fixed',
        'is_active': false,
        'sort_order': 7,
        'paddle_price_id': 'pri_fixture',
        'moonpay_paylink_id': null,
        'moonpay_paylink_url': null,
        'notes': 'repriced',
      });
    });

    test('pricing range GET parses and PUT sends exact update body', () async {
      final adapter = _CaptureAdapter()..responseBody = _rangeFixture.fields;
      final repo = _repo(adapter);
      final got = await repo.pricingRange('range-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/pricing-ranges/range-1');
      expect(got.valueOrNull?.minUsd, 490);
      expect(got.valueOrNull?.currency, 'USD');
      expect(got.valueOrNull?.approvedBy, 'user-1');

      await repo.replacePricingRange(
        'range-1',
        minUsd: 550,
        maxUsd: 1200,
        notes: '  widened  ',
        isActive: true,
      );
      expect(adapter.calls.last.$1, 'PUT');
      expect(adapter.calls.last.$2, '/api/v1/pricing-ranges/range-1');
      // Exactly UpdatePricingRangeRequest: no service_code.
      expect(adapter.calls.last.$3, {
        'min_usd': 550,
        'max_usd': 1200,
        'notes': 'widened',
        'is_active': true,
      });

      await repo.replacePricingRange(
        'range-1',
        minUsd: 550,
        maxUsd: 1200,
        isActive: false,
      );
      expect((adapter.calls.last.$3 as Map)['notes'], isNull);
    });

    test('409 refusal surfaces verbatim', () async {
      final adapter = _CaptureAdapter()
        ..status = 409
        ..responseBody = {
          'error': {
            'code': 'conflict',
            'message': 'Another active range exists for this service',
          },
        };
      final result = await _repo(adapter)
          .replacePricingRange('range-1', minUsd: 1, maxUsd: 2, isActive: true);
      expect(
        result.failureOrNull?.message,
        'Another active range exists for this service',
      );
    });
  });

  group('detail gating and edit flows', () {
    testWidgets('no pricing.view = zero fetch on both detail pages', (
      tester,
    ) async {
      for (final permissions in <List<String>>[
        const [],
        const [Perm.pricingManage],
      ]) {
        final repo = _seeded();
        await tester.pumpWidget(
          _harness(
            repo,
            permissions: permissions,
            page: const ServicePriceDetailPage(id: 'price-1'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('No pricing access'), findsOneWidget);
        expect(repo.servicePriceDetailCalls, 0);

        await tester.pumpWidget(
          _harness(
            repo,
            permissions: permissions,
            page: const PricingRangeDetailPage(id: 'range-1'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('No pricing access'), findsOneWidget);
        expect(repo.pricingRangeDetailCalls, 0);
      }
    });

    testWidgets('view-only sees fresh detail and no edit affordance', (
      tester,
    ) async {
      final repo = _seeded();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.pricingView],
          page: const ServicePriceDetailPage(id: 'price-1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.servicePriceDetailCalls, 1);
      expect(find.text('Website'), findsOneWidget);
      expect(find.text('fixture note'), findsOneWidget);
      expect(find.byKey(const Key('edit-service-price')), findsNothing);

      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.pricingView],
          page: const PricingRangeDetailPage(id: 'range-1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.pricingRangeDetailCalls, 1);
      expect(find.text('approved fixture'), findsOneWidget);
      expect(find.byKey(const Key('edit-pricing-range')), findsNothing);
    });

    testWidgets('service price edit PUTs values prefilled from fresh GET', (
      tester,
    ) async {
      final repo = _seeded();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.pricingView, Perm.pricingManage],
          page: const ServicePriceDetailPage(id: 'price-1'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit-service-price')));
      await tester.pumpAndSettle();
      // Prefilled from the fresh GET, not invented.
      expect(find.widgetWithText(TextField, '590'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, '590'), '640');
      await tester.tap(find.text('Save price'));
      await tester.pumpAndSettle();
      expect(repo.replacedPrices, hasLength(1));
      final (id, input) = repo.replacedPrices.single;
      expect(id, 'price-1');
      expect(input.serviceCode, 'website');
      expect(input.basePriceUsd, 640);
      expect(input.discountPercent, 10);
      expect(input.sortOrder, 3);
      expect(input.paddlePriceId, 'pri_fixture');
      expect(input.notes, 'fixture note');
      expect(find.text('Service price updated.'), findsOneWidget);
    });

    testWidgets('range edit step-up prompts, retries once, then saves', (
      tester,
    ) async {
      final repo = _seeded()..replaceStepUpOnce = true;
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.pricingView, Perm.pricingManage],
          page: const PricingRangeDetailPage(id: 'range-1'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit-pricing-range')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '490'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, '990'), '1200');
      await tester.tap(find.text('Save range'));
      // The form dialog's progress spinner animates while the
      // step-up prompt is open, so settle would never finish.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('stepup-password')),
        'fixture-password',
      );
      await tester.tap(find.byKey(const Key('stepup-confirm')));
      await tester.pumpAndSettle();
      expect(repo.stepUpCalls, 1);
      expect(repo.replacedRanges, hasLength(2));
      expect(repo.replacedRanges.last, (
        'range-1',
        490,
        1200,
        'approved fixture',
        true,
      ));
      expect(find.text('Quote range updated.'), findsOneWidget);
    });

    testWidgets('range refusal shows verbatim and dialog stays open', (
      tester,
    ) async {
      final repo = _seeded()
        ..writeFailure = const ValidationFailure(
          'Another active range exists for this service',
          code: 'conflict',
        );
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.pricingView, Perm.pricingManage],
          page: const PricingRangeDetailPage(id: 'range-1'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit-pricing-range')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save range'));
      await tester.pumpAndSettle();
      expect(
        find.text('Another active range exists for this service'),
        findsOneWidget,
      );
      expect(find.text('Edit quote range'), findsOneWidget);
    });

    testWidgets('failed refresh keeps stale record, editing paused', (
      tester,
    ) async {
      final repo = _seeded();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.pricingView, Perm.pricingManage],
          page: const ServicePriceDetailPage(id: 'price-1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Website'), findsOneWidget);
      repo.detailFailure = const ServerFailure('pricing store unavailable');
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Refresh failed'), findsOneWidget);
      expect(find.textContaining('pricing store unavailable'), findsOneWidget);
      expect(find.text('Website'), findsOneWidget);
      final edit = tester.widget<FilledButton>(
        find.byKey(const Key('edit-service-price')),
      );
      expect(edit.onPressed, isNull);
    });
  });
}
