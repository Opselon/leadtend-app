import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';

abstract interface class BookingsRepository {
  Future<Result<Page<Booking>>> myBookings({int limit = 100, int offset = 0});
  Future<Result<Booking>> cancel(String id, {String? reason});
  Future<Result<Booking>> reschedule(String id, DateTime slotStart);
  Future<Result<BookingAvailability>> availability();
}
