import 'package:leadtend_app/core/domain/json_record.dart';

final class Booking {
  const Booking(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String? get status => fields.str('status');
  DateTime? get slotStart => fields.date('slot_start');
  DateTime? get slotEnd => fields.date('slot_end');
  String? get timezone => fields.str('timezone');
  String? get service => fields.str('service');
  String? get name => fields.str('name');
  String? get company => fields.str('company');
  String? get message => fields.str('message');
  String? get email => fields.str('email');
  String? get emailNotificationStatus =>
      fields.str('email_notification_status');
  String? get adminEmailStatus => fields.str('admin_email_status');
  String? get hostName => fields.str('host_name');
  String? get eventTypeName => fields.str('event_type_name');
  String? get location => fields.str('location');
  int? get rescheduleCount => fields.integer('reschedule_count');
  int? get maxReschedules => fields.integer('max_reschedules');
  String? get icsUrl => fields.str('ics_url');
  String? get manageUrl => fields.str('manage_url');
  DateTime? get createdAt => record.createdAt;

  bool get isUpcoming {
    final start = slotStart;
    return start != null &&
        start.isAfter(DateTime.now()) &&
        status != 'cancelled' &&
        status != 'canceled';
  }

  bool get canManage =>
      status != 'cancelled' && status != 'canceled' && isUpcoming;
}

/// The server-generated iCalendar file for one own booking
/// (`GET /api/v1/customer/bookings/{id}/ics`, text/calendar).
final class BookingCalendarFile {
  const BookingCalendarFile({required this.bytes, required this.fileName});
  final List<int> bytes;
  final String fileName;
}

final class BookingAvailability {
  const BookingAvailability({
    required this.configured,
    required this.slots,
    this.reason,
    this.timezone,
    this.waitlistEnabled = false,
    this.selectedHostSlug,
    this.selectedEventTypeSlug,
    this.holdMinutes,
  });
  final bool configured;
  final List<({DateTime startsAt, DateTime endsAt})> slots;
  final String? reason;
  final String? timezone;

  /// Server policy for the selected host/event type: whether the
  /// public waitlist is open, which catalog selection the slots
  /// belong to, and how long a hold lasts. All server-stated;
  /// nothing here is assumed client-side.
  final bool waitlistEnabled;
  final String? selectedHostSlug;
  final String? selectedEventTypeSlug;
  final int? holdMinutes;
}

/// Visitor details for a guest booking request or waitlist join
/// (`CreateBookingRequest` / `JoinWaitlistRequest`). Consent is
/// explicit and must be true; the honeypot field is never sent.
final class GuestBookingDetails {
  const GuestBookingDetails({
    required this.name,
    required this.email,
    required this.consent,
    this.company,
    this.service,
    this.message,
  });
  final String name;
  final String email;
  final bool consent;
  final String? company;
  final String? service;
  final String? message;
}

/// A short-lived slot hold (`POST /public/booking/holds`).
/// [holdToken] is a one-time secret shown only in the create
/// response: it lives in memory for the request conversion and
/// is never persisted, cached or logged.
final class BookingHold {
  const BookingHold(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String? get status => fields.str('status');
  DateTime? get slotStart => fields.date('slot_start');
  DateTime? get slotEnd => fields.date('slot_end');
  DateTime? get holdExpiresAt => fields.date('hold_expires_at');
  String? get holdToken => fields.str('hold_token');
}

/// One public waitlist entry (`POST /public/booking/waitlist`).
/// [waitlistUrl] carries the one-time token and is shown to the
/// visitor once; it is never persisted or cached.
final class GuestWaitlistEntry {
  const GuestWaitlistEntry(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String? get status => fields.str('status');
  int? get position => fields.integer('position');
  String? get hostName => fields.str('host_name');
  String? get eventTypeName => fields.str('event_type_name');
  DateTime? get desiredStart => fields.date('desired_start');
  DateTime? get offeredSlotStart => fields.date('offered_slot_start');
  DateTime? get offeredSlotEnd => fields.date('offered_slot_end');
  DateTime? get offerExpiresAt => fields.date('offer_expires_at');
  String? get waitlistUrl => fields.str('waitlist_url');
}
