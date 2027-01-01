// Why: fresh single-record details wire GET
// /customer/ops/{resource}/{id} for the twelve generic ops
// resources plus GET /customer/ops/orders/{id}; these tests
// pin the exact encoded paths, the per-resource view/manage
// permission gating (no view key = zero fetch, view-only =
// no write actions), edit-from-fresh-record, and verbatim
// server refusals. Depends on OpsRepository, OpsResourcePage
// and TradeOrdersPage. Fixtures are labelled test data
// mirroring the documented DTO shapes; no sample business
// data ships in the app.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:leadtend_app/features/customer_workspace/data/ops_repository.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _FakeOpsRepository extends OpsRepository {
  _FakeOpsRepository({this.detailFailure})
    : super(ApiClient(cookieStore: SecureCookieStore()));

  final Failure? detailFailure;
  int listCalls = 0;
  final List<String> detailRequests = [];

  @override
  Future<Result<List<JsonMap>>> list(
    String resource, {
    String? query,
    String? kind,
    String? status,
    int limit = 100,
  }) async {
    listCalls++;
    return Ok(switch (resource) {
      'parties' => [
        {
          'id': 'party-1',
          'kind': 'customer',
          'name': 'Acme Retail',
          'email': 'stale@example.com',
        },
      ],
      'orders' => [
        {
          'id': 'order-1',
          'kind': 'purchase',
          'status': 'confirmed',
          'number': 'PO-0007',
          'currency': 'USD',
          'total_minor': 25000,
        },
      ],
      _ => const <JsonMap>[],
    });
  }

  @override
  Future<Result<JsonMap>> recordDetail(String resource, String id) async {
    detailRequests.add('$resource/$id');
    if (detailFailure != null) return Err(detailFailure!);
    if (resource == 'orders') {
      return Ok({
        'id': id,
        'kind': 'purchase',
        'status': 'confirmed',
        'number': 'PO-0007',
        'currency': 'USD',
        'subtotal_minor': 22727,
        'tax_minor': 2273,
        'total_minor': 25000,
        'expected_on': '2027-01-15',
        'lines': [
          {
            'id': 'line-1',
            'item_id': 'item-1',
            'quantity': 5,
            'fulfilled_quantity': 2,
            'unit_price_minor': 4545,
            'tax_rate_bps': 1000,
          },
        ],
      });
    }
    return Ok({
      'id': id,
      'kind': 'customer',
      'name': 'Acme Retail',
      'company': 'Acme Group',
      'email': 'fresh@example.com',
      'engagement_score': 72,
      'created_at': '2026-12-01T10:00:00Z',
      'updated_at': '2026-12-20T10:00:00Z',
    });
  }
}

final class _CaptureAdapter implements HttpClientAdapter {
  final List<String> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add('${options.method} ${options.path}');
    return ResponseBody.fromString(
      jsonEncode({
        'item': {'id': 'x-1'},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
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
  _FakeOpsRepository repo,
  List<String> keys,
  Widget home,
) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        opsRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('repository hits exact encoded record detail endpoints', () async {
    final adapter = _CaptureAdapter();
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://example.invalid',
        validateStatus: (_) => true,
      ),
    )..httpClientAdapter = adapter;
    final repo = OpsRepository(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    );

    for (final resource in const [
      'parties',
      'tax-rates',
      'warehouses',
      'variants',
      'segments',
      'content',
      'attributions',
      'custom-fields',
      'pipeline-stages',
      'tags',
      'tasks',
      'notes',
      'orders',
    ]) {
      final result = await repo.recordDetail(resource, 'id/1 x');
      expect(result.failureOrNull, isNull, reason: resource);
    }
    expect(adapter.requests, [
      for (final resource in const [
        'parties',
        'tax-rates',
        'warehouses',
        'variants',
        'segments',
        'content',
        'attributions',
        'custom-fields',
        'pipeline-stages',
        'tags',
        'tasks',
        'notes',
        'orders',
      ])
        'GET /api/v1/customer/ops/$resource/id%2F1%20x',
    ]);
  });

