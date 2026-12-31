import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_pipeline/data/datasources/pipeline_remote_datasource.dart';
import 'package:leadtend_app/features/crm_pipeline/data/models/pipeline_models.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/repositories/pipeline_repository.dart';

/// Live-only: staff pipeline data is never cached offline.
final class PipelineRepositoryImpl implements PipelineRepository {
  const PipelineRepositoryImpl(this._remote);
  final PipelineRemoteDataSource _remote;

  @override
  Future<Result<Page<Opportunity>>> opportunities({
    String? search,
    String? stageId,
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.opportunities(
      search: search,
      stageId: stageId,
      status: status,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(PipelineModels.opportunityPage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Opportunity>> opportunity(String id) async {
    final result = await _remote.opportunity(id);
    return result.fold((json) => Ok(PipelineModels.opportunity(json)), Err.new);
  }

  @override
  Future<Result<Opportunity>> createOpportunity(OpportunityDraft draft) async {
    final result = await _remote.createOpportunity(
      PipelineModels.createOpportunityBody(draft),
    );
    return result.fold((json) => Ok(PipelineModels.opportunity(json)), Err.new);
  }

  @override
  Future<Result<Opportunity>> updateOpportunity(
    String id,
    OpportunityDraft draft,
  ) async {
    final result = await _remote.updateOpportunity(
      id,
      PipelineModels.patchOpportunityBody(draft),
    );
    return result.fold((json) => Ok(PipelineModels.opportunity(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteOpportunity(String id) =>
      _remote.deleteOpportunity(id);

  @override
  Future<Result<Opportunity>> moveOpportunity(
    String id, {
    required String stageId,
    String? reason,
  }) async {
    final result = await _remote.moveOpportunity(
      id,
      PipelineModels.moveBody(stageId: stageId, reason: reason),
    );
    return result.fold((json) => Ok(PipelineModels.opportunity(json)), Err.new);
  }

  @override
  Future<Result<Opportunity>> setOpportunityForecast(
    String id, {
    int? probabilityPercent,
    String? serviceCode,
  }) async {
    final result = await _remote.patchOpportunityForecast(
      id,
      PipelineModels.forecastBody(
        probabilityPercent: probabilityPercent,
        serviceCode: serviceCode,
      ),
    );
    // object-response envelope envelope: the row lives under `data`.
    return result.fold(
      (json) => Ok(PipelineModels.opportunity(json.nested('data'))),
      Err.new,
    );
  }

  @override
  Future<Result<List<OpportunityHistoryEntry>>> opportunityHistory(
    String id,
  ) async {
    final result = await _remote.opportunityHistory(id);
    return result.fold((json) => Ok(PipelineModels.historyList(json)), Err.new);
  }

  @override
  Future<Result<List<PipelineStage>>> stages() async {
    final result = await _remote.stages();
    return result.fold((json) => Ok(PipelineModels.stageList(json)), Err.new);
  }

  @override
  Future<Result<PipelineStage>> stage(String id) async {
    final result = await _remote.stage(id);
    return result.fold((json) => Ok(PipelineModels.stage(json)), Err.new);
  }

  @override
  Future<Result<PipelineStage>> createStage(StageDraft draft) async {
    final result = await _remote.createStage(PipelineModels.stageBody(draft));
    return result.fold((json) => Ok(PipelineModels.stage(json)), Err.new);
  }

  @override
  Future<Result<PipelineStage>> updateStage(String id, StageDraft draft) async {
    final result = await _remote.updateStage(
      id,
      PipelineModels.stageBody(draft),
    );
    return result.fold((json) => Ok(PipelineModels.stage(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteStage(String id) => _remote.deleteStage(id);
}
