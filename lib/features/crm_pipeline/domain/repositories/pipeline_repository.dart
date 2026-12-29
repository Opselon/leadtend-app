import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';

/// Staff sales-pipeline port. Every call is permission-gated server-side
/// (opportunities.* / pipeline_stages.* in the backend rbac_guard); the
/// UI mirrors the same keys and never fetches what the session cannot
/// see. Staff pipeline data is never written to the offline cache.
abstract interface class PipelineRepository {
  Future<Result<Page<Opportunity>>> opportunities({
    String? search,
    String? stageId,
    String? status,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Opportunity>> opportunity(String id);
  Future<Result<Opportunity>> createOpportunity(OpportunityDraft draft);
  Future<Result<Opportunity>> updateOpportunity(
    String id,
    OpportunityDraft draft,
  );
  Future<Result<void>> deleteOpportunity(String id);
  Future<Result<Opportunity>> moveOpportunity(
    String id, {
    required String stageId,
    String? reason,
  });

  /// Sets forecast inputs (opportunities.update); omitted inputs
  /// stay unchanged server-side. Returns the opportunity exactly
  /// as the server reports it after the change.
  Future<Result<Opportunity>> setOpportunityForecast(
    String id, {
    int? probabilityPercent,
    String? serviceCode,
  });

  Future<Result<List<OpportunityHistoryEntry>>> opportunityHistory(String id);

  Future<Result<List<PipelineStage>>> stages();
  Future<Result<PipelineStage>> stage(String id);
  Future<Result<PipelineStage>> createStage(StageDraft draft);
  Future<Result<PipelineStage>> updateStage(String id, StageDraft draft);
  Future<Result<void>> deleteStage(String id);
}
