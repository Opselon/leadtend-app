import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';

abstract final class BookingModels {
  static Booking booking(JsonMap json) => Booking(JsonRecord(json));

  static Page<Booking> page(JsonMap json) => Page(
        items: json.nestedList('items').map(booking).toList(growable: false),
        total: json.integer('total') ?? 0,
        limit: json.integer('limit') ?? 0,
        offset: json.integer('offset') ?? 0,
      );

  static BookingAvailability availability(JsonMap json) {
    final slots = <({DateTime startsAt, DateTime endsAt})>[];
    for (final slot in json.nestedList('slots')) {
      final start = slot.date('starts_at');
      final end = slot.date('ends_at');
      if (start != null && end != null) {
        slots.add((startsAt: start, endsAt: end));
      }
    }
    return BookingAvailability(
      configured: json.boolean('configured') ?? false,
      slots: slots,
      reason: json.str('reason'),
      timezone: json.str('timezone'),
    );
  }
}
