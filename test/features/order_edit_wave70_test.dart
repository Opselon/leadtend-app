// Wave 70: PATCH /api/v1/orders/{id} (orders.update).
// PATCH is a FULL replace server-side: payload tests prove the
// current service/tier/add-ons are resent unchanged (nothing
// wiped), requirements can be cleared, and refusals show
// verbatim. Widget tests prove orders.view-only sees no edit
// control, accepted/invoiced/paid orders show none, and the
// edit -> confirm flow calls update exactly once.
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
import 'package:leadtend_app/features/orders/data/datasources/orders_remote_datasource.dart';
import 'package:leadtend_app/features/orders/data/repositories/orders_repository_impl.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:leadtend_app/features/orders/presentation/pages/order_detail_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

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

Map<String, Object?> _orderJson({
  String status = 'draft',
  Object? contractAcceptedAt,
  Object? invoiceId,
}) => {
  'id': 'order-1',
  'client_user_id': 'u1',
  'service_code': 'website-build',
  'service_name': 'Website Build',
  'tier_key': 'basic',
  'status': status,
  'currency': 'USD',
  'total_minor': 250000,
  'subtotal_minor': 250000,
  'requirements': 'Old requirements',
  'customization': {'theme': 'Clean light', 'notes': 'Keep logo'},
  'selected_addons': [
    {'addon_key': 'seo', 'quantity': 2, 'option': null},
    {'addon_key': 'copy', 'quantity': 1, 'option': 'EN'},
  ],
  'contract_accepted_at': contractAcceptedAt,
  'invoice_id': invoiceId,
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T01:00:00Z',
};

