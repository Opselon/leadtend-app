// Wave 74: platform-admin erasure + dead-letter (5 ops).
// Payload tests capture exact method/path/body the real
// repository emits (verified against backend data_rights.rs +
// bi.rs dead_letter + rbac_guard data.erasure.admin/usage.view
// + middleware step-up on every erasure mutation). Widget
// tests prove per-key gating with fetch counts, typed
// confirmations, force-reason rule, step-up retry, and that
// unavailable dead-letter sources never render as zero.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/repositories/operations_repository.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/platform_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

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

OperationsRepository _repo(_CaptureAdapter adapter) {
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

const _pendingRow = <String, Object?>{
  'id': 'er-1',
  'kind': 'account',
  'subject_user_id': '11111111-1111-4111-8111-111111111111',
  'workspace_id': '22222222-2222-4222-8222-222222222222',
  'requested_by': '33333333-3333-4333-8333-333333333333',
  'request_source': 'platform_admin',
  'status': 'pending',
  'reason': 'Verified subject request #42',
  'cooling_off_until': '2999-01-01T00:00:00Z',
  'legal_hold': {'payments_preserved_anonymized': 2, 'orders_preserved': 0},
  'result': null,
  'last_error': null,
  'executed_by': null,
  'executed_at': null,
  'cancelled_at': null,
  'created_at': '2026-12-31T00:00:00Z',
};

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: keys.isEmpty ? 'customer' : 'staff',
  roleName: 'Test',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

FakeOperationsRepository _fake() {
  final fake = FakeOperationsRepository();
  fake.erasureRequests = const [AdminErasureRequest(_pendingRow)];
  fake.deadLetterSummary = const DeadLetterSummary({
    'outbox_dead': 3,
    'outbox_oldest_dead_at': '2026-12-30T00:00:00Z',
    'bi_report_runs_failed_7d': 0,
    'analysis_jobs_failed': 5,
    'unavailable_sources': ['bi_report_runs'],
  });
  return fake;
}

Widget _harness(FakeOperationsRepository fake, List<String> keys) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: const Scaffold(body: OperationsPage()),
    ),
  );
}

