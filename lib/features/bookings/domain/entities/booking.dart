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
  });
  final bool configured;
  final List<({DateTime startsAt, DateTime endsAt})> slots;
  final String? reason;
  final String? timezone;
}
