import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/data/datasources/bookings_remote_datasource.dart';
import 'package:leadtend_app/features/bookings/data/models/booking_models.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';

/// Only own bookings are cached (per account, allowlist projection:
/// slot/status/service). Name/company/message and the manage/ICS URLs
/// are never cached. Availability and mutations stay live-only.
final class BookingsRepositoryImpl implements BookingsRepository {
  const BookingsRepositoryImpl(this._remote, {this._cache, this._accountId});
  final BookingsRemoteDataSource _remote;
  final OfflineCache? _cache;
  final String? Function()? _accountId;

  static const _cachedFields = {
    'id',
    'status',
    'slot_start',
    'slot_end',
    'timezone',
    'service',
    'created_at',
    'updated_at',
  };

  @override
  Future<Result<Cached<Page<Booking>>>> myBookings({
    int limit = 100,
    int offset = 0,
  }) {
    final accountId = _accountId?.call();
    return readThroughCache(
      cache: _cache,
      scope: accountId == null ? null : CacheScope.account(accountId),
      key: 'bookings.mine.$limit.$offset',
      maxAge: CacheTtl.accountData,
      fetch: () => _remote.myBookings(limit, offset),
      decode: BookingModels.page,
      sanitizeForCache: (json) =>
          projectPageForCache(json, listKey: 'items', fields: _cachedFields),
    );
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
  Future<Result<BookingCalendarFile>> calendarFile(String id) async {
    final result = await _remote.calendarFile(id);
    return result.fold(
      (bytes) => Ok(
        BookingCalendarFile(
          bytes: bytes,
          fileName:
              'leadtend-booking-${id.length > 8 ? id.substring(0, 8) : id}.ics',
        ),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<BookingAvailability>> availability() async {
    final result = await _remote.availability();
    return result.fold((json) => Ok(BookingModels.availability(json)), Err.new);
  }

  // Guest mutations are live-only: hold/waitlist tokens are
  // one-time secrets and are never written to the offline cache.
  @override
  Future<Result<BookingHold>> holdSlot(
    DateTime slotStart, {
    String? hostSlug,
    String? eventTypeSlug,
  }) async {
    final result = await _remote.holdSlot(
      slotStart,
      hostSlug: hostSlug,
      eventTypeSlug: eventTypeSlug,
    );
    return result.fold((json) => Ok(BookingModels.hold(json)), Err.new);
  }

  @override
  Future<Result<Booking>> requestBooking(
    String holdToken,
    GuestBookingDetails details,
  ) async {
    final result = await _remote.requestBooking(holdToken, details);
    return result.fold((json) => Ok(BookingModels.booking(json)), Err.new);
  }

  // Guest self-service is live-only like the guest mutations
  // above: manage/waitlist tokens and the records they unlock
  // are never written to the offline cache.
  @override
  Future<Result<Booking>> managedBooking(String token) async {
    final result = await _remote.managedBooking(token);
    return result.fold((json) => Ok(BookingModels.booking(json)), Err.new);
  }

  @override
  Future<Result<Booking>> cancelManagedBooking(
    String token, {
    String? reason,
  }) async {
    final result = await _remote.cancelManagedBooking(token, reason);
    return result.fold((json) => Ok(BookingModels.booking(json)), Err.new);
  }

  @override
  Future<Result<Booking>> rescheduleManagedBooking(
    String token,
    DateTime slotStart,
  ) async {
    final result = await _remote.rescheduleManagedBooking(token, slotStart);
    return result.fold((json) => Ok(BookingModels.booking(json)), Err.new);
  }

  @override
  Future<Result<BookingCalendarFile>> managedCalendarFile(String token) async {
    final result = await _remote.managedCalendarFile(token);
    return result.fold(
      (bytes) => Ok(
        BookingCalendarFile(bytes: bytes, fileName: 'leadtend-booking.ics'),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<GuestWaitlistEntry>> waitlistEntry(String token) async {
    final result = await _remote.waitlistEntry(token);
    return result.fold(
      (json) => Ok(BookingModels.waitlistEntry(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Booking>> acceptWaitlistOffer(String token) async {
    final result = await _remote.acceptWaitlistOffer(token);
    return result.fold((json) => Ok(BookingModels.booking(json)), Err.new);
  }

  @override
  Future<Result<GuestWaitlistEntry>> declineWaitlistOffer(String token) async {
    final result = await _remote.declineWaitlistOffer(token);
    return result.fold(
      (json) => Ok(BookingModels.waitlistEntry(json)),
      Err.new,
    );
  }

  @override
  Future<Result<GuestWaitlistEntry>> leaveWaitlist(String token) async {
    final result = await _remote.leaveWaitlist(token);
    return result.fold(
      (json) => Ok(BookingModels.waitlistEntry(json)),
      Err.new,
    );
  }

  @override
  Future<Result<GuestWaitlistEntry>> joinWaitlist(
    GuestBookingDetails details, {
    String? hostSlug,
    String? eventTypeSlug,
    DateTime? desiredStart,
  }) async {
    final result = await _remote.joinWaitlist(
      details,
      hostSlug: hostSlug,
      eventTypeSlug: eventTypeSlug,
      desiredStart: desiredStart,
    );
    return result.fold(
      (json) => Ok(BookingModels.waitlistEntry(json)),
      Err.new,
    );
  }
}
