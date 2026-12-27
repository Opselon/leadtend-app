import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/data/datasources/bookings_remote_datasource.dart';
import 'package:leadtend_app/features/bookings/data/models/booking_models.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';

final class BookingsRepositoryImpl implements BookingsRepository {
  const BookingsRepositoryImpl(this._remote);
  final BookingsRemoteDataSource _remote;

  @override
  Future<Result<Page<Booking>>> myBookings({
    int limit = 100,
    int offset = 0,
  }) async {
    final result = await _remote.myBookings(limit, offset);
    return result.fold((json) => Ok(BookingModels.page(json)), Err.new);
  }

  @override
  Future<Result<Booking>> cancel(String id, {String? reason}) async {
    final result = await _remote.cancel(id, reason);
    return result.fold((json) => Ok(BookingModels.booking(json)), Err.new);
  }

  @override
  Future<Result<Booking>> reschedule(String id, DateTime slotStart) async {
    final result = await _remote.reschedule(id, slotStart);
    return result.fold((json) => Ok(BookingModels.booking(json)), Err.new);
  }

  @override
  Future<Result<BookingAvailability>> availability() async {
    final result = await _remote.availability();
    return result.fold(
      (json) => Ok(BookingModels.availability(json)),
      Err.new,
    );
  }
}
