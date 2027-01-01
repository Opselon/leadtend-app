// Guest booking + waitlist join + customer contact edit:
// payload-contract tests capture the exact method/path/body the
// real datasources emit for POST /public/booking/holds, POST
// /public/booking/requests, POST /public/booking/waitlist and
// PUT /customer/contacts/{id} (honeypot never sent, consent
// explicit, contact PUT a complete record); widget tests prove
// the guest flow holds before asking for details, stays pending
// (never confirmed), offers the waitlist only when the server
// opened it, shows refusals verbatim, and that contact edit
// seeds from the fresh GET behind the manage key. Fixtures are
// labelled test data only.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/bookings/data/datasources/bookings_remote_datasource.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/bookings/presentation/pages/public_booking_page.dart';
import 'package:leadtend_app/features/customer_workspace/data/migration_repository.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/contacts_invoices_page.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  final Map<String, Object?> responses = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.path, options.data));
    return ResponseBody.fromString(
      jsonEncode(responses[options.uri.path] ?? const <String, Object?>{}),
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

Capabilities _caps(List<String> permissions) => Capabilities(
  roleKey: 'customer',
  roleName: 'Customer',
  permissions: [
    for (final key in permissions) GrantedPermission(key: key, scope: 'all'),
  ],
);

const _details = GuestBookingDetails(
  name: 'Fixture Visitor',
  email: 'visitor@example.test',
  consent: true,
  company: 'Fixture Co',
);

final class _BookingsRepo extends Fake implements BookingsRepository {
  _BookingsRepo(this.availabilityValue);
  BookingAvailability availabilityValue;
  int holdCalls = 0;
  int requestCalls = 0;
  int waitlistCalls = 0;
  Failure? holdFailure;
  Completer<void>? holdGate;
  GuestBookingDetails? requestDetails;
  GuestBookingDetails? waitlistDetails;

  @override
  Future<Result<BookingAvailability>> availability() async =>
      Ok(availabilityValue);

  @override
  Future<Result<BookingHold>> holdSlot(
    DateTime slotStart, {
    String? hostSlug,
    String? eventTypeSlug,
  }) async {
    holdCalls++;
    if (holdGate != null) await holdGate!.future;
    if (holdFailure != null) return Err(holdFailure!);
    return Ok(
      BookingHold(
        JsonRecord({
          'id': 'hold-1',
          'status': 'held',
          'slot_start': slotStart.toUtc().toIso8601String(),
          'hold_token': 'fixture-hold-token',
          'hold_expires_at': '2027-01-05T10:10:00Z',
        }),
      ),
    );
  }

  @override
  Future<Result<Booking>> requestBooking(
    String holdToken,
    GuestBookingDetails details,
  ) async {
    requestCalls++;
    requestDetails = details;
    return const Ok(
      Booking(
        JsonRecord({
          'id': 'booking-1',
          'status': 'pending',
          'slot_start': '2027-01-05T10:00:00Z',
          'timezone': 'UTC',
          'email_notification_status': 'queued',
          'manage_url': 'https://leadtend.tech/book/manage/fixture',
        }),
      ),
    );
  }

  @override
  Future<Result<GuestWaitlistEntry>> joinWaitlist(
    GuestBookingDetails details, {
    String? hostSlug,
    String? eventTypeSlug,
    DateTime? desiredStart,
  }) async {
    waitlistCalls++;
    waitlistDetails = details;
    return const Ok(
      GuestWaitlistEntry(
        JsonRecord({
          'id': 'wait-1',
          'status': 'waiting',
          'position': 2,
          'waitlist_url': 'https://leadtend.tech/book/waitlist/fixture',
        }),
      ),
    );
  }
}

final class _MigrationRepo extends Fake implements MigrationRepository {
  int contactListCalls = 0;
  int contactDetailCalls = 0;
  int updateCalls = 0;
  JsonMap? updateBody;
  Failure? updateFailure;

  @override
  Future<Result<Object?>> contacts({String? kind, String? query}) async {
    contactListCalls++;
    return const Ok({
      'items': [
        {
          'id': 'contact-1',
          'kind': 'customer',
          'name': 'Fixture Buyer',
          'email': 'buyer@example.test',
        },
      ],
      'total': 1,
    });
  }

  @override
  Future<Result<JsonMap>> contact(String id) async {
    contactDetailCalls++;
    return const Ok({
      'id': 'contact-1',
      'kind': 'supplier',
      'name': 'Fixture Buyer',
      'company': 'Fixture Trading',
      'email': 'buyer@example.test',
      'phone': '+10000000000',
      'notes': 'Fresh contact note',
      'external_ref': 'import-42',
    });
  }

  @override
  Future<Result<JsonMap>> updateContact(String id, JsonMap body) async {
    updateCalls++;
    updateBody = body;
    if (updateFailure != null) return Err(updateFailure!);
    return const Ok({'id': 'contact-1', 'name': 'Fixture Buyer'});
  }
}

Widget _bookingHarness(_BookingsRepo repo) => ProviderScope(
  retry: noProviderRetry,
  overrides: [bookingsRepositoryProvider.overrideWithValue(repo)],
  child: const MaterialApp(home: Scaffold(body: PublicBookingPage())),
);

Widget _contactsHarness(_MigrationRepo repo, List<String> permissions) =>
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        migrationRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWithValue(null),
        capabilitiesProvider.overrideWithValue(_caps(permissions)),
      ],
      child: const MaterialApp(home: Scaffold(body: ContactsInvoicesPage())),
    );

