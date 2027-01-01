//: booking administration (6 backend operations:
// settings GET/PUT, confirm, decline, cancel, reschedule).
// Payload-contract tests capture the exact method/path/body
// the real repository emits; widget tests prove the tab
// fetches nothing without bookings.view, write actions
// render only with bookings.manage and only for legal
// server transitions, availability is fetched only when
// the reschedule dialog opens, and server errors are
// verbatim.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/bookings_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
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

const _settingsJson = <String, Object?>{
  'configured': true,
  'enabled': true,
  'timezone': 'Europe/Berlin',
  'working_hours': 'mon-fri:09:00-17:00',
  'slot_minutes': 30,
  'buffer_minutes': 10,
  'lead_time_hours': 24,
  'horizon_days': 30,
  'hold_minutes': 15,
  'effective_source': 'admin',
};

const _bookingJson = <String, Object?>{
  'id': 'bk-1',
  'status': 'pending',
  'slot_start': '2026-12-30T09:00:00Z',
  'slot_end': '2026-12-30T09:30:00Z',
  'timezone': 'Europe/Berlin',
  'name': 'Example Visitor',
  'company': 'Example Co',
  'email': 'visitor@example.test',
  'service': 'Discovery call',
  'message': null,
  'email_notification_status': 'sent',
  'admin_email_status': 'not_configured',
  'created_at': '2026-12-28T10:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
};

Booking _booking(String id, String status) =>
    Booking(JsonRecord({..._bookingJson, 'id': id, 'status': status}));

final class _FakeBookingsRepository extends Fake implements BookingsRepository {
  int availabilityCalls = 0;
  BookingAvailability availabilityValue = const BookingAvailability(
    configured: true,
    timezone: 'Europe/Berlin',
    slots: [],
  );

  @override
  Future<Result<BookingHold>> holdSlot(
    DateTime slotStart, {
    String? hostSlug,
    String? eventTypeSlug,
  }) async => const Err(NotFoundFailure('not used'));
  @override
  Future<Result<Booking>> requestBooking(
    String holdToken,
    GuestBookingDetails details,
  ) async => const Err(NotFoundFailure('not used'));
  @override
  Future<Result<GuestWaitlistEntry>> joinWaitlist(
    GuestBookingDetails details, {
    String? hostSlug,
    String? eventTypeSlug,
    DateTime? desiredStart,
  }) async => const Err(NotFoundFailure('not used'));
  @override
  Future<Result<BookingAvailability>> availability() async {
    availabilityCalls++;
    return Ok(availabilityValue);
  }

  @override
  Future<Result<Cached<Page<Booking>>>> myBookings({
    int limit = 100,
    int offset = 0,
  }) async => throw UnimplementedError();

  @override
  Future<Result<Booking>> cancel(String id, {String? reason}) async =>
      throw UnimplementedError();

  @override
  Future<Result<Booking>> reschedule(String id, DateTime slotStart) async =>
      throw UnimplementedError();

  @override
  Future<Result<BookingCalendarFile>> calendarFile(String id) async =>
      throw UnimplementedError();
}

Widget _harness(
  FakeOperationsRepository repo, {
  required List<String> permissions,
  _FakeBookingsRepository? bookingsRepo,
  bool operationsPage = false,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(repo),
      bookingsRepositoryProvider.overrideWithValue(
        bookingsRepo ?? _FakeBookingsRepository(),
      ),
      sessionProvider.overrideWithValue(null),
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
    child: MaterialApp(
      home: Scaffold(
        body: operationsPage
            ? const OperationsPage()
            : const BookingsAdminTab(),
      ),
    ),
  );
}

