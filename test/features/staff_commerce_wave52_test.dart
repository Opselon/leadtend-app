// Wave 52: staff commerce & catalog actions (5 operations).
// Payload-contract tests capture the exact method/path/body the
// real repositories emit (verified against backend handlers,
// contracts and rbac_guard keys); widget tests prove permission
// gating (customer zero-fetch, catalog without services.view
// fetches nothing, staff-only order transitions) and verbatim
// server errors.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_subresource_sections.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/pricing_admin_tab.dart';
import 'package:leadtend_app/features/orders/data/datasources/orders_remote_datasource.dart';
import 'package:leadtend_app/features/orders/data/repositories/orders_repository_impl.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:leadtend_app/features/orders/presentation/pages/order_detail_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  String? rawBody;
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      rawBody ?? (statusCode == 204 ? '' : jsonEncode(responseBody)),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [
          rawBody != null
              ? 'text/html; charset=utf-8'
              : Headers.jsonContentType,
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

const _orderJson = <String, Object?>{
  'id': 'order-1',
  'service_code': 'website-build',
  'service_name': 'Website Build',
  'tier_key': 'basic',
  'status': 'paid',
  'payment_status': 'paid',
  'currency': 'USD',
  'total_minor': 250000,
  'subtotal_minor': 250000,
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T01:00:00Z',
};

void main() {
  group('payload contracts', () {
    test('order status posts exact body, note omitted when blank', () async {
      final adapter = _CaptureAdapter()..responseBody = _orderJson;
      final repo = OrdersRepositoryImpl(OrdersRemoteDataSource(_api(adapter)));
      final result = await repo.setStatus('order-1', 'in_progress');
      expect(result.valueOrNull?.status, 'paid');
      expect(adapter.calls, hasLength(1));
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/orders/order-1/status',
      );
      expect(adapter.calls.single.$3, {'status': 'in_progress'});

      await repo.setStatus('order-1', 'refunded', note: '  duplicate  ');
      expect(adapter.calls.last.$3, {
        'status': 'refunded',
        'note': 'duplicate',
      });
    });

    test('order status refusal shows verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 422
        ..responseBody = {
          'error': {
            'code': 'validation',
            'message': 'Order cannot move from cancelled to paid',
          },
        };
      final repo = OrdersRepositoryImpl(OrdersRemoteDataSource(_api(adapter)));
      final result = await repo.setStatus('order-1', 'paid');
      expect(
        result.failureOrNull?.message,
        contains('Order cannot move from cancelled to paid'),
      );
    });

    test('pricing check posts {text} and parses violations', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'quotable_as_written': false,
          'violations': [
            {
              'code': 'figure_without_range',
              'detail': 'No approved range for website-build',
            },
          ],
        };
      final repo = OperationsRepositoryImpl(
        OperationsRemoteDataSource(_api(adapter)),
      );
      final result = await repo.checkPricingText('Build: 2500 USD');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/pricing-config/check',
      );
      expect(adapter.calls.single.$3, {'text': 'Build: 2500 USD'});
      expect(result.valueOrNull?.quotableAsWritten, isFalse);
      expect(
        result.valueOrNull?.violations.single.detail,
        'No approved range for website-build',
      );
    });

    test('services catalog parses items envelope, nulls preserved', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [
            {
              'code': 'website-build',
              'title': 'Website Build',
              'service_group': 'presence',
              'tagline': 'A site that sells',
              'pricing_models': ['fixed', 'subscription'],
              'target_industries': <String>[],
              'sort_order': 1,
              'is_active': true,
            },
          ],
          'total': 1,
        };
      final repo = OperationsRepositoryImpl(
        OperationsRemoteDataSource(_api(adapter)),
      );
      final result = await repo.servicesCatalog();
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/services',
      );
      final service = result.valueOrNull!.single;
      expect(service.code, 'website-build');
      expect(service.pricingModels, ['fixed', 'subscription']);
    });

    test('proposal print returns HTML verbatim', () async {
      final adapter = _CaptureAdapter()
        ..rawBody = '<h1>Proposal</h1><p>Scope &amp; price</p>';
      final repo = LeadsRepositoryImpl(LeadsRemoteDataSource(_api(adapter)));
      final result = await repo.printProposal('draft-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/proposal-drafts/draft-1/print',
      );
      expect(result.valueOrNull, '<h1>Proposal</h1><p>Scope &amp; price</p>');
    });

    test('analysis point delete hits exact path (204)', () async {
      final adapter = _CaptureAdapter()..statusCode = 204;
      final repo = LeadsRepositoryImpl(LeadsRemoteDataSource(_api(adapter)));
      final result = await repo.deleteAnalysisPoint('lead-1', 'point-9');
      expect(result.isOk, isTrue);
      expect(adapter.calls.single.$1, 'DELETE');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/leads/lead-1/analysis-points/point-9',
      );
    });

    test('staff transitions mirror the backend map', () {
      Order order(String status) =>
          Order(JsonRecord({'id': 'o', 'status': status}));
      expect(order('draft').staffTransitions, ['cancelled']);
      expect(order('pending_payment').staffTransitions, ['paid', 'cancelled']);
      expect(order('paid').staffTransitions, [
        'in_progress',
        'completed',
        'refunded',
      ]);
      expect(order('refund_requested').staffTransitions, [
        'refunded',
        'paid',
        'in_progress',
        'completed',
      ]);
      expect(order('cancelled').staffTransitions, isEmpty);
      expect(order('refunded').staffTransitions, isEmpty);
    });

    test('htmlToPlainText strips tags and decodes entities', () {
      expect(
        htmlToPlainText(
          '<h1>Proposal</h1><p>Scope &amp; price</p>'
          '<ul><li>One</li><li>Two</li></ul>'
          '<script>alert(1)</script>',
        ),
        'Proposal\nScope & price\n• One\n• Two',
      );
    });
  });

  group('widget gating', () {
    testWidgets('catalog without services.view fetches nothing', (
      tester,
    ) async {
      final fake = FakeOperationsRepository();
      await tester.pumpWidget(_pricingHarness(fake, ['pricing.view']));
      await tester.ensureVisible(find.text('Catalog'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catalog'));
      await tester.pumpAndSettle();
      expect(find.text('No catalog access'), findsOneWidget);
      expect(fake.servicesCatalogCalls, 0);
    });

    testWidgets('catalog with services.view lists services', (tester) async {
      final fake = FakeOperationsRepository()
        ..servicesCatalogItems = const [
          CatalogService({
            'code': 'website-build',
            'title': 'Website Build',
            'service_group': 'presence',
            'tagline': 'A site that sells',
            'pricing_models': ['fixed'],
          }),
        ];
      await tester.pumpWidget(
        _pricingHarness(fake, ['pricing.view', 'services.view']),
      );
      await tester.ensureVisible(find.text('Catalog'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catalog'));
      await tester.pumpAndSettle();
      expect(find.text('Website Build'), findsOneWidget);
      expect(fake.servicesCatalogCalls, 1);
    });

    testWidgets('quote check shows violations verbatim', (tester) async {
      final fake = FakeOperationsRepository()
        ..pricingCheckResult = const PricingCheckResult({
          'quotable_as_written': false,
          'violations': [
            {
              'code': 'figure_without_range',
              'detail': 'No approved range for website-build',
            },
          ],
        });
      await tester.pumpWidget(_pricingHarness(fake, ['pricing.view']));
      await tester.ensureVisible(find.text('Quote check'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quote check'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Build: 2500 USD');
      await tester.tap(find.text('Check text'));
      await tester.pumpAndSettle();
      expect(fake.pricingCheckTexts, ['Build: 2500 USD']);
      expect(find.text('No approved range for website-build'), findsOneWidget);
    });

    testWidgets('customer order detail has no staff card, zero extra fetch', (
      tester,
    ) async {
      final fake = _FakeOrdersRepository();
      await tester.pumpWidget(_orderHarness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('Staff order status'), findsNothing);
      expect(fake.setStatusCalls, isEmpty);
    });

    testWidgets('orders.manage sees only allowed transitions', (tester) async {
      final fake = _FakeOrdersRepository();
      await tester.pumpWidget(_orderHarness(fake, ['orders.manage']));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Staff order status'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Staff order status'), findsOneWidget);
      // From paid: in_progress/completed/refunded only.
      expect(find.text('Move to In progress'), findsOneWidget);
      expect(find.text('Move to Completed'), findsOneWidget);
      expect(find.text('Move to Refunded'), findsOneWidget);
      expect(find.text('Move to Paid'), findsNothing);
      expect(find.text('Move to Cancelled'), findsNothing);
    });

    testWidgets('analysis delete needs fields.lead.ai.update', (tester) async {
      final fake = _FakeLeadsRepository();
      await tester.pumpWidget(_leadHarness(fake, ['fields.lead.ai.view']));
      await tester.pumpAndSettle();
      expect(find.text('Strong local demand'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(fake.deletedPoints, isEmpty);
    });

    testWidgets('analysis delete confirms then calls once', (tester) async {
      final fake = _FakeLeadsRepository();
      await tester.pumpWidget(
        _leadHarness(fake, ['fields.lead.ai.view', 'fields.lead.ai.update']),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.text('Delete this analysis point?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(fake.deletedPoints, [('lead-1', 'point-1')]);
    });

    testWidgets('customer lead sections fetch nothing', (tester) async {
      final fake = _FakeLeadsRepository();
      await tester.pumpWidget(_leadHarness(fake, const []));
      await tester.pumpAndSettle();
      expect(fake.analysisCalls, 0);
      expect(fake.proposalCalls, 0);
    });
  });
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: keys.isEmpty ? 'customer' : 'staff',
  roleName: 'Test',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _pricingHarness(FakeOperationsRepository fake, List<String> keys) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: const Scaffold(body: PricingAdminTab()),
    ),
  );
}

Widget _orderHarness(_FakeOrdersRepository fake, List<String> keys) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      ordersRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
    ],
    child: MaterialApp.router(
      theme: LtTheme.light(),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const OrderDetailPage(orderId: 'order-1'),
          ),
        ],
      ),
    ),
  );
}

