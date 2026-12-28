// Business-operations depth (ADR 0045) widget tests with a fake Dio
// adapter behind the real ApiClient/OpsRepository — never the real
// API. Fixtures are synthetic test data only.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:material_ui/material_ui.dart';

final class _FakeAdapter implements HttpClientAdapter {
  final List<String> requests = [];
  int status = 200;

  Object? _bodyFor(String path) {
    if (path.contains('/ops/documents')) {
      return {
        'items': [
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
        'total': 1,
        'limit': 100,
        'offset': 0,
      };
    }
    if (path.contains('/ops/parties')) {
      return {
        'items': [
          {'id': 'p1', 'kind': 'customer', 'name': 'Acme Retail'},
        ],
        'total': 1,
        'limit': 100,
        'offset': 0,
      };
    }
    if (path.contains('/ops/reports/financial')) {
      return {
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
      };
    }
    if (path.contains('/ops/lead-scores')) {
      return {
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
      };
    }
    return {'items': <Object?>[], 'total': 0, 'limit': 100, 'offset': 0};
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add('${options.method} ${options.path}');
    return ResponseBody.fromString(
      jsonEncode(_bodyFor(options.path)),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget _app(_FakeAdapter adapter, Widget home) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example.invalid',
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = adapter;
  return ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(
        ApiClient(cookieStore: SecureCookieStore(), dio: dio),
      ),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: Scaffold(body: home),
    ),
  );
}

void main() {
  testWidgets('documents page shows server totals and balance', (tester) async {
    final adapter = _FakeAdapter();
    await tester.pumpWidget(_app(adapter, const DocumentsPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Invoice INV-0001'), findsOneWidget);
    expect(find.textContaining('balance'), findsOneWidget);
    expect(find.textContaining('115'), findsWidgets);
    expect(adapter.requests.any((r) => r.contains('/ops/documents')), isTrue);
  });

  testWidgets('documents page degrades honestly on 403', (tester) async {
    final adapter = _FakeAdapter()..status = 403;
    await tester.pumpWidget(_app(adapter, const DocumentsPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('No access'), findsOneWidget);
  });

  testWidgets('parties page lists parties with add action', (tester) async {
    final adapter = _FakeAdapter();
    await tester.pumpWidget(
      _app(adapter, const OpsResourcePage(config: partiesConfig)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Acme Retail'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
    // Touch target: the FAB is at least 48dp tall.
    final fab = tester.getSize(find.byType(FloatingActionButton));
    expect(fab.height, greaterThanOrEqualTo(48));
  });

  testWidgets('reports page renders P&L and lead score formula', (
    tester,
  ) async {
    final adapter = _FakeAdapter();
    await tester.pumpWidget(_app(adapter, const OpsReportsPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('net'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Acme Retail'), 200);
    expect(find.text('72'), findsOneWidget);
    expect(find.textContaining('engagement'), findsWidgets);
  });
}
