import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_outreach/data/datasources/outreach_remote_datasource.dart';
import 'package:leadtend_app/features/crm_outreach/data/models/outreach_models.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';
import 'package:leadtend_app/features/crm_outreach/domain/repositories/outreach_repository.dart';

final class OutreachRepositoryImpl implements OutreachRepository {
  const OutreachRepositoryImpl(this._remote);
  final OutreachRemoteDataSource _remote;

  @override
  Future<Result<OutreachQueuePage>> queue({
    String? status,
    String? plannedDate,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.queue(
      status: status,
      plannedDate: plannedDate,
      limit: limit,
      offset: offset,
    );
    return result.fold((json) => Ok(OutreachModels.queuePage(json)), Err.new);
  }

  @override
  Future<Result<OutreachQueueItem>> enqueue(EnqueueDraft draft) async {
    final result = await _remote.enqueue(OutreachModels.enqueueBody(draft));
    return result.fold((json) => Ok(OutreachModels.item(json)), Err.new);
  }

  @override
  Future<Result<OutreachQueueItem>> setItemStatus(
    String id,
    String status,
  ) async {
    final result = await _remote.patchItem(id, {'status': status});
    return result.fold((json) => Ok(OutreachModels.item(json)), Err.new);
  }

  @override
  Future<Result<FirstBatch>> firstBatch() async {
    final result = await _remote.firstBatch();
    return result.fold((json) => Ok(OutreachModels.firstBatch(json)), Err.new);
  }

  @override
  Future<Result<OutreachSettings>> settings() async {
    final result = await _remote.settings();
    return result.fold((json) => Ok(OutreachModels.settings(json)), Err.new);
  }

  @override
  Future<Result<OutreachSettings>> updateSettings({
    required int dailyCap,
    required String windowStart,
    required String windowEnd,
  }) async {
    final result = await _remote.updateSettings(
      OutreachModels.settingsBody(
        dailyCap: dailyCap,
        windowStart: windowStart,
        windowEnd: windowEnd,
      ),
    );
    return result.fold((json) => Ok(OutreachModels.settings(json)), Err.new);
  }

  @override
  Future<Result<Page<Suppression>>> suppressions({
    String? leadId,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.suppressions(
      leadId: leadId,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(OutreachModels.suppressionPage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Suppression>> createSuppression(SuppressionDraft draft) async {
    final result = await _remote.createSuppression(
      OutreachModels.suppressionBody(draft),
    );
    return result.fold((json) => Ok(OutreachModels.suppression(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteSuppression(String id) =>
      _remote.deleteSuppression(id);
}
