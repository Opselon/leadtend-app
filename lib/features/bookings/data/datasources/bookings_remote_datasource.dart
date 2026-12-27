import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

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
}
