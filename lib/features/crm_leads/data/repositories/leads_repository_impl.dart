import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/models/lead_models.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';

final class LeadsRepositoryImpl implements LeadsRepository {
  const LeadsRepositoryImpl(this._remote);
  final LeadsRemoteDataSource _remote;

  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.list(
      search: search,
      status: status,
      segment: segment,
      country: country,
      limit: limit,
      offset: offset,
    );
    return result.fold((json) => Ok(LeadModels.page(json)), Err.new);
  }

  @override
  Future<Result<Lead>> get(String id) async {
    final result = await _remote.get(id);
    return result.fold((json) => Ok(LeadModels.lead(json)), Err.new);
  }

  @override
  Future<Result<Lead>> updateStatus(String id, String status) async {
    final result = await _remote.patch(id, {'status': status});
    return result.fold((json) => Ok(LeadModels.lead(json)), Err.new);
  }

  @override
  Future<Result<List<JsonRecord>>> activities(String id) async {
    final result = await _remote.activities(id);
    return result.fold(
      (json) => Ok(
        json.nestedList('items').map(JsonRecord.new).toList(growable: false),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<void>> addActivity(
    String id,
    String kind,
    String body,
  ) async {
    final result = await _remote.addActivity(id, {
      'kind': kind,
      'body': body,
    });
    return result.fold((_) => const Ok(null), Err.new);
  }
}