Finder _dialogField(int index) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
    .at(index);

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('settings GET parses BookingSettingsDto', () async {
      final adapter = _CaptureAdapter()..responseBody = _settingsJson;
      final result = await _repo(adapter).bookingSettings();
      final settings = result.valueOrNull!;
      expect(settings.configured, isTrue);
      expect(settings.timezone, 'Europe/Berlin');
      expect(settings.effectiveSource, 'admin');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/bookings/settings',
      );
    });

    test('settings PUT sends exact keys, never effective_source', () async {
      final adapter = _CaptureAdapter()..responseBody = _settingsJson;
      await _repo(adapter).saveBookingSettings(
        const BookingSettings(
          configured: true,
          enabled: false,
          timezone: 'Europe/Berlin',
          workingHours: 'mon-fri:09:00-17:00',
          slotMinutes: 45,
          bufferMinutes: 5,
          leadTimeHours: 12,
          horizonDays: 14,
          holdMinutes: 10,
          effectiveSource: 'env',
        ),
      );
      final call = adapter.calls.single;
      expect(call.$1, 'PUT');
      expect(call.$3, {
        'configured': true,
        'enabled': false,
        'timezone': 'Europe/Berlin',
        'working_hours': 'mon-fri:09:00-17:00',
        'slot_minutes': 45,
        'buffer_minutes': 5,
        'lead_time_hours': 12,
        'horizon_days': 14,
        'hold_minutes': 10,
      });
    });

    test('unconfigured PUT nulls timezone and working hours', () async {
      final adapter = _CaptureAdapter()..responseBody = _settingsJson;
      await _repo(adapter).saveBookingSettings(
        const BookingSettings(
          configured: false,
          enabled: true,
          timezone: 'Europe/Berlin',
          workingHours: 'mon-fri:09:00-17:00',
          slotMinutes: 30,
          bufferMinutes: 0,
          leadTimeHours: 24,
          horizonDays: 30,
          holdMinutes: 15,
        ),
      );
      final body = adapter.calls.single.$3! as Map;
      expect(body['configured'], isFalse);
      expect(body['timezone'], isNull);
      expect(body['working_hours'], isNull);
    });

    test('confirm and decline POST with no body', () async {
      final adapter = _CaptureAdapter()..responseBody = _bookingJson;
      final repo = _repo(adapter);
      await repo.confirmBooking('bk-1');
      await repo.declineBooking('bk-1');
      expect(adapter.calls[0].$1, 'POST');
      expect(
        adapter.calls[0].$2,
        'https://api.example.test/api/v1/bookings/bk-1/confirm',
      );
      expect(adapter.calls[0].$3, isNull);
      expect(
        adapter.calls[1].$2,
        'https://api.example.test/api/v1/bookings/bk-1/decline',
      );
      expect(adapter.calls[1].$3, isNull);
    });

    test('cancel trims reason, empty becomes null', () async {
      final adapter = _CaptureAdapter()..responseBody = _bookingJson;
      final repo = _repo(adapter);
      await repo.cancelAdminBooking('bk-1', reason: '  No longer needed  ');
      await repo.cancelAdminBooking('bk-1', reason: '   ');
      expect(adapter.calls[0].$3, {'reason': 'No longer needed'});
      expect(adapter.calls[1].$3, {'reason': null});
    });

    test('reschedule sends slot_start as UTC ISO', () async {
      final adapter = _CaptureAdapter()..responseBody = _bookingJson;
      await _repo(adapter)
          .rescheduleAdminBooking('bk-1', DateTime.utc(2026, 12, 31, 10));
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/bookings/bk-1/reschedule',
      );
      expect(adapter.calls.single.$3, {
        'slot_start': '2026-12-31T10:00:00.000Z',
      });
    });

    test('validate mirrors server ranges only when configured', () {
      const base = BookingSettings(
        configured: true,
        enabled: true,
        timezone: 'Europe/Berlin',
        workingHours: 'mon-fri:09:00-17:00',
        slotMinutes: 30,
        bufferMinutes: 0,
        leadTimeHours: 24,
        horizonDays: 30,
        holdMinutes: 15,
      );
      expect(base.validate(), isNull);
      expect(
        const BookingSettings(
          configured: true,
          enabled: true,
          timezone: 'Europe/Berlin',
          workingHours: 'mon-fri:09:00-17:00',
          slotMinutes: 10,
          bufferMinutes: 0,
          leadTimeHours: 24,
          horizonDays: 30,
          holdMinutes: 15,
        ).validate(),
        'slot_minutes must be between 15 and 240',
      );
      expect(
        const BookingSettings(
          configured: false,
          enabled: true,
          slotMinutes: 10,
          bufferMinutes: 0,
          leadTimeHours: 24,
          horizonDays: 30,
          holdMinutes: 15,
        ).validate(),
        isNull,
      );
    });
  });

  group('widget gating and flows', () {
    testWidgets('without bookings.view the tab is absent, zero fetches', (
      tester,
    ) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.bookingsManage],
          operationsPage: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bookings'), findsNothing);
      expect(repo.adminBookingsCalls, 0);
      expect(repo.bookingSettingsCalls, 0);
    });

    testWidgets('view-only: fetches list+settings, no write actions', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..bookingItems = [_booking('bk-1', 'pending')];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.bookingsView]),
      );
      await tester.pumpAndSettle();
      expect(repo.adminBookingsCalls, 1);
      expect(repo.bookingSettingsCalls, 1);
      expect(find.text('Example Visitor'), findsOneWidget);
      expect(find.text('Confirm'), findsNothing);
      expect(find.text('Edit availability'), findsNothing);
      expect(find.textContaining('Not configured'), findsWidgets);
    });

    testWidgets('manage: actions only for legal transitions', (tester) async {
      final repo = FakeOperationsRepository()
        ..bookingItems = [
          _booking('bk-1', 'pending'),
          _booking('bk-2', 'confirmed'),
          _booking('bk-3', 'cancelled'),
        ];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.bookingsView, Perm.bookingsManage],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirm'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      // Pending + confirmed can reschedule/cancel; cancelled cannot.
      expect(find.text('Reschedule'), findsNWidgets(2));
      expect(find.text('Cancel'), findsNWidgets(2));
      expect(find.text('Edit availability'), findsOneWidget);
    });

    testWidgets('confirm flow refreshes only after confirmation', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..bookingItems = [_booking('bk-1', 'pending')];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.bookingsView, Perm.bookingsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(repo.bookingTransitions, isEmpty);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Confirm'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.bookingTransitions, ['confirmed:bk-1']);
      expect(find.text('Booking confirmed.'), findsOneWidget);
    });

    testWidgets('server error is verbatim and dialog stays open', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..bookingItems = [_booking('bk-1', 'pending')]
        ..bookingActionFailure = const ValidationFailure(
          'A pending booking cannot become confirmed.',
        );
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.bookingsView, Perm.bookingsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Confirm'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('A pending booking cannot become confirmed.'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('cancel sends the typed reason', (tester) async {
      final repo = FakeOperationsRepository()
        ..bookingItems = [_booking('bk-1', 'confirmed')];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.bookingsView, Perm.bookingsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.enterText(_dialogField(0), 'Team unavailable');
      await tester.tap(find.text('Cancel booking').last);
      await tester.pumpAndSettle();
      expect(repo.bookingCancels, [('bk-1', 'Team unavailable')]);
    });

    testWidgets('reschedule fetches availability only on dialog open', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..bookingItems = [_booking('bk-1', 'confirmed')];
      final bookingsRepo = _FakeBookingsRepository()
        ..availabilityValue = BookingAvailability(
          configured: true,
          timezone: 'Europe/Berlin',
          slots: [
            (
              startsAt: DateTime.utc(2026, 12, 31, 10),
              endsAt: DateTime.utc(2026, 12, 31, 10, 30),
            ),
          ],
        );
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.bookingsView, Perm.bookingsManage],
          bookingsRepo: bookingsRepo,
        ),
      );
      await tester.pumpAndSettle();
      expect(bookingsRepo.availabilityCalls, 0);
      await tester.ensureVisible(find.text('Reschedule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reschedule'));
      await tester.pumpAndSettle();
      expect(bookingsRepo.availabilityCalls, 1);
      expect(find.byType(RadioListTile<DateTime>), findsOneWidget);
      await tester.tap(find.byType(RadioListTile<DateTime>));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Reschedule'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.bookingReschedules, [
        ('bk-1', DateTime.utc(2026, 12, 31, 10)),
      ]);
    });

    testWidgets('settings edit saves through the repository', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.bookingsView, Perm.bookingsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit availability'));
      await tester.pumpAndSettle();
      // Turn Configured on, then fill timezone + working hours.
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      await tester.enterText(_dialogField(0), 'Europe/Berlin');
      await tester.enterText(_dialogField(1), 'mon-fri:09:00-17:00');
      await tester.tap(find.text('Save settings'));
      await tester.pumpAndSettle();
      expect(repo.savedBookingSettings, hasLength(1));
      final saved = repo.savedBookingSettings.single;
      expect(saved.configured, isTrue);
      expect(saved.timezone, 'Europe/Berlin');
      expect(saved.workingHours, 'mon-fri:09:00-17:00');
      expect(saved.slotMinutes, 30);
    });

    testWidgets('settings validation blocks an out-of-range slot', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..bookingSettingsValue = const BookingSettings(
          configured: true,
          enabled: true,
          timezone: 'Europe/Berlin',
          workingHours: 'mon-fri:09:00-17:00',
          slotMinutes: 30,
          bufferMinutes: 0,
          leadTimeHours: 24,
          horizonDays: 30,
          holdMinutes: 15,
          effectiveSource: 'admin',
        );
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.bookingsView, Perm.bookingsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit availability'));
      await tester.pumpAndSettle();
      await tester.enterText(_dialogField(2), '10');
      await tester.tap(find.text('Save settings'));
      await tester.pumpAndSettle();
      expect(find.text('slot_minutes must be between 15 and 240'), findsOne);
      expect(repo.savedBookingSettings, isEmpty);
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });
}