void main() {
  group('payload contract', () {
    test('PATCH resends service/tier/add-ons unchanged', () async {
      final adapter = _CaptureAdapter()..responseBody = _orderJson();
      final repo = OrdersRepositoryImpl(OrdersRemoteDataSource(_api(adapter)));
      final result = await repo.update(
        Order(JsonRecord(_orderJson())),
        requirements: '  New requirements  ',
        customization: const {'theme': 'Dark premium'},
        submit: false,
      );
      expect(result.valueOrNull?.id, 'order-1');
      expect(adapter.calls.single.$1, 'PATCH');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/orders/order-1',
      );
      expect(adapter.calls.single.$3, {
        'service_code': 'website-build',
        'tier_key': 'basic',
        'addons': [
          {'addon_key': 'seo', 'quantity': 2},
          {'addon_key': 'copy', 'quantity': 1, 'option': 'EN'},
        ],
        'customization': {'theme': 'Dark premium'},
        'requirements': 'New requirements',
        'submit': false,
      });
    });

    test('blank requirements clears with explicit null', () async {
      final adapter = _CaptureAdapter()..responseBody = _orderJson();
      final repo = OrdersRepositoryImpl(OrdersRemoteDataSource(_api(adapter)));
      await repo.update(
        Order(JsonRecord(_orderJson(status: 'pending_payment'))),
        requirements: '   ',
        customization: const {},
        submit: true,
      );
      final body = adapter.calls.single.$3! as Map<String, Object?>;
      expect(body['requirements'], isNull);
      expect(body['submit'], isTrue);
    });

    test('server refusal shows verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 422
        ..responseBody = {
          'error': {
            'code': 'validation',
            'message':
                'Agreement already accepted; changes require a new '
                'order or written change agreement',
          },
        };
      final repo = OrdersRepositoryImpl(OrdersRemoteDataSource(_api(adapter)));
      final result = await repo.update(
        Order(JsonRecord(_orderJson())),
        requirements: 'x',
        customization: const {},
        submit: false,
      );
      expect(
        result.failureOrNull?.message,
        contains('Agreement already accepted'),
      );
    });
  });

  group('canEdit mirrors backend window', () {
    test('draft and pending editable; others not', () {
      expect(Order(JsonRecord(_orderJson())).canEdit, isTrue);
      expect(
        Order(JsonRecord(_orderJson(status: 'pending_payment'))).canEdit,
        isTrue,
      );
      for (final status in ['paid', 'in_progress', 'completed', 'cancelled']) {
        expect(
          Order(JsonRecord(_orderJson(status: status))).canEdit,
          isFalse,
          reason: status,
        );
      }
      expect(
        Order(
          JsonRecord(_orderJson(contractAcceptedAt: '2026-12-30T00:00:00Z')),
        ).canEdit,
        isFalse,
      );
      expect(
        Order(JsonRecord(_orderJson(invoiceId: 'inv-1'))).canEdit,
        isFalse,
      );
    });
  });

  group('widget gating and flow', () {
    testWidgets('orders.view only sees no edit control', (tester) async {
      final fake = _FakeOrdersRepository(_orderJson());
      await tester.pumpWidget(_harness(fake, ['orders.view'], userId: 'u1'));
      await tester.pumpAndSettle();
      expect(find.text('Edit order'), findsNothing);
      expect(fake.updateCalls, isEmpty);
    });

    testWidgets('paid order shows no edit control even with update', (
      tester,
    ) async {
      final fake = _FakeOrdersRepository(_orderJson(status: 'paid'));
      await tester.pumpWidget(
        _harness(fake, ['orders.view', 'orders.update'], userId: 'u1'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit order'), findsNothing);
    });

    testWidgets('staff cannot edit another customer pending order', (
      tester,
    ) async {
      final fake = _FakeOrdersRepository(_orderJson(status: 'pending_payment'));
      await tester.pumpWidget(
        _harness(fake, ['orders.view', 'orders.update'], userId: 'staff-9'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit order'), findsNothing);
    });

    testWidgets('edit flow confirms then updates once', (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fake = _FakeOrdersRepository(_orderJson());
      await tester.pumpWidget(
        _harness(fake, ['orders.view', 'orders.update'], userId: 'u1'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit order'));
      await tester.pumpAndSettle();
      expect(find.text('Edit order'), findsWidgets);
      await tester.enterText(
        find.widgetWithText(TextField, 'Requirements'),
        'Brand new requirements',
      );
      await tester.tap(find.text('Review & save'));
      await tester.pumpAndSettle();
      expect(find.text('Save order changes?'), findsOneWidget);
      expect(fake.updateCalls, isEmpty);
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(fake.updateCalls, hasLength(1));
      expect(fake.updateCalls.single.$2, 'Brand new requirements');
      expect(fake.updateCalls.single.$4, isFalse);
      // Untouched customization survives the dialog round-trip.
      expect(fake.updateCalls.single.$3['theme'], 'Clean light');
      expect(fake.updateCalls.single.$3['notes'], 'Keep logo');
    });

    testWidgets('unrepresented customization values are preserved', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final json = _orderJson()
        ..['customization'] = {
          'theme': 'Service-specific theme',
          'future_field': 'keep-me',
        };
      final fake = _FakeOrdersRepository(json);
      await tester.pumpWidget(
        _harness(fake, ['orders.view', 'orders.update'], userId: 'u1'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review & save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(fake.updateCalls.single.$3['theme'], 'Service-specific theme');
      expect(fake.updateCalls.single.$3['future_field'], 'keep-me');
    });
  });
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'Test',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _harness(
  _FakeOrdersRepository fake,
  List<String> keys, {
  required String userId,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      ordersRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
      sessionProvider.overrideWithValue(
        Session(
          user: AppUser(id: userId, email: 'a@b.c', displayName: 'A'),
          workspace: const Workspace(id: 'w1', name: 'W', slug: 'w'),
          role: 'customer',
          roleKey: 'customer',
          roleName: 'Customer',
          capabilities: _caps(keys),
        ),
      ),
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

final class _FakeOrdersRepository implements OrdersRepository {
  _FakeOrdersRepository(this.json);
  final Map<String, Object?> json;
  final List<(String, String?, Map<String, String>, bool)> updateCalls = [];

  @override
  Future<Result<Order>> get(String id) async => Ok(Order(JsonRecord(json)));

  @override
  Future<Result<Order>> update(
    Order order, {
    required String? requirements,
    required Map<String, String> customization,
    required bool submit,
  }) async {
    updateCalls.add((order.id, requirements, customization, submit));
    return Ok(Order(JsonRecord(json)));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
