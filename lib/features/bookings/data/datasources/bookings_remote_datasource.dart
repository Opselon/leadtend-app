import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';

final class BookingsRemoteDataSource {
  const BookingsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> myBookings(int limit, int offset) => _api.getMap(
    '/api/v1/customer/bookings',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> cancel(String id, String? reason) => _api.postMap(
    '/api/v1/customer/bookings/$id/cancel',
    body: {if (reason != null && reason.isNotEmpty) 'reason': reason},
  );

  Future<Result<JsonMap>> reschedule(String id, DateTime slotStart) =>
      _api.postMap(
        '/api/v1/customer/bookings/$id/reschedule',
        body: {'slot_start': slotStart.toUtc().toIso8601String()},
      );

  Future<Result<List<int>>> calendarFile(String id) => _api.getBytes(
    '/api/v1/customer/bookings/$id/ics',
    accept: 'text/calendar',
  );

  Future<Result<JsonMap>> availability() =>
      _api.getMap('/api/v1/public/booking/availability');

  /// Guest flow (no session, no permission key): hold one offered
  /// slot briefly. The honeypot `website` field is omitted, never
  /// autofilled; catalog slugs ride along only when the server
  /// selected them in the availability response.
  Future<Result<JsonMap>> holdSlot(
    DateTime slotStart, {
    String? hostSlug,
    String? eventTypeSlug,
  }) => _api.postMap(
    '/api/v1/public/booking/holds',
    body: {
      'slot_start': slotStart.toUtc().toIso8601String(),
      'host_slug': ?hostSlug,
      'event_type_slug': ?eventTypeSlug,
    },
  );

  /// Converts a hold into a pending booking request. The server
  /// queues visitor/operator email itself; the booking stays
  /// pending until staff confirm — never presented as confirmed.
  Future<Result<JsonMap>> requestBooking(
    String holdToken,
    GuestBookingDetails details,
  ) => _api.postMap(
    '/api/v1/public/booking/requests',
    body: _guestBody(details, extra: {'hold_token': holdToken}),
  );

  /// Joins the public waitlist (any freed slot when no desired
  /// start is given). Joining queues a confirmation email
  /// server-side; promotion later rotates the token.
  Future<Result<JsonMap>> joinWaitlist(
    GuestBookingDetails details, {
    String? hostSlug,
    String? eventTypeSlug,
    DateTime? desiredStart,
  }) => _api.postMap(
    '/api/v1/public/booking/waitlist',
    body: _guestBody(
      details,
      extra: {
        'host_slug': ?hostSlug,
        'event_type_slug': ?eventTypeSlug,
        if (desiredStart != null)
          'desired_start': desiredStart.toUtc().toIso8601String(),
      },
    ),
  );

  // Guest self-service: the private link token rides in the path
  // (percent-encoded); it is never stored or logged client-side.
  String _managePath(String token) =>
      '/api/v1/public/booking/manage/${Uri.encodeComponent(token)}';

  String _waitlistPath(String token) =>
      '/api/v1/public/booking/waitlist/${Uri.encodeComponent(token)}';

  Future<Result<JsonMap>> managedBooking(String token) =>
      _api.getMap(_managePath(token));

  Future<Result<JsonMap>> cancelManagedBooking(String token, String? reason) =>
      _api.postMap(
        '${_managePath(token)}/cancel',
        body: {if (reason != null && reason.isNotEmpty) 'reason': reason},
      );

  Future<Result<JsonMap>> rescheduleManagedBooking(
    String token,
    DateTime slotStart,
  ) => _api.postMap(
    '${_managePath(token)}/reschedule',
    body: {'slot_start': slotStart.toUtc().toIso8601String()},
  );

  Future<Result<List<int>>> managedCalendarFile(String token) =>
      _api.getBytes('${_managePath(token)}/ics', accept: 'text/calendar');

  Future<Result<JsonMap>> waitlistEntry(String token) =>
      _api.getMap(_waitlistPath(token));

  /// No body: the server converts the offered hold into a
  /// pending request and rotates in a fresh manage token.
  Future<Result<JsonMap>> acceptWaitlistOffer(String token) =>
      _api.postMap('${_waitlistPath(token)}/accept', body: const {});

  Future<Result<JsonMap>> declineWaitlistOffer(String token) =>
      _api.postMap('${_waitlistPath(token)}/decline', body: const {});

  Future<Result<JsonMap>> leaveWaitlist(String token) =>
      _api.postMap('${_waitlistPath(token)}/cancel', body: const {});

  JsonMap _guestBody(GuestBookingDetails details, {required JsonMap extra}) => {
    ...extra,
    'name': details.name,
    'email': details.email,
    'consent': details.consent,
    'company': ?details.company,
    'service': ?details.service,
    'message': ?details.message,
  };
}
