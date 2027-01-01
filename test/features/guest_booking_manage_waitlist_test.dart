// Guest booking self-service with the private manage/waitlist
// link: payload-contract tests capture the exact method/path/
// body the real datasource emits for the eight token operations
// (token percent-encoded in the path, no body on waitlist
// actions, optional cancel reason only when given); widget
// tests prove a pasted link opens the right record, the field
// clears, cancel/reschedule/accept/decline/leave reach the
// repository, an accepted offer stays pending with its fresh
// manage link shown once, refusals show verbatim, and an empty
// paste fetches nothing. Fixtures are labelled test data only.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/bookings/data/datasources/bookings_remote_datasource.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/bookings/presentation/pages/public_booking_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.path, options.data));
    if (options.uri.path.endsWith('/ics')) {
      return ResponseBody.fromBytes(
        utf8.encode('BEGIN:VCALENDAR\r\nEND:VCALENDAR\r\n'),
        200,
        headers: {
          Headers.contentTypeHeader: ['text/calendar'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(const {'id': 'fixture-1', 'status': 'pending'}),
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
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

DateTime get _slotStart => DateTime.now().toUtc().add(const Duration(days: 3));

Booking _booking(String status) => Booking(
  JsonRecord({
    'id': 'booking-1',
    'status': status,
    'slot_start': _slotStart.toIso8601String(),
    'slot_end': _slotStart.add(const Duration(minutes: 30)).toIso8601String(),
    'timezone': 'UTC',
    'host_name': 'Fixture Host',
    'event_type_name': 'Intro call',
    'reschedule_count': 0,
    'max_reschedules': 2,
  }),
);

GuestWaitlistEntry _entry(String status) => GuestWaitlistEntry(
  JsonRecord({
    'id': 'wait-1',
    'status': status,
    'position': status == 'waiting' ? 2 : null,
    'host_name': 'Fixture Host',
    'offered_slot_start': status == 'offered'
        ? _slotStart.toIso8601String()
        : null,
    'offer_expires_at': status == 'offered'
        ? _slotStart.subtract(const Duration(hours: 2)).toIso8601String()
        : null,
  }),
);

final class _Repo extends Fake implements BookingsRepository {
  int managedCalls = 0;
  int waitlistCalls = 0;
  String? lastToken;
  String? cancelReason;
  DateTime? rescheduledTo;
  Failure? openFailure;
  String bookingStatus = 'confirmed';
  String entryStatus = 'offered';

  @override
  Future<Result<BookingAvailability>> availability() async => Ok(
    BookingAvailability(
      configured: true,
      timezone: 'UTC',
      waitlistEnabled: true,
      slots: [
        (
          startsAt: _slotStart.add(const Duration(days: 1)),
          endsAt: _slotStart.add(const Duration(days: 1, minutes: 30)),
        ),
      ],
    ),
  );

  @override
  Future<Result<Booking>> managedBooking(String token) async {
    managedCalls++;
    lastToken = token;
    if (openFailure != null) return Err(openFailure!);
    return Ok(_booking(bookingStatus));
  }

  @override
  Future<Result<Booking>> cancelManagedBooking(
    String token, {
    String? reason,
  }) async {
    lastToken = token;
    cancelReason = reason;
    bookingStatus = 'cancelled';
    return Ok(_booking('cancelled'));
  }

  @override
  Future<Result<Booking>> rescheduleManagedBooking(
    String token,
    DateTime slotStart,
  ) async {
    lastToken = token;
    rescheduledTo = slotStart;
    return Ok(_booking(bookingStatus));
  }

  @override
  Future<Result<GuestWaitlistEntry>> waitlistEntry(String token) async {
    waitlistCalls++;
    lastToken = token;
    if (openFailure != null) return Err(openFailure!);
    return Ok(_entry(entryStatus));
  }

  @override
  Future<Result<Booking>> acceptWaitlistOffer(String token) async {
    lastToken = token;
    return Ok(
      Booking(
        JsonRecord({
          'id': 'booking-2',
          'status': 'pending',
          'slot_start': _slotStart.toIso8601String(),
          'timezone': 'UTC',
          'manage_url': 'https://leadtend.tech/book/manage/fixture-fresh',
        }),
      ),
    );
  }

  @override
  Future<Result<GuestWaitlistEntry>> declineWaitlistOffer(String token) async {
    lastToken = token;
    entryStatus = 'declined';
    return Ok(_entry('declined'));
  }

  @override
  Future<Result<GuestWaitlistEntry>> leaveWaitlist(String token) async {
    lastToken = token;
    entryStatus = 'cancelled';
    return Ok(_entry('cancelled'));
  }
}

Widget _harness(_Repo repo) => ProviderScope(
  overrides: [bookingsRepositoryProvider.overrideWithValue(repo)],
  child: const MaterialApp(home: Scaffold(body: PublicBookingPage())),
);

Future<void> _pasteAndOpen(WidgetTester tester, String link) async {
  await tester.ensureVisible(find.byKey(const Key('guest-manage-link-field')));
  await tester.enterText(
    find.byKey(const Key('guest-manage-link-field')),
    link,
  );
  await tester.ensureVisible(find.byKey(const Key('guest-manage-open-button')));
  await tester.tap(find.byKey(const Key('guest-manage-open-button')));
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('manage GET encodes the token in the path', () async {
      final adapter = _CaptureAdapter();
      await BookingsRemoteDataSource(_api(adapter))
          .managedBooking('tok/en+fixture');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        '/api/v1/public/booking/manage/tok%2Fen%2Bfixture',
      );
    });

    test('manage cancel sends reason only when given', () async {
      final adapter = _CaptureAdapter();
      final source = BookingsRemoteDataSource(_api(adapter));
      await source.cancelManagedBooking('fixture-token', 'Travel');
      await source.cancelManagedBooking('fixture-token', null);
      expect(
        adapter.calls[0].$2,
        '/api/v1/public/booking/manage/fixture-token/cancel',
      );
      expect(adapter.calls[0].$3, {'reason': 'Travel'});
      expect(adapter.calls[1].$3, <String, Object?>{});
    });

    test('manage reschedule sends the new slot start', () async {
      final adapter = _CaptureAdapter();
      await BookingsRemoteDataSource(
        _api(adapter),
      ).rescheduleManagedBooking('fixture-token', DateTime.utc(2027, 2, 3, 9));
      expect(
        adapter.calls.single.$2,
        '/api/v1/public/booking/manage/fixture-token/reschedule',
      );
      expect(adapter.calls.single.$3, {
        'slot_start': '2027-02-03T09:00:00.000Z',
      });
    });

    test('manage ics GET returns calendar bytes', () async {
      final adapter = _CaptureAdapter();
      final result = await BookingsRemoteDataSource(_api(adapter))
          .managedCalendarFile('fixture-token');
      expect(
        adapter.calls.single.$2,
        '/api/v1/public/booking/manage/fixture-token/ics',
      );
      expect(utf8.decode(result.valueOrNull!), contains('VCALENDAR'));
    });

    test('waitlist GET and no-body accept/decline/cancel', () async {
      final adapter = _CaptureAdapter();
      final source = BookingsRemoteDataSource(_api(adapter));
      await source.waitlistEntry('fixture-token');
      await source.acceptWaitlistOffer('fixture-token');
      await source.declineWaitlistOffer('fixture-token');
      await source.leaveWaitlist('fixture-token');
      expect(adapter.calls.map((call) => '${call.$1} ${call.$2}').toList(), [
        'GET /api/v1/public/booking/waitlist/fixture-token',
        'POST /api/v1/public/booking/waitlist/fixture-token/accept',
        'POST /api/v1/public/booking/waitlist/fixture-token/decline',
        'POST /api/v1/public/booking/waitlist/fixture-token/cancel',
      ]);
      for (final call in adapter.calls.skip(1)) {
        expect(call.$3, <String, Object?>{});
      }
    });
  });

  group('guest self-service widget flows', () {
    testWidgets('pasted manage link opens booking and clears field', (
      tester,
    ) async {
      final repo = _Repo();
      await tester.pumpWidget(_harness(repo));
      await tester.pumpAndSettle();
      await _pasteAndOpen(
        tester,
        'https://leadtend.tech/book/manage/fixture-token',
      );
      expect(repo.managedCalls, 1);
      expect(repo.lastToken, 'fixture-token');
      expect(find.text('Your booking'), findsOneWidget);
      expect(find.text('Status: confirmed'), findsOneWidget);
      expect(find.text('With: Fixture Host'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const Key('guest-manage-link-field')),
      );
      expect(field.controller!.text, isEmpty);
    });

    testWidgets('cancel with reason updates the shown status', (tester) async {
      final repo = _Repo();
      await tester.pumpWidget(_harness(repo));
      await tester.pumpAndSettle();
      await _pasteAndOpen(tester, 'fixture-token');
      await tester.tap(find.byKey(const Key('guest-manage-cancel-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('guest-manage-cancel-reason')),
        'Travel',
      );
      await tester.tap(find.byKey(const Key('guest-manage-cancel-confirm')));
      await tester.pumpAndSettle();
      expect(repo.cancelReason, 'Travel');
      expect(find.text('Status: cancelled'), findsOneWidget);
    });

    testWidgets('reschedule picks from the offered slots', (tester) async {
      final repo = _Repo();
      await tester.pumpWidget(_harness(repo));
      await tester.pumpAndSettle();
      await _pasteAndOpen(tester, 'fixture-token');
      await tester.tap(find.byKey(const Key('guest-manage-reschedule-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('guest-manage-reschedule-slot-0')));
      await tester.pumpAndSettle();
      expect(repo.rescheduledTo, isNotNull);
    });

    testWidgets('waitlist link auto-detects and accept stays pending', (
      tester,
    ) async {
      final repo = _Repo();
      await tester.pumpWidget(_harness(repo));
      await tester.pumpAndSettle();
      await _pasteAndOpen(
        tester,
        'https://leadtend.tech/book/waitlist/fixture-token',
      );
      expect(repo.waitlistCalls, 1);
      expect(repo.managedCalls, 0);
      expect(find.text('Status: offered'), findsOneWidget);
      await tester.tap(find.byKey(const Key('guest-waitlist-accept-button')));
      await tester.pumpAndSettle();
      expect(find.text('Offer accepted'), findsOneWidget);
      expect(find.textContaining('Status: pending'), findsOneWidget);
      expect(find.textContaining('fixture-fresh'), findsOneWidget);
    });

    testWidgets('decline closes the offered entry', (tester) async {
      final repo = _Repo();
      await tester.pumpWidget(_harness(repo));
      await tester.pumpAndSettle();
      await _pasteAndOpen(
        tester,
        'https://leadtend.tech/book/waitlist/fixture-token',
      );
      await tester.tap(find.byKey(const Key('guest-waitlist-decline-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Decline offer').last);
      await tester.pumpAndSettle();
      expect(find.text('Status: declined'), findsOneWidget);
      expect(find.text('This waitlist entry is closed.'), findsOneWidget);
    });

    testWidgets('refusal shows verbatim and nothing is invented', (
      tester,
    ) async {
      final repo = _Repo()
        ..openFailure = const NotFoundFailure('Booking link not found');
      await tester.pumpWidget(_harness(repo));
      await tester.pumpAndSettle();
      await _pasteAndOpen(tester, 'fixture-token');
      expect(find.text('Booking link not found'), findsOneWidget);
      expect(find.text('Your booking'), findsNothing);
    });

    testWidgets('malformed percent escape is an input error, no fetch', (
      tester,
    ) async {
      final repo = _Repo();
      await tester.pumpWidget(_harness(repo));
      await tester.pumpAndSettle();
      await _pasteAndOpen(tester, 'https://leadtend.tech/book/manage/%ZZ');
      expect(repo.managedCalls, 0);
      expect(repo.waitlistCalls, 0);
      expect(
        find.textContaining('Paste the full private link'),
        findsOneWidget,
      );
    });

    testWidgets('empty paste fetches nothing', (tester) async {
      final repo = _Repo();
      await tester.pumpWidget(_harness(repo));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('guest-manage-open-button')),
      );
      await tester.tap(find.byKey(const Key('guest-manage-open-button')));
      await tester.pumpAndSettle();
      expect(repo.managedCalls, 0);
      expect(repo.waitlistCalls, 0);
      expect(
        find.textContaining('Paste the full private link'),
        findsOneWidget,
      );
    });
  });
}
