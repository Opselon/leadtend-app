// Payload-contract tests for team/roles/pricing admin writes (issue
// #12). A fake Dio adapter captures the exact method/path/body the
// real repository + datasource emit; expectations are the verified
// OpenAPI request schemas, never invented fields.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';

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

void expectCall(
  (String, String, Object?) call,
  String method,
  String path,
  Object? body,
) {
  expect(call.$1, method);
  expect(call.$2, path);
  expect(call.$3, body);
}

void main() {
  late _CaptureAdapter adapter;
  late OperationsRepositoryImpl repo;

  setUp(() {
    adapter = _CaptureAdapter();
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://example.invalid',
        // Mirrors ApiClient's own Dio: error envelopes are data.
        validateStatus: (_) => true,
      ),
    )..httpClientAdapter = adapter;
    repo = OperationsRepositoryImpl(
      OperationsRemoteDataSource(
        ApiClient(cookieStore: SecureCookieStore(), dio: dio),
      ),
    );
  });

  test('invite posts email + role_id only', () async {
    adapter.responseBody = {
      'id': 'inv-1',
      'email': 'new@example.com',
      'role_id': 'role-1',
      'role_key': 'sales',
      'role_name': 'Sales',
      'status': 'pending',
      'email_delivery': 'not_configured',
    };
    final result = await repo.invite(
      email: ' new@example.com ',
      roleId: 'role-1',
    );
    expectCall(adapter.calls.single, 'POST', '/api/v1/team/invitations', {
      'email': 'new@example.com',
      'role_id': 'role-1',
    });
    expect(result.valueOrNull?.emailDelivery, 'not_configured');
  });

  test('invite without role omits role_id (server default)', () async {
    await repo.invite(email: 'a@example.com');
    expect(adapter.calls.single.$3, {'email': 'a@example.com'});
  });

  test('role change patches role_id; remove/revoke delete', () async {
    await repo.changeMemberRole('user-9', roleId: 'role-2');
    await repo.removeMember('user-9');
    await repo.revokeInvitation('inv-3');
    expectCall(adapter.calls[0], 'PATCH', '/api/v1/team/user-9', {
      'role_id': 'role-2',
    });
    expectCall(adapter.calls[1], 'DELETE', '/api/v1/team/user-9', null);
    expectCall(
      adapter.calls[2],
      'DELETE',
      '/api/v1/team/invitations/inv-3',
      null,
    );
  });

  test(
    'create role sends display_name, description, grants with scope',
    () async {
      await repo.createRole(
        displayName: ' Support ',
        description: ' Helps customers ',
        permissions: const [
          RoleGrant({'key': 'leads.view', 'scope': 'assigned'}),
          RoleGrant({'key': 'tasks.view', 'scope': 'all'}),
        ],
      );
      expectCall(adapter.calls.single, 'POST', '/api/v1/roles', {
        'display_name': 'Support',
        'description': 'Helps customers',
        'permissions': [
          {'key': 'leads.view', 'scope': 'assigned'},
          {'key': 'tasks.view', 'scope': 'all'},
        ],
      });
    },
  );

  test('update role sends explicit null description to clear it', () async {
    await repo.updateRole(
      'role-7',
      displayName: 'Support',
      description: '',
      permissions: const [],
    );
    expect(adapter.calls.single.$1, 'PATCH');
    expect(adapter.calls.single.$2, '/api/v1/roles/role-7');
    expect((adapter.calls.single.$3 as Map)['description'], isNull);
  });

  test('tier patch round-trips provider ids verbatim', () async {
    await repo.updatePricingTier(
      'tier-1',
      priceUsd: 890,
      isActive: true,
      paddlePriceId: 'pri_123',
    );
    expectCall(adapter.calls.single, 'PATCH', '/api/v1/pricing-tiers/tier-1', {
      'price_usd': 890,
      'is_active': true,
      'paddle_price_id': 'pri_123',
      'moonpay_paylink_id': null,
      'moonpay_paylink_url': null,
    });
  });

  test('addon patch sends percent, minimum, active', () async {
    await repo.updatePricingAddon(
      'extra-pages',
      pricePercent: 15,
      minPriceUsd: 120,
      isActive: false,
    );
    expectCall(
      adapter.calls.single,
      'PATCH',
      '/api/v1/pricing-addons/extra-pages',
      {'price_percent': 15, 'min_price_usd': 120, 'is_active': false},
    );
  });

  test('service price create/update send the full PriceInput', () async {
    const input = ServicePriceInput(
      serviceCode: 'website',
      basePriceUsd: 590,
      discountPercent: 10,
      billingPeriod: 'one_time',
      priceType: 'starting',
      isActive: true,
      sortOrder: 3,
      paddlePriceId: 'pri_9',
      notes: 'launch',
    );
    await repo.createServicePrice(input);
    await repo.updateServicePrice('price-1', input);
    await repo.deleteServicePrice('price-1');
    expect(adapter.calls[0].$1, 'POST');
    expect(adapter.calls[0].$2, '/api/v1/service-prices');
    expect(adapter.calls[0].$3, {
      'service_code': 'website',
      'base_price_usd': 590,
      'discount_percent': 10,
      'billing_period': 'one_time',
      'price_type': 'starting',
      'is_active': true,
      'sort_order': 3,
      'paddle_price_id': 'pri_9',
      'moonpay_paylink_id': null,
      'moonpay_paylink_url': null,
      'notes': 'launch',
    });
    expect(adapter.calls[1].$1, 'PATCH');
    expect(adapter.calls[1].$2, '/api/v1/service-prices/price-1');
    expectCall(
      adapter.calls[2],
      'DELETE',
      '/api/v1/service-prices/price-1',
      null,
    );
  });

  test('pricing range create/toggle/delete payloads', () async {
    await repo.createPricingRange(
      serviceCode: 'website',
      minUsd: 490,
      maxUsd: 990,
      notes: ' approved ',
    );
    await repo.setPricingRangeActive('range-1', isActive: false);
    await repo.deletePricingRange('range-1');
    expectCall(adapter.calls[0], 'POST', '/api/v1/pricing-ranges', {
      'service_code': 'website',
      'min_usd': 490,
      'max_usd': 990,
      'notes': 'approved',
    });
    expectCall(adapter.calls[1], 'PATCH', '/api/v1/pricing-ranges/range-1', {
      'is_active': false,
    });
    expectCall(
      adapter.calls[2],
      'DELETE',
      '/api/v1/pricing-ranges/range-1',
      null,
    );
  });

  test('server error envelope surfaces verbatim', () async {
    adapter.status = 422;
    adapter.responseBody = {
      'error': {
        'code': 'validation',
        'message': 'Cannot demote the last owner of the workspace',
      },
    };
    final result = await repo.changeMemberRole('user-1', roleId: 'role-2');
    expect(
      result.failureOrNull?.message,
      'Cannot demote the last owner of the workspace',
    );
  });
}
