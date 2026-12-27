import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';

abstract interface class BookingsRepository {
  /// Own bookings; may be served stale from the per-account offline
  /// cache (labelled, contact/free-text fields never cached).
  Future<Result<Cached<Page<Booking>>>> myBookings({
    int limit = 100,
    int offset = 0,
  });
  Future<Result<Booking>> cancel(String id, {String? reason});
  Future<Result<Booking>> reschedule(String id, DateTime slotStart);
  Future<Result<BookingAvailability>> availability();

  /// Server-generated .ics for an own booking (authenticated; the
  /// own-bookings list carries no ics_url, so this is the only path).
  Future<Result<BookingCalendarFile>> calendarFile(String id);
}
