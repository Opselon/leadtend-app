// Wave 56: bookings depth (13 ops: stats, hosts GET/POST/PUT,
// event-types GET/POST/PUT, busy-blocks GET/POST/DELETE, waitlist
// GET, complete, no-show). Payload tests capture the exact
// method/path/body the real repository emits, verified against
// backend booking_catalog.rs + booking_waitlist.rs +
// booking_admin.rs + rbac_guard.rs (reads bookings.view + platform
// workspace; catalog writes bookings.manage + platform-admin;
// complete/no-show bookings.manage, confirmed only; flat responses,
// bare arrays for hosts/event-types/busy-blocks). Widget tests
// prove segment-lazy fetching and permission gating with counts.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/bookings_admin_tab.dart';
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
      statusCode == 204 ? '' : jsonEncode(responseBody),
      statusCode,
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

const _hostJson = <String, Object?>{
  'id': 'host-1',
  'slug': 'jane-doe',
  'display_name': 'Jane Doe',
  'email': 'jane@example.test',
  'timezone': 'Europe/Berlin',
  'working_hours': 'mon-fri:09:00-17:00',
  'enabled': true,
  'sort_order': 1,
  'sync_provider': 'caldav',
  'sync_status': 'ok',
  'sync_detail': null,
  'sync_url_configured': true,
  'caldav_username': 'jane',
  'caldav_password_configured': true,
  'last_sync_attempt_at': '2026-12-29T10:00:00Z',
  'last_synced_at': '2026-12-29T10:00:00Z',
  'feed_configured': false,
  'busy_block_count': 2,
  'created_at': '2026-12-20T10:00:00Z',
  'updated_at': '2026-12-29T10:00:00Z',
};

const _eventTypeJson = <String, Object?>{
  'id': 'et-1',
  'host_id': 'host-1',
  'slug': 'intro-call',
  'name': 'Intro call',
  'description': null,
  'location': 'Video call',
  'duration_minutes': 30,
  'buffer_minutes': 10,
  'lead_time_hours': null,
  'horizon_days': null,
  'hold_minutes': null,
  'reminder_offsets_minutes': [1440, 60],
  'enabled': true,
  'sort_order': 0,
  'created_at': '2026-12-20T10:00:00Z',
  'updated_at': '2026-12-29T10:00:00Z',
};

Booking _booking(String id, String status) => Booking(
  JsonRecord({
    'id': id,
    'status': status,
    'slot_start': '2026-12-30T09:00:00Z',
    'slot_end': '2026-12-30T09:30:00Z',
    'timezone': 'Europe/Berlin',
    'name': 'Example Visitor',
    'email': 'visitor@example.test',
    'email_notification_status': 'sent',
    'admin_email_status': 'not_configured',
  }),
);