Widget _leadHarness(_FakeLeadsRepository fake, List<String> keys) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      leadsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: Scaffold(
        body: ListView(
          children: [
            LeadSubresourceSections(
              leadId: 'lead-1',
              capabilities: _caps(keys),
            ),
          ],
        ),
      ),
    ),
  );
}

final class _FakeOrdersRepository implements OrdersRepository {
  final List<(String, String, String?)> setStatusCalls = [];

  @override
  Future<Result<Order>> get(String id) async =>
      const Ok(Order(JsonRecord(_orderJson)));

  @override
  Future<Result<Order>> setStatus(
    String id,
    String status, {
    String? note,
  }) async {
    setStatusCalls.add((id, status, note));
    return const Ok(Order(JsonRecord(_orderJson)));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakeLeadsRepository implements LeadsRepository {
  int analysisCalls = 0;
  int proposalCalls = 0;
  final List<(String, String)> deletedPoints = [];

  @override
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id) async {
    analysisCalls++;
    return const Ok([
      AnalysisPoint(
        JsonRecord({
          'id': 'point-1',
          'kind': 'strength',
          'text': 'Strong local demand',
          'confidence': 80,
        }),
      ),
    ]);
  }

  @override
  Future<Result<List<ProposalDraft>>> proposals(String id) async {
    proposalCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<void>> deleteAnalysisPoint(
    String leadId,
    String pointId,
  ) async {
    deletedPoints.add((leadId, pointId));
    return const Ok(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
