import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';

abstract interface class OperationsRepository {
  Future<Result<Page<ApprovalItem>>> approvalQueue({
    int limit = 50,
    int offset = 0,
  });
  Future<Result<void>> approve(String kind, String id, {String? note});
  Future<Result<void>> reject(String kind, String id, {String? note});
  Future<Result<Page<CrmTask>>> tasks({
    bool onlyOpen = true,
    int limit = 100,
    int offset = 0,
  });
  Future<Result<CrmTask>> createTask({
    required String title,
    required DateTime dueAt,
    String? notes,
    String? leadId,
  });
  Future<Result<void>> completeTask(String id);
  Future<Result<List<JsonRecord>>> team();
  Future<Result<Page<JsonRecord>>> auditLogs({int limit = 50, int offset = 0});
  Future<Result<JsonMap>> aiEngineStatus();
  Future<Result<Page<Booking>>> adminBookings({
    String? status,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Page<JsonRecord>>> adminInvoices({
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Page<JsonRecord>>> pricingAdmin({
    int limit = 100,
    int offset = 0,
  });
}
