import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';

/// Upcoming bookings, soonest first. Pure Dart.
List<Booking> upcomingBookings(List<Booking> bookings) {
  final upcoming = bookings.where((b) => b.isUpcoming).toList()
    ..sort((a, b) => a.slotStart!.compareTo(b.slotStart!));
  return upcoming;
}
