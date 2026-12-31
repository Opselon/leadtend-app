// Wave 79: warehouse stock adjustments (POST
// /customer/ops/stock-adjustments, customer.inventory.manage)
// + ops audit trail (GET /customer/ops/audit-events,
// customer.crm.view) — payload contracts, draft validation
// mirroring the backend, permission gating with zero fetch
// without the view key, confirm-before-apply, verbatim
// refusals, audit filter/load-more over the server total.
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
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/customer_workspace/data/ops_repository.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/ops_audit_stock.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/ops_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/ops_audit_stock_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

const _itemId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _warehouseId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
const _variantId = 'cccccccc-cccc-cccc-cccc-cccccccccccc';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(baseUrl: 'https://leadtend.tech', validateStatus: (_) => true),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(dio: dio, cookieStore: SecureCookieStore());
}

final class _FakeOps extends Fake implements OpsRepository {
  int adjustmentCalls = 0;
  int auditCalls = 0;
  StockAdjustmentDraft? lastDraft;
  String? lastKind;
  int lastOffset = -1;
  Failure? adjustmentFailure;
  int auditTotal = 1;

  @override
  Future<Result<StockAdjustmentResult>> stockAdjustment(
    StockAdjustmentDraft draft,
  ) async {
    adjustmentCalls++;
    lastDraft = draft;
    final failure = adjustmentFailure;
    if (failure != null) return Err(failure);
    return const Ok(
      StockAdjustmentResult(
        itemId: _itemId,
        warehouseId: _warehouseId,
        delta: -2.5,
        quantityAfter: 7.5,
        movementKind: 'adjustment',
      ),
    );
  }

  @override
  Future<Result<Page<OpsAuditEvent>>> auditEvents({
    String? kind,
    int limit = 50,
    int offset = 0,
  }) async {
    auditCalls++;
    lastKind = kind;
    lastOffset = offset;
    return Ok(
      Page(
        items: offset == 0
            ? const [
                OpsAuditEvent(
                  id: 'e1',
                  entityKind: 'inventory_item',
                  entityId: _itemId,
                  action: 'ops_stock_adjustment',
                  detail: {'delta': -2.5, 'quantity_after': 7.5},
                  createdAt: '2026-12-31T00:00:00Z',
                ),
              ]
            : const [],
        total: auditTotal,
        limit: limit,
        offset: offset,
      ),
    );
  }
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'customer',
  roleName: 'customer',
  permissions: <GrantedPermission>[
    for (final key in keys) GrantedPermission(key: key, scope: 'own'),
  ],
);

class _Pickers {
  int itemFetches = 0;
  int listFetches = 0;
}

Widget _stockHarness(_FakeOps repo, List<String> keys, _Pickers pickers) =>
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        opsRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
        opsItemsProvider.overrideWith((ref) async {
          pickers.itemFetches++;
          return const <JsonMap>[
            {
              'id': _itemId,
              'name': 'Widget',
              'sku': 'W-1',
              'quantity': 10,
              'unit': 'pcs',
            },
          ];
        }),
        opsListProvider.overrideWith((ref, filter) async {
          pickers.listFetches++;
          return switch (filter.resource) {
            'warehouses' => const <JsonMap>[
              {'id': _warehouseId, 'name': 'Main depot'},
            ],
            'variants' => const <JsonMap>[
              {
                'id': _variantId,
                'item_id': _itemId,
                'name': 'Red',
                'sku': 'W-1-R',
              },
            ],
            _ => const <JsonMap>[],
          };
        }),
      ],
      child: MaterialApp(
        theme: LtTheme.dark(),
        home: const Scaffold(body: StockAdjustmentTab()),
      ),
    );

Widget _auditHarness(_FakeOps repo, List<String> keys) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    opsRepositoryProvider.overrideWithValue(repo),
    capabilitiesProvider.overrideWithValue(_caps(keys)),
  ],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: const Scaffold(body: OpsAuditTrailTab()),
  ),
);

