import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';

abstract interface class LeadsRepository {
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Lead>> get(String id);
  Future<Result<Lead>> updateStatus(String id, String status);
  Future<Result<List<JsonRecord>>> activities(String id);
  Future<Result<void>> addActivity(String id, String kind, String body);
}