void main() {
  group('payload contract', () {
    test('list + dead-letter GET exact paths and parse', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {
          'items': [_pendingRow],
        };
      final repo = _repo(adapter);
      final list = await repo.adminErasureRequests();
      expect(list.valueOrNull!.single.status, 'pending');
      expect(list.valueOrNull!.single.legalHoldCounts, [
        ('payments_preserved_anonymized', 2),
      ]);
      expect(list.valueOrNull!.single.coolingElapsed, isFalse);
      adapter.responseBody = const {
        'outbox_dead': 3,
        'outbox_oldest_dead_at': '2026-12-30T00:00:00Z',
        'bi_report_runs_failed_7d': 0,
        'analysis_jobs_failed': 5,
        'unavailable_sources': ['bi_report_runs'],
      };
      final dead = await repo.deadLetter();
      expect(dead.valueOrNull!.outboxDead, 3);
      expect(dead.valueOrNull!.biUnavailable, isTrue);
      expect(adapter.calls.map((c) => '${c.$1} ${c.$2}'), [
        'GET https://api.example.test/api/v1/admin/erasure-requests',
        'GET https://api.example.test/api/v1/admin/dead-letter',
      ]);
    });

    test('create/execute/reject POST exact paths and bodies', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {'request': _pendingRow};
      final repo = _repo(adapter);
      await repo.createAdminErasureRequest(
        kind: 'account',
        subjectUserId: '11111111-1111-4111-8111-111111111111',
        confirmation: 'ERASE SUBJECT DATA',
        reason: 'Verified subject request #42',
      );
      adapter.responseBody = {
        'request': {..._pendingRow, 'status': 'executed'},
        'result': {'erased': true},
      };
      final executed = await repo.executeAdminErasureRequest(
        'er-1',
        force: true,
        reason: 'Urgent verified request',
      );
      expect(executed.valueOrNull!.status, 'executed');
      adapter.responseBody = {
        'request': {..._pendingRow, 'status': 'rejected'},
      };
      final rejected = await repo.rejectAdminErasureRequest('er-1');
      expect(rejected.valueOrNull!.status, 'rejected');
      expect(adapter.calls.map((c) => '${c.$1} ${c.$2}'), [
        'POST https://api.example.test/api/v1/admin/erasure-requests',
        'POST https://api.example.test/api/v1/admin/erasure-requests/er-1/execute',
        'POST https://api.example.test/api/v1/admin/erasure-requests/er-1/reject',
      ]);
      expect(adapter.calls[0].$3, {
        'kind': 'account',
        'subject_user_id': '11111111-1111-4111-8111-111111111111',
        'confirmation': 'ERASE SUBJECT DATA',
        'reason': 'Verified subject request #42',
      });
      expect(adapter.calls[1].$3, {
        'force': true,
        'reason': 'Urgent verified request',
      });
    });

    test('server refusal surfaces verbatim with code', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 409
        ..responseBody = const {
          'error': {
            'code': 'conflict',
            'message': 'The cooling-off period has not elapsed yet',
          },
        };
      final result = await _repo(adapter).executeAdminErasureRequest('er-1');
      expect(
        result.failureOrNull!.message,
        'The cooling-off period has not elapsed yet',
      );
    });
  });

  group('widget gating', () {
    testWidgets('no keys: tab absent, zero fetches', (tester) async {
      final fake = _fake();
      await tester.pumpWidget(_harness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('Platform'), findsNothing);
      expect(find.byType(PlatformAdminTab), findsNothing);
      expect(fake.erasureCalls, 0);
      expect(fake.deadLetterCalls, 0);
    });

    testWidgets('usage.view alone: dead-letter only, unavailable not zero', (
      tester,
    ) async {
      final fake = _fake();
      await tester.pumpWidget(_harness(fake, const [Perm.usageView]));
      await tester.pumpAndSettle();
      expect(find.text('Platform'), findsOneWidget);
      expect(fake.deadLetterCalls, 1);
      expect(fake.erasureCalls, 0);
      expect(find.text('Unavailable'), findsOneWidget);
      expect(find.textContaining('unknown, not zero'), findsOneWidget);
      expect(find.text('Erasure requests'), findsNothing);
    });

    testWidgets('erasure key alone: list only, no dead-letter fetch', (
      tester,
    ) async {
      final fake = _fake();
      await tester.pumpWidget(_harness(fake, const [Perm.dataErasureAdmin]));
      await tester.pumpAndSettle();
      expect(fake.erasureCalls, 1);
      expect(fake.deadLetterCalls, 0);
      expect(find.text('Account erasure'), findsOneWidget);
      expect(
        find.textContaining('Verified subject request #42'),
        findsOneWidget,
      );
      expect(find.textContaining('Legal hold'), findsOneWidget);
    });

    testWidgets('create needs exact phrase + reason + subject', (tester) async {
      final fake = _fake();
      await tester.pumpWidget(_harness(fake, const [Perm.dataErasureAdmin]));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('erasure-admin-new')));
      await tester.pumpAndSettle();
      final submit = find.byKey(const Key('erasure-admin-create-submit'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('erasure-admin-subject-field')),
        '11111111-1111-4111-8111-111111111111',
      );
      await tester.enterText(
        find.byKey(const Key('erasure-admin-reason-field')),
        'Verified subject request #42',
      );
      await tester.enterText(
        find.byKey(const Key('erasure-admin-confirmation-field')),
        'ERASE SUBJECT',
      );
      await tester.pump();
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('erasure-admin-confirmation-field')),
        'ERASE SUBJECT DATA',
      );
      await tester.pump();
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(fake.erasureCreates.single['kind'], 'account');
      expect(fake.erasureCreates.single['confirmation'], 'ERASE SUBJECT DATA');
      expect(find.textContaining('Erasure request created'), findsOneWidget);
    });

    testWidgets('execute needs typed ERASE; force needs reason; step-up', (
      tester,
    ) async {
      final fake = _fake()..erasureStepUpOnce = true;
      await tester.pumpWidget(_harness(fake, const [Perm.dataErasureAdmin]));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('erasure-admin-execute-er-1')));
      await tester.pumpAndSettle();
      final submit = find.byKey(const Key('erasure-admin-execute-submit'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.tap(find.byKey(const Key('erasure-admin-force')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('erasure-admin-execute-confirmation-field')),
        'ERASE',
      );
      await tester.pump();
      // Force without reason stays disabled.
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('erasure-admin-force-reason-field')),
        'Urgent verified request',
      );
      await tester.pump();
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Authenticator code'),
        '123456',
      );
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(fake.stepUpCalls, 1);
      expect(fake.erasureExecutes.length, 2);
      expect(fake.erasureExecutes.last, (
        'er-1',
        true,
        'Urgent verified request',
      ));
      expect(find.textContaining('Erasure executed'), findsOneWidget);
    });

    testWidgets('reject needs confirmation dialog', (tester) async {
      final fake = _fake();
      await tester.pumpWidget(_harness(fake, const [Perm.dataErasureAdmin]));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('erasure-admin-reject-er-1')));
      await tester.pumpAndSettle();
      expect(fake.erasureRejects, isEmpty);
      await tester.tap(find.byKey(const Key('erasure-admin-reject-confirm')));
      await tester.pumpAndSettle();
      expect(fake.erasureRejects, ['er-1']);
      expect(find.textContaining('Erasure request rejected'), findsOneWidget);
    });

    testWidgets('empty list is honest', (tester) async {
      final fake = _fake()..erasureRequests = const [];
      await tester.pumpWidget(_harness(fake, const [Perm.dataErasureAdmin]));
      await tester.pumpAndSettle();
      expect(find.text('No erasure requests'), findsOneWidget);
    });
  });
}
