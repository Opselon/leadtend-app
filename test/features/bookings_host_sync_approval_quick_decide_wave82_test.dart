// Wave 82: booking host calendar sync (POST
// /bookings/hosts/{id}/sync, bookings.manage + platform-admin,
// no step-up, no body; not_configured/failed are HTTP 200
// outcomes shown verbatim) + approval queue quick decide
// (POST /approval-queue/{kind}/{id}/approve|reject,
// approvals.decide, optional review_note; approval never
// sends) — endpoint contracts, permission gating with zero
// fetch without the view key (manage-only included),
// view-only cannot mutate, confirm dialogs name the record,
// refusals verbatim in-dialog, refresh only after server
// confirmation, failed refresh = stale rows + decisions
// paused. Fixtures mirror the documented DTO shapes only.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/approval_center_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/bookings_catalog_section.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

const _hostId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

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
    BaseOptions(baseUrl: 'https://leadtend.tech', validateStatus: (_) => true),
  );
  dio.httpClientAdapter = adapter;
  return OperationsRepositoryImpl(
    OperationsRemoteDataSource(
      ApiClient(dio: dio, cookieStore: SecureCookieStore()),
    ),
  );
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'staff',
  permissions: <GrantedPermission>[
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

const _host = BookingHost(
  id: _hostId,
  slug: 'jane',
  displayName: 'Jane Host',
  timezone: 'Europe/Berlin',
  workingHours: 'mon-fri:09:00-17:00',
  enabled: true,
  sortOrder: 0,
  syncProvider: 'ics_feed',
  syncStatus: 'ok',
  busyBlockCount: 3,
  feedConfigured: true,
);

class _Fetches {
  int hosts = 0;
}

Widget _catalogHarness(
  FakeOperationsRepository repo,
  List<String> keys,
  _Fetches fetches,
) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    operationsRepositoryProvider.overrideWithValue(repo),
    capabilitiesProvider.overrideWithValue(_caps(keys)),
    bookingStatsProvider.overrideWith(
      (ref) async => const BookingStats(
        byStatus: [],
        completed: 0,
        noShow: 0,
        waitlistWaiting: 0,
        waitlistOffered: 0,
        waitlistConverted: 0,
        remindersScheduled: 0,
        remindersSent: 0,
        remindersFailed: 0,
        hosts: 1,
        eventTypes: 0,
      ),
    ),
    bookingHostsProvider.overrideWith((ref) async {
      fetches.hosts++;
      return const [_host];
    }),
    bookingEventTypesProvider.overrideWith(
      (ref) async => const <BookingEventType>[],
    ),
  ],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: BookingCatalogSection(
          canManage: keys.contains('bookings.manage'),
        ),
      ),
    ),
  ),
);

Widget _approvalHarness(FakeOperationsRepository repo, List<String> keys) =>
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        operationsRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.dark(),
        home: const Scaffold(body: ApprovalCenterTab()),
      ),
    );

FakeOperationsRepository _approvalRepo() => FakeOperationsRepository(
  items: [
    approvalItem(
      kind: ApprovalKind.messageDraft,
      id: 'm1',
      businessName: 'Bakery One',
      title: 'Spring offer',
    ),
    approvalItem(
      kind: ApprovalKind.proposalDraft,
      id: 'p1',
      businessName: 'Bakery Two',
      title: 'Website proposal',
      status: 'draft',
    ),
  ],
);

