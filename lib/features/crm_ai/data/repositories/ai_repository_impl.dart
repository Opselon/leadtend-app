import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_ai/data/datasources/ai_remote_datasource.dart';
import 'package:leadtend_app/features/crm_ai/data/models/ai_models.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/domain/repositories/ai_repository.dart';

final class AiRepositoryImpl implements AiRepository {
  const AiRepositoryImpl(this._remote);
  final AiRemoteDataSource _remote;

  @override
  Future<Result<AiEngineStatus>> engineStatus() async {
    final result = await _remote.engineStatus();
    return result.fold((json) => Ok(AiModels.engineStatus(json)), Err.new);
  }

  @override
  Future<Result<AiEngineOverview>> engineOverview() async {
    final result = await _remote.engineOverview();
    return result.fold((json) => Ok(AiModels.engineOverview(json)), Err.new);
  }

  @override
  Future<Result<Page<AiEngineRun>>> engineRuns({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.engineRuns(limit: limit, offset: offset);
    return result.fold((json) => Ok(AiModels.engineRunPage(json)), Err.new);
  }

  @override
  Future<Result<Page<AiSuggestion>>> suggestions({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.suggestions(
      status: status,
      limit: limit,
      offset: offset,
    );
    return result.fold((json) => Ok(AiModels.suggestionPage(json)), Err.new);
  }

  @override
  Future<Result<AiDecision>> approveSuggestion(
    String id, {
    String? note,
  }) async {
    final result = await _remote.approveSuggestion(
      id,
      AiModels.decisionBody(note),
    );
    return result.fold((json) => Ok(AiModels.decision(json)), Err.new);
  }

  @override
  Future<Result<AiDecision>> rejectSuggestion(String id, {String? note}) async {
    final result = await _remote.rejectSuggestion(
      id,
      AiModels.decisionBody(note),
    );
    return result.fold((json) => Ok(AiModels.decision(json)), Err.new);
  }

  @override
  Future<Result<AiTrigger>> triggerRun() async {
    final result = await _remote.triggerRun();
    return result.fold((json) => Ok(AiModels.trigger(json)), Err.new);
  }

  @override
  Future<Result<AiProviderStatus>> providerStatus() async {
    final result = await _remote.providerStatus();
    return result.fold((json) => Ok(AiModels.providerStatus(json)), Err.new);
  }

  @override
  Future<Result<Page<AiUsageEvent>>> usage({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.usage(limit: limit, offset: offset);
    return result.fold((json) => Ok(AiModels.usagePage(json)), Err.new);
  }

  @override
  Future<Result<AiCenterOverview>> centerOverview() async {
    final result = await _remote.centerOverview();
    return result.fold((json) => Ok(AiModels.centerOverview(json)), Err.new);
  }

  @override
  Future<Result<AiBudget>> budget() async {
    final result = await _remote.budget();
    return result.fold((json) => Ok(AiModels.budget(json)), Err.new);
  }

  @override
  Future<Result<AiBudget>> updateBudget(AiBudgetInput input) async {
    final result = await _remote.updateBudget(AiModels.budgetBody(input));
    return result.fold((json) => Ok(AiModels.budget(json)), Err.new);
  }

  @override
  Future<Result<AnalysisCoverage>> analysisCoverage() async {
    final result = await _remote.analysisCoverage();
    return result.fold((json) => Ok(AiModels.analysisCoverage(json)), Err.new);
  }

  @override
  Future<Result<Page<AnalysisBatch>>> analysisBatches({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.analysisBatches(limit: limit, offset: offset);
    return result.fold((json) => Ok(AiModels.analysisBatchPage(json)), Err.new);
  }

  @override
  Future<Result<AnalysisBatch>> analysisBatch(String id) async {
    final result = await _remote.analysisBatch(id);
    return result.fold((json) => Ok(AiModels.analysisBatch(json)), Err.new);
  }

  @override
  Future<Result<AnalysisBatch>> startAnalysisBatch({
    int? batchLimit,
    int? concurrencyCap,
    bool? force,
  }) async {
    final result = await _remote.startAnalysisBatch(
      AiModels.startBatchBody(
        batchLimit: batchLimit,
        concurrencyCap: concurrencyCap,
        force: force,
      ),
    );
    return result.fold((json) => Ok(AiModels.analysisBatch(json)), Err.new);
  }

  @override
  Future<Result<AnalysisCoverageSummary>> coverageSummary() async {
    final result = await _remote.coverageSummary();
    return result.fold((json) => Ok(AiModels.coverageSummary(json)), Err.new);
  }

  @override
  Future<Result<CoverageEnqueueResult>> enqueueCoverage() async {
    final result = await _remote.enqueueCoverage();
    return result.fold((json) => Ok(AiModels.coverageEnqueue(json)), Err.new);
  }
}
