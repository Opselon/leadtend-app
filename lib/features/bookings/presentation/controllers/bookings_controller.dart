import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';

final myBookingsProvider = FutureProvider.autoDispose<Cached<Page<Booking>>>((
  ref,
) async {
  final result = await ref.watch(bookingsRepositoryProvider).myBookings();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final bookingAvailabilityProvider =
    FutureProvider.autoDispose<BookingAvailability>((ref) async {
      final result = await ref.watch(bookingsRepositoryProvider).availability();
      final availability = result.valueOrNull;
      if (availability == null) throw result.failureOrNull!;
      return availability;
    });
