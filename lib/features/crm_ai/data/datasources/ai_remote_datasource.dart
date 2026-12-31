import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend OpenAPI audit: 333
/// operations / 253 paths; AI surface 14, of which only
/// ai-engine/status was referenced before, by crm_operations).
/// Envelopes differ per endpoint: ai-engine and ai status/usage/
/// batches/coverage return bare typed objects and
/// `{items,total,limit,offset}` lists; only `GET /ai/overview`
/// uses the `{data:{...}}` envelope.
final class AiRemoteDataSource {
  const AiRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> engineStatus() =>
      _api.getMap('/api/v1/ai-engine/status');

  Future<Result<JsonMap>> engineOverview() =>
      _api.getMap('/api/v1/ai-engine/overview');

  Future<Result<JsonMap>> engineRuns({
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/ai-engine/runs',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> suggestions({
    String? status,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/ai-engine/suggestions',
    query: {'limit': limit, 'offset': offset, 'status': ?status},
  );

  Future<Result<JsonMap>> approveSuggestion(String id, JsonMap body) =>
      _api.postMap('/api/v1/ai-engine/suggestions/$id/approve', body: body);

  Future<Result<JsonMap>> rejectSuggestion(String id, JsonMap body) =>
      _api.postMap('/api/v1/ai-engine/suggestions/$id/reject', body: body);

  Future<Result<JsonMap>> triggerRun() =>
      _api.postMap('/api/v1/ai-engine/run', body: const <String, Object?>{});

  Future<Result<JsonMap>> providerStatus() => _api.getMap('/api/v1/ai/status');

  Future<Result<JsonMap>> usage({required int limit, required int offset}) =>
      _api.getMap(
        '/api/v1/ai/usage',
        query: {'limit': limit, 'offset': offset},
      );

  Future<Result<JsonMap>> centerOverview() =>
      _api.getMap('/api/v1/ai/overview');

  Future<Result<JsonMap>> analysisCoverage() =>
      _api.getMap('/api/v1/ai/analysis/coverage');

  Future<Result<JsonMap>> analysisBatches({
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/ai/analysis/batches',
    query: {'limit': limit, 'offset': offset},
  );

  Future<Result<JsonMap>> analysisBatch(String id) =>
      _api.getMap('/api/v1/ai/analysis/batches/$id');

  Future<Result<JsonMap>> startAnalysisBatch(JsonMap body) =>
      _api.postMap('/api/v1/ai/analysis/batches', body: body);

  /// AI token budget overview (ai.usage.view).
  Future<Result<JsonMap>> budget() => _api.getMap('/api/v1/ai/budget');

  /// Replace the AI token budget (ai.budgets.manage + fresh
  /// step-up server-side); answers the updated overview.
  Future<Result<JsonMap>> updateBudget(JsonMap body) =>
      _api.putMap('/api/v1/ai/budget', body: body);

  /// Whole-workspace coverage summary (analysis_coverage.view).
  Future<Result<JsonMap>> coverageSummary() =>
      _api.getMap('/api/v1/analysis-coverage');

  /// Coverage enqueue sweep now (analysis_coverage.manage).
  Future<Result<JsonMap>> enqueueCoverage() => _api.postMap(
    '/api/v1/analysis-coverage/enqueue',
    body: const <String, Object?>{},
  );
}