Widget _harness(FakeOperationsRepository repo, List<String> permissions) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(repo),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            for (final key in permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: const MaterialApp(home: Scaffold(body: BookingsAdminTab())),
  );
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('complete and no-show POST with no body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {'id': 'bk-1', 'status': 'completed'};
      final repo = _repo(adapter);
      await repo.completeBooking('bk-1');
      await repo.noShowBooking('bk-1');
      expect(adapter.calls[0].$1, 'POST');
      expect(
        adapter.calls[0].$2,
        'https://api.example.test/api/v1/bookings/bk-1/complete',
      );
      expect(adapter.calls[0].$3, isNull);
      expect(
        adapter.calls[1].$2,
        'https://api.example.test/api/v1/bookings/bk-1/no-show',
      );
      expect(adapter.calls[1].$3, isNull);
    });

    test('stats parses flat object, null no-show rate stays null', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'by_status': [
            {'status': 'confirmed', 'count': 3},
          ],
          'completed': 0,
          'no_show': 0,
          'no_show_rate': null,
          'waitlist_waiting': 2,
          'waitlist_offered': 1,
          'waitlist_converted': 4,
          'reminders_scheduled': 3,
          'reminders_sent': 5,
          'reminders_failed': 1,
          'hosts': 1,
          'event_types': 2,
        };
      final stats = (await _repo(adapter).bookingStats()).valueOrNull!;
      expect(stats.byStatus.single.status, 'confirmed');
      expect(stats.byStatus.single.count, 3);
      expect(stats.noShowRate, isNull);
      expect(stats.waitlistWaiting, 2);
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/bookings/stats',
      );
    });

    test('hosts bare array parses; update preserves sync, sends no '
        'credentials', () async {
      final adapter = _CaptureAdapter()..responseBody = [_hostJson];
      final repo = _repo(adapter);
      final hosts = (await repo.bookingHosts()).valueOrNull!;
      expect(hosts.single.displayName, 'Jane Doe');
      expect(hosts.single.syncProvider, 'caldav');
      expect(hosts.single.busyBlockCount, 2);

      adapter.responseBody = _hostJson;
      await repo.updateBookingHost(hosts.single);
      final call = adapter.calls.last;
      expect(call.$1, 'PUT');
      expect(call.$2, 'https://api.example.test/api/v1/bookings/hosts/host-1');
      final body = call.$3! as Map;
      expect(body['sync_provider'], 'caldav');
      expect(body['caldav_username'], 'jane');
      expect(body.containsKey('sync_url'), isFalse);
      expect(body.containsKey('caldav_password'), isFalse);
    });

    test('event types bare array + create payload exact keys', () async {
      final adapter = _CaptureAdapter()..responseBody = [_eventTypeJson];
      final repo = _repo(adapter);
      final types = (await repo.bookingEventTypes()).valueOrNull!;
      expect(types.single.reminderOffsetsMinutes, [1440, 60]);
      expect(types.single.leadTimeHours, isNull);

      adapter.responseBody = _eventTypeJson;
      adapter.statusCode = 201;
      await repo.createBookingEventType(types.single);
      final call = adapter.calls.last;
      expect(call.$1, 'POST');
      expect(call.$2, 'https://api.example.test/api/v1/bookings/event-types');
      expect(call.$3, {
        'host_id': 'host-1',
        'slug': 'intro-call',
        'name': 'Intro call',
        'description': null,
        'location': 'Video call',
        'duration_minutes': 30,
        'buffer_minutes': 10,
        'lead_time_hours': null,
        'horizon_days': null,
        'hold_minutes': null,
        'reminder_offsets_minutes': [1440, 60],
        'enabled': true,
        'sort_order': 0,
      });
    });

    test('busy blocks list/create/delete paths and body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = [
          {
            'id': 'bb-1',
            'host_id': 'host-1',
            'starts_at': '2026-12-31T08:00:00Z',
            'ends_at': '2026-12-31T16:00:00Z',
            'source': 'manual',
            'summary': 'Holiday',
            'created_at': '2026-12-29T10:00:00Z',
          },
        ];
      final repo = _repo(adapter);
      final blocks = (await repo.bookingBusyBlocks('host-1')).valueOrNull!;
      expect(blocks.single.isManual, isTrue);
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/bookings/hosts/host-1/busy-blocks',
      );

      adapter.responseBody = {
        'id': 'bb-2',
        'host_id': 'host-1',
        'starts_at': '2027-01-01T08:00:00Z',
        'ends_at': '2027-01-01T16:00:00Z',
        'source': 'manual',
        'summary': null,
        'created_at': '2026-12-29T10:00:00Z',
      };
      adapter.statusCode = 201;
      await repo.createBookingBusyBlock(
        'host-1',
        startsAt: DateTime.utc(2027),
        endsAt: DateTime.utc(2027, 1, 1, 16),
      );
      expect(adapter.calls.last.$1, 'POST');
      expect(adapter.calls.last.$3, {
        'starts_at': '2027-01-01T00:00:00.000Z',
        'ends_at': '2027-01-01T16:00:00.000Z',
        'summary': null,
      });

      adapter.statusCode = 204;
      final deleted = await repo.deleteBookingBusyBlock('host-1', 'bb-1');
      expect(deleted.failureOrNull, isNull);
      expect(adapter.calls.last.$1, 'DELETE');
      expect(
        adapter.calls.last.$2,
        'https://api.example.test/api/v1/bookings/hosts/host-1/busy-blocks/bb-1',
      );
    });

    test('waitlist query + page parse', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [
            {
              'id': 'wl-1',
              'status': 'waiting',
              'host_slug': 'jane-doe',
              'host_name': 'Jane Doe',
              'event_type_slug': 'intro-call',
              'event_type_name': 'Intro call',
              'desired_start': null,
              'name': 'Waiting Visitor',
              'email': 'waiting@example.test',
              'position': 1,
              'offered_slot_start': null,
              'offered_slot_end': null,
              'offer_expires_at': null,
              'converted_booking_id': null,
              'created_at': '2026-12-29T10:00:00Z',
            },
          ],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final page = (await _repo(adapter).bookingWaitlist(status: 'waiting'))
          .valueOrNull!;
      expect(page.items.single.position, 1);
      expect(page.total, 1);
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/bookings/waitlist'
        '?status=waiting&limit=50&offset=0',
      );
    });
  });

  group('widget gating and flows', () {
    testWidgets('catalog/waitlist fetch lazily per segment, view-only '
        'has no write actions', (tester) async {
      final repo = FakeOperationsRepository()
        ..bookingItems = [_booking('bk-1', 'confirmed')];
      await tester.pumpWidget(_harness(repo, const [Perm.bookingsView]));
      await tester.pumpAndSettle();
      expect(repo.bookingStatsCalls, 0);
      expect(repo.bookingHostsCalls, 0);
      expect(repo.bookingWaitlistCalls, 0);
      expect(find.text('Mark completed'), findsNothing);
      expect(find.text('Mark no-show'), findsNothing);

      await tester.tap(find.text('Catalog'));
      await tester.pumpAndSettle();
      expect(repo.bookingStatsCalls, 1);
      expect(repo.bookingHostsCalls, 1);
      expect(repo.bookingEventTypesCalls, 1);
      expect(repo.bookingWaitlistCalls, 0);
      expect(find.text('Add host'), findsNothing);
      expect(find.text('Add event type'), findsNothing);
      expect(find.text('No booking hosts'), findsOneWidget);
      expect(
        find.textContaining('No-show rate not reported yet'),
        findsOneWidget,
      );

      await tester.tap(find.text('Waitlist'));
      await tester.pumpAndSettle();
      expect(repo.bookingWaitlistCalls, 1);
      expect(find.text('No waitlist entries'), findsOneWidget);
    });

    testWidgets('manage: attendance marking confirmed booking', (tester) async {
      final repo = FakeOperationsRepository()
        ..bookingItems = [_booking('bk-1', 'confirmed')];
      await tester.pumpWidget(
        _harness(repo, const [Perm.bookingsView, Perm.bookingsManage]),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Mark completed').first,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark completed').first);
      await tester.pumpAndSettle();
      expect(find.text('Mark completed'), findsWidgets);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Mark completed'),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(repo.bookingTransitions, ['completed:bk-1']);
    });

    testWidgets('manage: catalog shows hosts/event types and add actions', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..bookingHostItems = [
          const BookingHost(
            id: 'host-1',
            slug: 'jane-doe',
            displayName: 'Jane Doe',
            timezone: 'Europe/Berlin',
            workingHours: 'mon-fri:09:00-17:00',
            enabled: true,
            sortOrder: 0,
            syncProvider: 'none',
            syncStatus: 'not_configured',
            busyBlockCount: 0,
          ),
        ]
        ..bookingEventTypeItems = [
          const BookingEventType(
            id: 'et-1',
            hostId: 'host-1',
            slug: 'intro-call',
            name: 'Intro call',
            durationMinutes: 30,
            enabled: true,
            sortOrder: 0,
          ),
        ]
        ..bookingWaitlistItems = [
          const BookingWaitlistEntry(
            id: 'wl-1',
            status: 'waiting',
            name: 'Waiting Visitor',
            email: 'waiting@example.test',
            position: 1,
          ),
        ];
      await tester.pumpWidget(
        _harness(repo, const [Perm.bookingsView, Perm.bookingsManage]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catalog'));
      await tester.pumpAndSettle();
      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.text('Add host'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Intro call'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Intro call'), findsOneWidget);

      await tester.tap(find.text('Waitlist'));
      await tester.pumpAndSettle();
      expect(find.text('Waiting Visitor'), findsOneWidget);
      expect(find.text('Queue position 1'), findsOneWidget);
    });

    testWidgets('review P2: editing preserves explicit reminders-off', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..bookingHostItems = [
          const BookingHost(
            id: 'host-1',
            slug: 'jane-doe',
            displayName: 'Jane Doe',
            timezone: 'Europe/Berlin',
            workingHours: 'mon-fri:09:00-17:00',
            enabled: true,
            sortOrder: 0,
            syncProvider: 'none',
            syncStatus: 'not_configured',
            busyBlockCount: 0,
          ),
        ]
        ..bookingEventTypeItems = [
          const BookingEventType(
            id: 'et-1',
            hostId: 'host-1',
            slug: 'intro-call',
            name: 'Intro call',
            durationMinutes: 30,
            reminderOffsetsMinutes: [],
            enabled: true,
            sortOrder: 0,
          ),
        ];
      await tester.pumpWidget(
        _harness(repo, const [Perm.bookingsView, Perm.bookingsManage]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catalog'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Edit event type'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Edit event type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit event type'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      // The reminders field is prefilled 'off', not blank.
      final fieldTexts = tester
          .widgetList<TextField>(find.byType(TextField))
          .map((field) => field.controller?.text)
          .toList();
      expect(fieldTexts, contains('off'));
      await tester.tap(find.text('Save event type'));
      await tester.pumpAndSettle();
      expect(
        repo.savedBookingEventTypes.single.reminderOffsetsMinutes,
        <int>[],
      );
    });

    testWidgets('review P2: superseded waitlist response is discarded', (
      tester,
    ) async {
      final gate = Completer<void>();
      final repo = FakeOperationsRepository()
        ..bookingWaitlistItems = [
          const BookingWaitlistEntry(
            id: 'wl-1',
            status: 'waiting',
            name: 'Waiting Visitor',
            email: 'waiting@example.test',
          ),
          const BookingWaitlistEntry(
            id: 'wl-2',
            status: 'offered',
            name: 'Offered Visitor',
            email: 'offered@example.test',
          ),
        ]
        ..bookingWaitlistGates['waiting'] = gate;
      await tester.pumpWidget(_harness(repo, const [Perm.bookingsView]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Waitlist'));
      await tester.pumpAndSettle();
      // Start a slow 'waiting' request, then switch to 'offered'.
      await tester.tap(find.text('waiting'));
      await tester.pump();
      await tester.tap(find.text('offered'));
      await tester.pumpAndSettle();
      expect(find.text('Offered Visitor'), findsOneWidget);
      // The stale 'waiting' response lands last and must not win.
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Offered Visitor'), findsOneWidget);
      expect(find.text('Waiting Visitor'), findsNothing);
    });
  });
}
