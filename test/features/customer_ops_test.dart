// Business-operations depth (ADR 0045) tests. Widget tests use a
// fake repository (synthetic fixtures only, never the real API);
// one payload-contract test runs the real OpsRepository over a fake
// Dio adapter.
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
import 'package:material_ui/material_ui.dart';

final class _FakeOpsRepository extends OpsRepository {
  _FakeOpsRepository({this.forbidden = false})
    : super(ApiClient(cookieStore: SecureCookieStore()));

  final bool forbidden;
  final List<String> requests = [];

  @override
  Future<Result<List<JsonMap>>> list(
    String resource, {
    String? query,
    String? kind,
    String? status,
    int limit = 100,
  }) async {
    requests.add('GET /ops/$resource');
    if (forbidden) {
      return const Err(ForbiddenFailure('Forbidden', code: 'forbidden'));
    }
    return Ok(switch (resource) {
      'documents' => [
        {
          'id': 'd1',
          'kind': 'invoice',
          'status': 'partially_paid',
          'number': 'INV-0001',
          'currency': 'USD',
          'total_minor': 21500,
          'paid_minor': 10000,
          'balance_minor': 11500,
        },
      ],
      'parties' => [
        {'id': 'p1', 'kind': 'customer', 'name': 'Acme Retail'},
      ],
      _ => const <JsonMap>[],
    });
  }

  @override
  Future<Result<JsonMap>> report(String path) async {
    requests.add('GET /ops/$path');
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
            'name': 'Acme Retail',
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
      jsonEncode({'items': <Object?>[], 'total': 0, 'limit': 100, 'offset': 0}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget _app(_FakeOpsRepository repo, Widget home) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      opsRepositoryProvider.overrideWithValue(repo),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'customer',
          roleName: 'Customer',
          permissions: [
            GrantedPermission(key: 'customer.crm.view', scope: 'own'),
            GrantedPermission(key: 'customer.crm.manage', scope: 'own'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: Scaffold(body: home),
    ),
  );
}

void main() {
  test('repository hits the ops documents endpoint', () async {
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
    final result = await repo.list('documents', kind: 'invoice');
    expect(result.valueOrNull, isEmpty);
    expect(
      adapter.requests.any((r) => r.contains('/api/v1/customer/ops/documents')),
      isTrue,
    );
  });

  testWidgets('documents page shows server totals and balance', (tester) async {
    final repo = _FakeOpsRepository();
    await tester.pumpWidget(_app(repo, const DocumentsPage()));
    await tester.pumpAndSettle();
    expect(find.text('Invoice INV-0001'), findsOneWidget);
    expect(find.textContaining('balance'), findsOneWidget);
    expect(find.textContaining('115'), findsWidgets);
    expect(repo.requests.any((r) => r.contains('/ops/documents')), isTrue);
  });

  testWidgets('documents page degrades honestly on 403', (tester) async {
    final repo = _FakeOpsRepository(forbidden: true);
    await tester.pumpWidget(_app(repo, const DocumentsPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('No access'), findsOneWidget);
  });

  testWidgets('parties page lists parties with add action', (tester) async {
    final repo = _FakeOpsRepository();
    await tester.pumpWidget(
      _app(repo, const OpsResourcePage(config: partiesConfig)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Acme Retail'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
    // Touch target: the FAB is at least 48dp tall.
    final fab = tester.getSize(find.byType(FloatingActionButton));
    expect(fab.height, greaterThanOrEqualTo(48));
  });

  testWidgets('reports page renders P&L and lead score formula', (
    tester,
  ) async {
    final repo = _FakeOpsRepository();
    await tester.pumpWidget(_app(repo, const OpsReportsPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('net'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Acme Retail'), 200);
    await tester.pumpAndSettle();
    expect(find.text('72'), findsOneWidget);
    expect(find.textContaining('engagement'), findsWidgets);
  });
}