BookingAvailability _withSlot({bool waitlist = false}) => BookingAvailability(
  configured: true,
  timezone: 'UTC',
  waitlistEnabled: waitlist,
  selectedHostSlug: 'fixture-host',
  selectedEventTypeSlug: 'intro',
  slots: [
    (
      startsAt: DateTime.utc(2027, 1, 5, 10),
      endsAt: DateTime.utc(2027, 1, 5, 10, 30),
    ),
  ],
);

Future<void> _fillGuestForm(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('guest-booking-name')),
    'Fixture Visitor',
  );
  await tester.enterText(
    find.byKey(const Key('guest-booking-email')),
    'visitor@example.test',
  );
  await tester.ensureVisible(find.byKey(const Key('guest-booking-consent')));
  await tester.tap(find.byKey(const Key('guest-booking-consent')));
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('hold POST sends slot and catalog slugs, no honeypot', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/public/booking/holds'] = {
          'id': 'hold-9',
          'status': 'held',
          'hold_token': 'fixture-token',
        };
      await BookingsRemoteDataSource(_api(adapter)).holdSlot(
        DateTime.utc(2027, 1, 5, 10),
        hostSlug: 'fixture-host',
        eventTypeSlug: 'intro',
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(adapter.calls.single.$2, '/api/v1/public/booking/holds');
      expect(adapter.calls.single.$3, {
        'slot_start': '2027-01-05T10:00:00.000Z',
        'host_slug': 'fixture-host',
        'event_type_slug': 'intro',
      });
    });

    test('request POST converts hold with explicit consent', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/public/booking/requests'] = {
          'id': 'booking-9',
          'status': 'pending',
        };
      await BookingsRemoteDataSource(_api(adapter))
          .requestBooking('fixture-hold-token', _details);
      expect(adapter.calls.single.$2, '/api/v1/public/booking/requests');
      expect(adapter.calls.single.$3, {
        'hold_token': 'fixture-hold-token',
        'name': 'Fixture Visitor',
        'email': 'visitor@example.test',
        'consent': true,
        'company': 'Fixture Co',
      });
    });

    test('waitlist POST sends details and selection slugs', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/public/booking/waitlist'] = {
          'id': 'wait-9',
          'status': 'waiting',
        };
      await BookingsRemoteDataSource(_api(adapter)).joinWaitlist(
        _details,
        hostSlug: 'fixture-host',
        eventTypeSlug: 'intro',
      );
      expect(adapter.calls.single.$2, '/api/v1/public/booking/waitlist');
      expect(adapter.calls.single.$3, {
        'host_slug': 'fixture-host',
        'event_type_slug': 'intro',
        'name': 'Fixture Visitor',
        'email': 'visitor@example.test',
        'consent': true,
        'company': 'Fixture Co',
      });
    });

    test('contact update PUT sends the complete record', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/customer/contacts/contact-9'] = {
          'id': 'contact-9',
        };
      await MigrationRepository(_api(adapter)).updateContact('contact-9', {
        'kind': 'supplier',
        'name': 'Fixture Supplier',
        'company': null,
        'email': 'supplier@example.test',
        'phone': null,
        'notes': 'Kept note',
        'external_ref': 'import-42',
      });
      expect(adapter.calls.single.$1, 'PUT');
      expect(adapter.calls.single.$2, '/api/v1/customer/contacts/contact-9');
      expect((adapter.calls.single.$3! as Map)['notes'], 'Kept note');
      expect((adapter.calls.single.$3! as Map)['external_ref'], 'import-42');
    });
  });

  group('guest booking', () {
    testWidgets('slot tap holds, consent gates, request stays pending', (
      tester,
    ) async {
      final repo = _BookingsRepo(_withSlot());
      await tester.pumpWidget(_bookingHarness(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('guest-booking-slot-0')));
      await tester.pumpAndSettle();
      expect(repo.holdCalls, 1);
      expect(find.text('Request this meeting'), findsOneWidget);
      // No consent yet: submit is refused client-side, nothing sent.
      await tester.enterText(
        find.byKey(const Key('guest-booking-name')),
        'Fixture Visitor',
      );
      await tester.enterText(
        find.byKey(const Key('guest-booking-email')),
        'visitor@example.test',
      );
      await tester.ensureVisible(find.byKey(const Key('guest-booking-submit')));
      await tester.tap(find.byKey(const Key('guest-booking-submit')));
      await tester.pumpAndSettle();
      expect(repo.requestCalls, 0);
      expect(find.textContaining('confirm consent'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('guest-booking-consent')),
      );
      await tester.tap(find.byKey(const Key('guest-booking-consent')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('guest-booking-submit')));
      await tester.tap(find.byKey(const Key('guest-booking-submit')));
      await tester.pumpAndSettle();
      expect(repo.requestCalls, 1);
      expect(repo.requestDetails?.consent, isTrue);
      expect(find.text('Booking request sent'), findsOneWidget);
      expect(find.textContaining('Status: pending'), findsOneWidget);
      expect(find.textContaining('Email to you: queued'), findsOneWidget);
      expect(
        find.textContaining('https://leadtend.tech/book/manage/fixture'),
        findsOneWidget,
      );
    });

    testWidgets('hold refusal shows verbatim, no form opens', (tester) async {
      final repo = _BookingsRepo(_withSlot())
        ..holdFailure = const ValidationFailure(
          'That slot was just taken. Please choose another time.',
        );
      await tester.pumpWidget(_bookingHarness(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('guest-booking-slot-0')));
      await tester.pumpAndSettle();
      expect(
        find.text('That slot was just taken. Please choose another time.'),
        findsOneWidget,
      );
      expect(find.text('Request this meeting'), findsNothing);
      expect(repo.requestCalls, 0);
    });

    testWidgets('configured but fully booked offers the waitlist', (
      tester,
    ) async {
      final repo = _BookingsRepo(
        const BookingAvailability(
          configured: true,
          slots: [],
          waitlistEnabled: true,
        ),
      );
      await tester.pumpWidget(_bookingHarness(repo));
      await tester.pumpAndSettle();
      expect(find.text('No open slots right now'), findsOneWidget);
      await tester.tap(find.byKey(const Key('guest-booking-waitlist-button')));
      await tester.pumpAndSettle();
      expect(find.text('Join the waitlist'), findsWidgets);
      await _fillGuestForm(tester);
      await tester.ensureVisible(find.byKey(const Key('guest-booking-submit')));
      await tester.tap(find.byKey(const Key('guest-booking-submit')));
      await tester.pumpAndSettle();
      expect(repo.waitlistCalls, 1);
      expect(find.text('You are on the waitlist'), findsOneWidget);
      expect(find.textContaining('Queue position: 2'), findsOneWidget);
    });

    testWidgets('double tap cannot create concurrent holds', (tester) async {
      final repo = _BookingsRepo(_withSlot())..holdGate = Completer<void>();
      await tester.pumpWidget(_bookingHarness(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('guest-booking-slot-0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('guest-booking-slot-0')));
      await tester.pump();
      expect(repo.holdCalls, 1);
      repo.holdGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Request this meeting'), findsOneWidget);
      expect(repo.holdCalls, 1);
    });

    testWidgets('waitlist stays hidden when the server has it off', (
      tester,
    ) async {
      final repo = _BookingsRepo(_withSlot());
      await tester.pumpWidget(_bookingHarness(repo));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('guest-booking-waitlist-button')),
        findsNothing,
      );
      expect(repo.waitlistCalls, 0);
    });
  });

  group('customer contact edit', () {
    testWidgets('edit seeds from fresh GET and PUTs the complete record', (
      tester,
    ) async {
      final repo = _MigrationRepo();
      await tester.pumpWidget(
        _contactsHarness(repo, const [
          Perm.customerContactsView,
          Perm.customerContactsManage,
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit contact'));
      await tester.pumpAndSettle();
      expect(repo.contactDetailCalls, 1);
      expect(find.text('Edit contact'), findsOneWidget);
      // Notes/external ref come from the fresh GET, not the list row.
      final notes = tester.widget<WorkspaceField>(
        find.byKey(const Key('contact-edit-notes')),
      );
      expect(notes.controller.text, 'Fresh contact note');
      await tester.enterText(
        find.byKey(const Key('contact-edit-name')),
        'Fixture Buyer Renamed',
      );
      await tester.ensureVisible(find.byKey(const Key('contact-edit-save')));
      await tester.tap(find.byKey(const Key('contact-edit-save')));
      await tester.pumpAndSettle();
      expect(repo.updateCalls, 1);
      expect(repo.updateBody, {
        'kind': 'supplier',
        'name': 'Fixture Buyer Renamed',
        'company': 'Fixture Trading',
        'email': 'buyer@example.test',
        'phone': '+10000000000',
        'notes': 'Fresh contact note',
        'external_ref': 'import-42',
      });
    });

    testWidgets('view-only session gets no edit affordance', (tester) async {
      final repo = _MigrationRepo();
      await tester.pumpWidget(
        _contactsHarness(repo, const [Perm.customerContactsView]),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Edit contact'), findsNothing);
      expect(find.byTooltip('Delete contact'), findsNothing);
      expect(repo.updateCalls, 0);
      expect(repo.contactDetailCalls, 0);
    });

    testWidgets('edit refusal stays in the dialog verbatim', (tester) async {
      final repo = _MigrationRepo()
        ..updateFailure = const ValidationFailure(
          'A contact with this external reference already exists.',
        );
      await tester.pumpWidget(
        _contactsHarness(repo, const [
          Perm.customerContactsView,
          Perm.customerContactsManage,
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit contact'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('contact-edit-save')));
      await tester.tap(find.byKey(const Key('contact-edit-save')));
      await tester.pumpAndSettle();
      expect(
        find.text('A contact with this external reference already exists.'),
        findsOneWidget,
      );
      expect(find.text('Edit contact'), findsOneWidget);
    });
  });
}
