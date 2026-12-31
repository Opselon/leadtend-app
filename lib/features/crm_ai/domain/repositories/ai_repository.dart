import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';

/// Staff AI port (14 backend operations: 7 ai-engine + 7 ai).
/// Exact backend rbac_guard keys: engine reads `ai_engine.view`,
/// approve/reject `ai_engine.decide`, run `ai_engine.run`,
/// provider status `ai.analysis.view`, usage + AI center
/// `ai.usage.view`, coverage/batches `analysis_coverage.view`,
/// start batch `ai.analysis.run` (scope `all` server-side).
/// The UI mirrors the same keys and fetches nothing without them.
/// Staff data is never cached offline. Approval never sends
/// anything externally — internal status/task effects only.
abstract interface class AiRepository {
  Future<Result<AiEngineStatus>> engineStatus();
  Future<Result<AiEngineOverview>> engineOverview();
  Future<Result<Page<AiEngineRun>>> engineRuns({
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Page<AiSuggestion>>> suggestions({
    String? status,
    int limit = 50,
    int offset = 0,
  });

  /// Approves a pending suggestion: the lead's pipeline status
  /// moves only when the transition is still valid, and an
  /// internal follow-up task is created. Nothing is sent.
  Future<Result<AiDecision>> approveSuggestion(String id, {String? note});

  /// Rejects a pending suggestion; the lead is untouched.
  Future<Result<AiDecision>> rejectSuggestion(String id, {String? note});

  /// Triggers one manual engine cycle (202, asynchronous, same
  /// caps/lock as scheduled cycles).
  Future<Result<AiTrigger>> triggerRun();

  Future<Result<AiProviderStatus>> providerStatus();
  Future<Result<Page<AiUsageEvent>>> usage({int limit = 50, int offset = 0});
  Future<Result<AiCenterOverview>> centerOverview();

  /// `GET /api/v1/ai/budget` (`ai.usage.view`).
  /// Live-only, never cached.
  Future<Result<AiBudget>> budget();

  /// `PUT /api/v1/ai/budget` (`ai.budgets.manage` + fresh
  /// step-up; a stale step-up answers `step_up_required`).
  /// Full replacement; answers the server-confirmed overview.
  Future<Result<AiBudget>> updateBudget(AiBudgetInput input);
  Future<Result<AnalysisCoverage>> analysisCoverage();
  Future<Result<Page<AnalysisBatch>>> analysisBatches({
    int limit = 50,
    int offset = 0,
  });
  Future<Result<AnalysisBatch>> analysisBatch(String id);

  /// Enqueues an analysis batch (202). Already-analyzed leads are
  /// skipped unless [force]; in-flight leads are always skipped.
  /// Server defaults: limit 50 (max 500), concurrency 2 (max 8).
  /// Runs the coverage enqueue sweep now (missing + changed/stale
  /// leads; idempotent, analysis_coverage.manage).
  Future<Result<CoverageEnqueueResult>> enqueueCoverage();

  /// `GET /api/v1/analysis-coverage` (`analysis_coverage.view`):
  /// coverage %, counts, buckets, failures, token-budget state.
  /// Live-only, never cached.
  Future<Result<AnalysisCoverageSummary>> coverageSummary();

  Future<Result<AnalysisBatch>> startAnalysisBatch({
    int? batchLimit,
    int? concurrencyCap,
    bool? force,
  });
}