  testWidgets('tapping a party opens fresh detail, edit starts fresh', (
    tester,
  ) async {
    final repo = _FakeOpsRepository();
    await _pump(tester, repo, const [
      'customer.crm.view',
      'customer.crm.manage',
    ], const OpsResourcePage(config: partiesConfig));
    await tester.tap(find.text('Acme Retail'));
    await tester.pumpAndSettle();
    expect(repo.detailRequests, ['parties/party-1']);
    expect(find.text('fresh@example.com'), findsOneWidget);
    expect(find.text('stale@example.com'), findsNothing);
    expect(find.text('Acme Group'), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit record'), findsOneWidget);
    final emailField = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Email'),
    );
    expect(emailField.controller?.text, 'fresh@example.com');
  });

  testWidgets('menu Edit fetches fresh record before editing', (tester) async {
    final repo = _FakeOpsRepository();
    await _pump(tester, repo, const [
      'customer.crm.view',
      'customer.crm.manage',
    ], const OpsResourcePage(config: partiesConfig));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(repo.detailRequests, ['parties/party-1']);
    expect(find.text('Edit record'), findsOneWidget);
    final emailField = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Email'),
    );
    expect(emailField.controller?.text, 'fresh@example.com');
  });

  testWidgets('menu Edit refusal opens nothing, message verbatim', (
    tester,
  ) async {
    final repo = _FakeOpsRepository(
      detailFailure: const NotFoundFailure('Party not found'),
    );
    await _pump(tester, repo, const [
      'customer.crm.view',
      'customer.crm.manage',
    ], const OpsResourcePage(config: partiesConfig));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Party not found'), findsOneWidget);
    expect(find.text('Edit record'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('view-only party session has no write actions', (tester) async {
    final repo = _FakeOpsRepository();
    await _pump(tester, repo, const [
      'customer.crm.view',
    ], const OpsResourcePage(config: partiesConfig));
    expect(find.text('Add'), findsNothing);
    await tester.tap(find.text('Acme Retail'));
    await tester.pumpAndSettle();
    expect(find.text('fresh@example.com'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('no view permission fetches nothing for parties', (tester) async {
    final repo = _FakeOpsRepository();
    await _pump(
      tester,
      repo,
      const [],
      const OpsResourcePage(config: partiesConfig),
    );
    expect(find.text('Not available for your account'), findsOneWidget);
    expect(find.textContaining('customer.crm.view'), findsOneWidget);
    expect(repo.listCalls, 0);
    expect(repo.detailRequests, isEmpty);
  });

  testWidgets('detail refusal renders verbatim with retry', (tester) async {
    final repo = _FakeOpsRepository(
      detailFailure: const NotFoundFailure('Party not found'),
    );
    await _pump(tester, repo, const [
      'customer.crm.view',
    ], const OpsResourcePage(config: partiesConfig));
    await tester.tap(find.text('Acme Retail'));
    await tester.pumpAndSettle();
    expect(find.text('Party not found'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('tapping an order opens fresh detail with lines', (tester) async {
    final repo = _FakeOpsRepository();
    await _pump(tester, repo, const [
      'customer.inventory.view',
      'customer.inventory.manage',
    ], const TradeOrdersPage());
    await tester.tap(find.textContaining('PO-0007'));
    await tester.pumpAndSettle();
    expect(repo.detailRequests, ['orders/order-1']);
    expect(find.textContaining('Status: Confirmed'), findsOneWidget);
    expect(find.textContaining('fulfilled 2'), findsOneWidget);
    expect(find.textContaining('tax 10%'), findsOneWidget);
    expect(find.textContaining('Expected: 2027-01-15'), findsOneWidget);
  });

  testWidgets('view-only orders session cannot create or transition', (
    tester,
  ) async {
    final repo = _FakeOpsRepository();
    await _pump(tester, repo, const [
      'customer.inventory.view',
    ], const TradeOrdersPage());
    expect(find.text('New order'), findsNothing);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('View details'), findsOneWidget);
    expect(find.text('Receive stock'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('no inventory view fetches no orders', (tester) async {
    final repo = _FakeOpsRepository();
    await _pump(tester, repo, const [], const TradeOrdersPage());
    expect(find.text('Not available for your account'), findsOneWidget);
    expect(repo.listCalls, 0);
  });
}
