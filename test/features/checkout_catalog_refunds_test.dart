// Checkout catalog sync + refund executions: payload-contract
// tests capture the exact method/path/body the real repository
// emits for the four operations; widget tests prove no view
// key = zero fetch (manage-only included), view-only cannot
// mutate, disabled providers render verbatim, sync/refund
// dialogs confirm before calling, and a failed refresh keeps
// stale rows with mutations paused.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/checkout_catalog_refunds.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/checkout_catalog_refunds_sections.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/payments_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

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

OperationsRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return OperationsRepositoryImpl(
    OperationsRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

Widget _harness(
  FakeOperationsRepository repo, {
  required List<String> permissions,
  bool sectionsOnly = false,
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
    child: MaterialApp(
      home: Scaffold(
        body: sectionsOnly
            ? const SingleChildScrollView(
                child: Column(
                  children: [
                    CatalogSyncSection(epoch: 0),
                    RefundExecutionsSection(epoch: 0),
                  ],
                ),
              )
            : const PaymentsAdminTab(),
      ),
    ),
  );
}

Future<void> _openCheckout(WidgetTester tester) async {
  await tester.tap(find.text('Checkout'));
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('catalog sync status GET parses providers/links/runs', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'providers': {
            'paddle': {
              'sync_configured': false,
              'disabled_reason': 'Paddle sync is not configured',
              'checkout_enabled': false,
            },
          },
          'links': [
            {'provider': 'paddle', 'status': 'linked', 'count': 3},
          ],
          'runs': [
            {
              'id': 'run-1',
              'provider': 'paddle',
              'dry_run': true,
              'status': 'disabled',
              'summary': {'total': 2, 'disabled': 2},
              'started_at': '2026-12-31T10:00:00Z',
              'finished_at': '2026-12-31T10:00:01Z',
            },
          ],
        };
      final status = (await _repo(adapter).catalogSyncStatus()).valueOrNull!;
      expect(
        status.providers.single.disabledReason,
        contains('not configured'),
      );
      expect(status.links.single.count, 3);
      expect(status.runs.single.summary.disabled, 2);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/payments/checkout/catalog-sync',
      );
    });

    test('sync POST sends provider/dry_run/catalog_key only', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'run_id': 'run-2',
          'provider': 'moonpay',
          'dry_run': true,
          'status': 'disabled',
          'summary': {'total': 1, 'disabled': 1},
        };
      final result = (await _repo(adapter).syncCatalog(
        const CatalogSyncInput(
          provider: 'moonpay',
          dryRun: true,
          catalogKey: 'service:seo',
        ),
      )).valueOrNull!;
      expect(result.status, 'disabled');
      expect(adapter.calls.single.$1, 'POST');
      expect(adapter.calls.single.$3, {
        'provider': 'moonpay',
        'dry_run': true,
        'catalog_key': 'service:seo',
      });
    });

    test('refunds GET parses executions; POST body is exact', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'refunds': [
            {
              'id': 'refund-1',
              'order_id': 'order-1',
              'provider': 'paddle',
              'amount_minor': 5900,
              'currency': 'USD',
              'reason': 'duplicate charge',
              'status': 'pending_approval',
              'created_at': '2026-12-31T10:00:00Z',
            },
          ],
        };
      final refunds = (await _repo(adapter).refundExecutions()).valueOrNull!;
      expect(refunds.single.amountMinor, 5900);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/payments/checkout/refunds',
      );

      adapter.responseBody = {
        'refund': {
          'id': 'refund-2',
          'order_id': 'order-1',
          'status': 'approved',
        },
        'confirmation': 'reconciled only via webhook',
      };
      final outcome = (await _repo(adapter).executeRefund(
        const RefundExecutionInput(
          orderId: 'order-1',
          reason: 'duplicate charge',
          idempotencyKey: 'key-1',
        ),
      )).valueOrNull!;
      expect(outcome.refund.status, 'approved');
      expect(outcome.replayed, isFalse);
      expect(adapter.calls.last.$1, 'POST');
      // amount_minor omitted = full remaining refund server-side.
      expect(adapter.calls.last.$3, {
        'order_id': 'order-1',
        'reason': 'duplicate charge',
        'idempotency_key': 'key-1',
      });
    });
  });

  group('widget gating and flows', () {
    testWidgets('manage-only sections fetch nothing', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsManage],
          sectionsOnly: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.catalogSyncCalls, 0);
      expect(repo.refundCalls, 0);
      expect(find.textContaining('payments.view'), findsWidgets);
      expect(find.text('Run sync'), findsNothing);
      expect(find.text('Execute refund'), findsNothing);
    });

    testWidgets('view-only sees disabled providers, cannot mutate', (
      tester,
    ) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.paymentsView]),
      );
      await tester.pumpAndSettle();
      await _openCheckout(tester);
      expect(repo.catalogSyncCalls, 1);
      expect(repo.refundCalls, 1);
      expect(
        find.textContaining('Paddle sync is not configured'),
        findsOneWidget,
      );
      expect(find.text('No refund executions'), findsOneWidget);
      expect(find.text('Run sync'), findsNothing);
      expect(find.text('Execute refund'), findsNothing);
    });

    testWidgets('manage runs a dry-run sync after confirming', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      await _openCheckout(tester);
      await tester.ensureVisible(find.text('Run sync'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Run sync'));
      await tester.pumpAndSettle();
      expect(repo.catalogSyncRuns, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Run sync').last);
      await tester.pumpAndSettle();
      expect(repo.catalogSyncRuns.single.provider, 'paddle');
      expect(repo.catalogSyncRuns.single.dryRun, isTrue);
      expect(find.textContaining('Catalog sync disabled'), findsOneWidget);
    });

    testWidgets('manage executes refund; empty order refused in dialog', (
      tester,
    ) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      await _openCheckout(tester);
      await tester.ensureVisible(find.text('Execute refund'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Execute refund'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Execute refund').last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Order ID is required.'), findsOneWidget);
      expect(repo.executedRefunds, isEmpty);

      await tester.enterText(
        find.byKey(const Key('refund-order-id')),
        'order-9',
      );
      await tester.enterText(
        find.byKey(const Key('refund-reason')),
        'customer request',
      );
      await tester.tap(
        find.widgetWithText(FilledButton, 'Execute refund').last,
      );
      await tester.pumpAndSettle();
      expect(repo.executedRefunds.single.orderId, 'order-9');
      expect(repo.executedRefunds.single.amountMinor, isNull);
      expect(
        repo.executedRefunds.single.idempotencyKey,
        startsWith('app-refund-'),
      );
      expect(find.textContaining('pending_approval'), findsWidgets);
    });

    testWidgets('failed refresh after sync pauses mutations (stale)', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..catalogSyncRefreshFailure = const ServerFailure('refresh exploded');
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.paymentsView, Perm.paymentsManage],
        ),
      );
      await tester.pumpAndSettle();
      await _openCheckout(tester);
      await tester.ensureVisible(find.text('Run sync'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Run sync'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Run sync').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Refresh failed'), findsOneWidget);
      expect(find.textContaining('refresh exploded'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Run sync'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
    });
  });
}