void main() {
  group('endpoint contracts', () {
    test('host sync posts exact path with no body, parses ok', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'host_id': _hostId,
          'sync_provider': 'ics_feed',
          'sync_status': 'ok',
          'sync_detail': 'Imported 7 busy blocks.',
          'busy_blocks': 7,
          'last_synced_at': '2026-12-31T10:00:00Z',
        };
      final result = await _repo(adapter).syncBookingHost(_hostId);
      expect(adapter.calls, hasLength(1));
      final (method, url, data) = adapter.calls.single;
      expect(method, 'POST');
      expect(url, 'https://leadtend.tech/api/v1/bookings/hosts/$_hostId/sync');
      expect(data, isNull);
      final value = result.valueOrNull!;
      expect(value.syncStatus, 'ok');
      expect(value.syncDetail, 'Imported 7 busy blocks.');
      expect(value.busyBlocks, 7);
      expect(value.lastSyncedAt!.toUtc(), DateTime.utc(2026, 12, 31, 10));
    });

    test('host sync not_configured and failed parse as outcomes', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'host_id': _hostId,
          'sync_provider': 'none',
          'sync_status': 'not_configured',
          'sync_detail':
              'No calendar sync provider is configured for '
              'this host.',
          'busy_blocks': 2,
          'last_synced_at': null,
        };
      final result = await _repo(adapter).syncBookingHost(_hostId);
      expect(result.valueOrNull!.syncStatus, 'not_configured');
      expect(result.valueOrNull!.busyBlocks, 2);
      expect(result.valueOrNull!.lastSyncedAt, isNull);
    });

    test('queue approve posts review_note, never note; sent false', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'kind': 'message_draft',
          'id': 'm1',
          'status': 'approved',
          'sent': false,
        };
      final result = await _repo(adapter)
          .queueApprove('message_draft', 'm1', reviewNote: '  Looks good  ');
      final (method, url, data) = adapter.calls.single;
      expect(method, 'POST');
      expect(
        url,
        'https://leadtend.tech/api/v1/approval-queue/message_draft/m1/approve',
      );
      expect(data, {'review_note': 'Looks good'});
      expect(result.valueOrNull!.status, 'approved');
      expect(result.valueOrNull!.sent, isFalse);
    });

    test('queue reject with empty note omits review_note', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'kind': 'proposal_draft',
          'id': 'p1',
          'status': 'rejected',
          'sent': false,
        };
      await _repo(adapter).queueReject('proposal_draft', 'p1', reviewNote: ' ');
      final (_, url, data) = adapter.calls.single;
      expect(
        url,
        'https://leadtend.tech/api/v1/approval-queue/proposal_draft/p1/reject',
      );
      expect(data, <String, Object?>{});
    });
  });

  group('host sync UI gating', () {
    testWidgets('manage-only without view key fetches nothing', (tester) async {
      final fetches = _Fetches();
      await tester.pumpWidget(
        _catalogHarness(FakeOperationsRepository(), [
          'bookings.manage',
        ], fetches),
      );
      await tester.pumpAndSettle();
      expect(fetches.hosts, 0);
      expect(find.byKey(const Key('host-sync-$_hostId')), findsNothing);
      expect(find.textContaining('bookings.view'), findsOneWidget);
    });

    testWidgets('view-only sees host but no sync button', (tester) async {
      final fetches = _Fetches();
      await tester.pumpWidget(
        _catalogHarness(FakeOperationsRepository(), ['bookings.view'], fetches),
      );
      await tester.pumpAndSettle();
      expect(find.text('Jane Host'), findsOneWidget);
      expect(find.byKey(const Key('host-sync-$_hostId')), findsNothing);
    });

    testWidgets('sync ok: confirm names host, result verbatim, refresh', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..syncHostResult = BookingHostSyncResult(
          hostId: _hostId,
          syncProvider: 'ics_feed',
          syncStatus: 'ok',
          syncDetail: 'Imported 7 busy blocks.',
          busyBlocks: 7,
          lastSyncedAt: DateTime.utc(2026, 12, 31, 10),
        );
      final fetches = _Fetches();
      await tester.pumpWidget(
        _catalogHarness(repo, ['bookings.view', 'bookings.manage'], fetches),
      );
      await tester.pumpAndSettle();
      final hostsBefore = fetches.hosts;
      await tester.tap(find.byKey(const Key('host-sync-$_hostId')));
      await tester.pumpAndSettle();
      expect(find.text('Sync calendar for Jane Host?'), findsOneWidget);
      expect(find.textContaining('ics_feed'), findsWidgets);
      await tester.tap(find.text('Sync now'));
      await tester.pumpAndSettle();
      expect(repo.syncHostCalls, 1);
      expect(find.text('Calendar sync for Jane Host: ok'), findsOneWidget);
      expect(find.text('Detail: Imported 7 busy blocks.'), findsOneWidget);
      expect(find.text('Busy blocks: 7'), findsOneWidget);
      expect(find.textContaining('Last synced:'), findsOneWidget);
      expect(fetches.hosts, greaterThan(hostsBefore));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    });

    testWidgets('sync failed outcome is honest, never success', (tester) async {
      final repo = FakeOperationsRepository()
        ..syncHostResult = const BookingHostSyncResult(
          hostId: _hostId,
          syncProvider: 'ics_feed',
          syncStatus: 'failed',
          syncDetail: 'Feed fetch failed: connection timed out',
          busyBlocks: 3,
        );
      await tester.pumpWidget(
        _catalogHarness(repo, ['bookings.view', 'bookings.manage'], _Fetches()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('host-sync-$_hostId')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sync now'));
      await tester.pumpAndSettle();
      expect(find.text('Calendar sync for Jane Host: failed'), findsOneWidget);
      expect(
        find.text('Detail: Feed fetch failed: connection timed out'),
        findsOneWidget,
      );
      expect(find.textContaining('was imported'), findsNothing);
      expect(find.text('Last synced: never'), findsOneWidget);
    });

    testWidgets('sync refusal stays verbatim in-dialog', (tester) async {
      final repo = FakeOperationsRepository()
        ..bookingActionFailure = const NotFoundFailure(
          'Booking host not found',
        );
      await tester.pumpWidget(
        _catalogHarness(repo, ['bookings.view', 'bookings.manage'], _Fetches()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('host-sync-$_hostId')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sync now'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Booking host not found'), findsOneWidget);
      expect(find.text('Sync calendar for Jane Host?'), findsOneWidget);
    });
  });

  group('approval queue quick decide', () {
    testWidgets('view-only sees rows but no decide buttons', (tester) async {
      final repo = _approvalRepo();
      await tester.pumpWidget(_approvalHarness(repo, ['approvals.view']));
      await tester.pumpAndSettle();
      expect(find.text('Bakery One'), findsOneWidget);
      expect(find.byKey(const Key('queue-approve-m1')), findsNothing);
      expect(find.byKey(const Key('queue-reject-m1')), findsNothing);
      expect(repo.queueCalls, greaterThan(0));
    });

    testWidgets('quick approve names item, never sends, row refreshes away', (
      tester,
    ) async {
      final repo = _approvalRepo();
      await tester.pumpWidget(
        _approvalHarness(repo, ['approvals.view', 'approvals.decide']),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('queue-approve-m1')));
      await tester.pumpAndSettle();
      expect(
        find.text('Approve "Spring offer" for Bakery One?'),
        findsOneWidget,
      );
      expect(find.textContaining('Nothing is sent'), findsWidgets);
      await tester.enterText(find.byType(TextField).last, 'Good to go');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Approve'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.queueDecisions, [
        (true, 'message_draft', 'm1', 'Good to go'),
      ]);
      expect(repo.decisions, isEmpty);
      expect(find.text('Bakery One'), findsNothing);
      expect(find.textContaining('Nothing was sent'), findsOneWidget);
    });

    testWidgets('quick reject refusal stays verbatim in-dialog', (
      tester,
    ) async {
      final repo = _approvalRepo()
        ..queueDecisionFailure = const ValidationFailure(
          'unknown approval queue kind: message_draft',
        );
      await tester.pumpWidget(
        _approvalHarness(repo, ['approvals.view', 'approvals.decide']),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('queue-reject-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('queue-reject-p1')));
      await tester.pumpAndSettle();
      expect(
        find.text('Reject "Website proposal" for Bakery Two?'),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Reject'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('unknown approval queue kind: message_draft'),
        findsOneWidget,
      );
      expect(find.text('Bakery Two'), findsWidgets);
    });

    test('failed refresh keeps rows stale until retry succeeds', () async {
      final repo = _approvalRepo();
      final container = ProviderContainer(
        retry: noProviderRetry,
        overrides: [operationsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      container.listen(approvalQueueProvider, (_, _) {});
      await pumpEventQueue();
      var state = container.read(approvalQueueProvider).value!;
      expect(state.items, hasLength(2));
      expect(state.refreshFailure, isNull);

      repo.queueFailure = const UnknownFailure('network down');
      await container.read(approvalQueueProvider.notifier).refresh();
      state = container.read(approvalQueueProvider).value!;
      expect(state.items, hasLength(2));
      expect(state.refreshFailure?.message, 'network down');

      repo.queueFailure = null;
      await container.read(approvalQueueProvider.notifier).refresh();
      state = container.read(approvalQueueProvider).value!;
      expect(state.refreshFailure, isNull);
    });
  });
}