void main() {
  group('payload contracts', () {
    test('POST stock-adjustments emits exactly StockAdjustmentInput '
        'keys', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {
          'item': {
            'item_id': _itemId,
            'warehouse_id': _warehouseId,
            'variant_id': _variantId,
            'delta': -2.5,
            'quantity_after': 7.5,
            'movement_kind': 'count',
          },
        };
      final repo = OpsRepository(_api(adapter));
      final result = await repo.stockAdjustment(
        const StockAdjustmentDraft(
          itemId: _itemId,
          warehouseId: _warehouseId,
          variantId: _variantId,
          delta: -2.5,
          movementKind: 'count',
          reason: ' recount ',
        ),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/customer/ops/stock-adjustments',
      );
      final body = adapter.calls.single.$3! as Map;
      expect(body.keys.toSet(), {
        'item_id',
        'warehouse_id',
        'variant_id',
        'delta',
        'movement_kind',
        'reason',
      });
      expect(body['reason'], 'recount');
      expect(result.valueOrNull?.quantityAfter, 7.5);
    });

    test('optional variant/reason omitted, never null', () {
      const draft = StockAdjustmentDraft(
        itemId: _itemId,
        warehouseId: _warehouseId,
        delta: 5,
      );
      expect(draft.toInputJson().keys.toSet(), {
        'item_id',
        'warehouse_id',
        'delta',
        'movement_kind',
      });
    });

    test('GET audit-events carries kind/limit/offset and parses '
        'the page envelope', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {
          'items': [
            {
              'id': 'e1',
              'entity_kind': 'document',
              'entity_id': _itemId,
              'action': 'issued',
              'detail': {'from': 'draft', 'to': 'issued'},
              'created_at': '2026-12-31T00:00:00Z',
            },
          ],
          'total': 41,
          'limit': 50,
          'offset': 0,
        };
      final repo = OpsRepository(_api(adapter));
      final result = await repo.auditEvents(kind: 'document');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        contains('/api/v1/customer/ops/audit-events?'),
      );
      expect(adapter.calls.single.$2, contains('kind=document'));
      final page = result.valueOrNull!;
      expect(page.total, 41);
      expect(page.hasMore, isTrue);
      expect(page.items.single.action, 'issued');
      expect(page.items.single.detailPairs, [
        ('from', 'draft'),
        ('to', 'issued'),
      ]);
    });
  });

  group('draft validation mirrors backend', () {
    StockAdjustmentDraft draft({
      double delta = 1,
      String kind = 'adjustment',
      String reason = '',
    }) => StockAdjustmentDraft(
      itemId: _itemId,
      warehouseId: _warehouseId,
      delta: delta,
      movementKind: kind,
      reason: reason,
    );

    test('zero and non-finite deltas rejected', () {
      expect(draft(delta: 0).validate(), isNotNull);
      expect(draft(delta: double.nan).validate(), isNotNull);
      expect(draft(delta: double.infinity).validate(), isNotNull);
    });

    test('allocation must be positive, others may be negative', () {
      expect(draft(delta: -1, kind: 'allocation').validate(), isNotNull);
      expect(draft(delta: 1, kind: 'allocation').validate(), isNull);
      expect(draft(delta: -1, kind: 'transfer').validate(), isNull);
    });

    test('unknown kind and over-long reason rejected', () {
      expect(draft(kind: 'shrinkage').validate(), isNotNull);
      expect(draft(reason: 'x' * 301).validate(), isNotNull);
      expect(draft(reason: 'x' * 300).validate(), isNull);
    });
  });

  group('stock adjustment gating', () {
    testWidgets('manage without view fetches nothing', (tester) async {
      final repo = _FakeOps();
      final pickers = _Pickers();
      await tester.pumpWidget(
        _stockHarness(repo, const [Perm.customerInventoryManage], pickers),
      );
      await tester.pumpAndSettle();
      expect(find.text('Not available for your account'), findsOneWidget);
      expect(pickers.itemFetches, 0);
      expect(pickers.listFetches, 0);
      expect(repo.adjustmentCalls, 0);
    });

    testWidgets('view-only sees the form but cannot apply', (tester) async {
      final repo = _FakeOps();
      final pickers = _Pickers();
      await tester.pumpWidget(
        _stockHarness(repo, const [Perm.customerInventoryView], pickers),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('can view inventory'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Apply adjustment'),
      );
      expect(button.onPressed, isNull);
      expect(repo.adjustmentCalls, 0);
    });

    testWidgets('manage applies after confirmation and shows the '
        'server quantity', (tester) async {
      final repo = _FakeOps();
      final pickers = _Pickers();
      await tester.pumpWidget(
        _stockHarness(repo, const [
          Perm.customerInventoryView,
          Perm.customerInventoryManage,
        ], pickers),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Widget').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Main depot').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Quantity change *'),
        '-2.5',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Apply adjustment'));
      await tester.pumpAndSettle();
      expect(find.text('Apply stock adjustment?'), findsOneWidget);
      expect(repo.adjustmentCalls, 0);
      await tester.tap(find.text('Apply adjustment').last);
      await tester.pumpAndSettle();
      expect(repo.adjustmentCalls, 1);
      expect(repo.lastDraft?.itemId, _itemId);
      expect(repo.lastDraft?.warehouseId, _warehouseId);
      expect(repo.lastDraft?.delta, -2.5);
      expect(find.textContaining('Item quantity is now 7.5'), findsOneWidget);
    });

    testWidgets('server refusal is shown verbatim', (tester) async {
      final repo = _FakeOps()
        ..adjustmentFailure = const ServerFailure(
          'insufficient stock in this warehouse',
        );
      final pickers = _Pickers();
      await tester.pumpWidget(
        _stockHarness(repo, const [
          Perm.customerInventoryView,
          Perm.customerInventoryManage,
        ], pickers),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Widget').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Main depot').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Quantity change *'),
        '-99',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Apply adjustment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply adjustment').last);
      await tester.pumpAndSettle();
      expect(find.text('insufficient stock in this warehouse'), findsOneWidget);
    });
  });

  group('audit trail gating', () {
    testWidgets('without customer.crm.view nothing is fetched', (tester) async {
      final repo = _FakeOps();
      await tester.pumpWidget(
        _auditHarness(repo, const [Perm.customerCrmManage]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Not available for your account'), findsOneWidget);
      expect(repo.auditCalls, 0);
    });

    testWidgets('events render, filter and load-more use the '
        'server total', (tester) async {
      final repo = _FakeOps()..auditTotal = 2;
      await tester.pumpWidget(
        _auditHarness(repo, const [Perm.customerCrmView]),
      );
      await tester.pumpAndSettle();
      expect(repo.auditCalls, 1);
      expect(find.textContaining('Ops stock adjustment'), findsOneWidget);
      expect(find.text('Showing 1 of 2 events'), findsOneWidget);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(repo.lastOffset, 1);
      await tester.tap(find.text('Document'));
      await tester.pumpAndSettle();
      expect(repo.lastKind, 'document');
      expect(repo.lastOffset, 0);
    });
  });
}
