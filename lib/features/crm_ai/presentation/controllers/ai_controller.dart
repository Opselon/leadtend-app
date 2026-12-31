import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';

/// Providers are only watched after the matching view-permission
/// check, and each tab/section watches only its own provider, so a
/// session without the permission fetches nothing and tabs fetch
/// lazily.
///
/// Every provider is keyed to the active workspace: switching
/// workspace or account rebuilds them, so one tenant's AI data can
/// never render under another (review lesson, applied
/// from the start). Data and state providers are autoDispose, so
/// leaving the page drops staff data entirely; state notifiers
/// also reset on workspace switch via the watch in build().
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

final engineStatusProvider = FutureProvider.autoDispose<AiEngineStatus>((
  ref,
) async {
  _workspaceId(ref);
  final result = await ref.watch(aiRepositoryProvider).engineStatus();
  return result.fold((status) => status, (failure) => throw failure);
});

final engineOverviewProvider = FutureProvider.autoDispose<AiEngineOverview>((
  ref,
) async {
  _workspaceId(ref);
  final result = await ref.watch(aiRepositoryProvider).engineOverview();
  return result.fold((overview) => overview, (failure) => throw failure);
});

final providerStatusProvider = FutureProvider.autoDispose<AiProviderStatus>((
  ref,
) async {
  _workspaceId(ref);
  final result = await ref.watch(aiRepositoryProvider).providerStatus();
  return result.fold((status) => status, (failure) => throw failure);
});

final centerOverviewProvider = FutureProvider.autoDispose<AiCenterOverview>((
  ref,
) async {
  _workspaceId(ref);
  final result = await ref.watch(aiRepositoryProvider).centerOverview();
  return result.fold((overview) => overview, (failure) => throw failure);
});

/// AI token budget. Watched only by the Budget tab
/// section gated on `ai.usage.view`; without that key nothing
/// is fetched. Live-only, never cached.
final aiBudgetProvider = FutureProvider.autoDispose<AiBudget>((ref) async {
  _workspaceId(ref);
  final result = await ref.watch(aiRepositoryProvider).budget();
  return result.fold((budget) => budget, (failure) => throw failure);
});

final analysisCoverageProvider = FutureProvider.autoDispose<AnalysisCoverage>((
  ref,
) async {
  _workspaceId(ref);
  final result = await ref.watch(aiRepositoryProvider).analysisCoverage();
  return result.fold((coverage) => coverage, (failure) => throw failure);
});

/// Whole-workspace coverage summary. Watched only inside the
/// analysis tab section gated on `analysis_coverage.view`;
/// without that key nothing is fetched. Live-only, never cached.
final coverageSummaryProvider =
    FutureProvider.autoDispose<AnalysisCoverageSummary>((ref) async {
      _workspaceId(ref);
      final result = await ref.watch(aiRepositoryProvider).coverageSummary();
      return result.fold((summary) => summary, (failure) => throw failure);
    });

final class AiLimitNotifier extends Notifier<int> {
  @override
  int build() {
    _workspaceId(ref);
    return 50;
  }

  void loadMore() => state += 50;
}

final suggestionsLimitProvider =
    NotifierProvider.autoDispose<AiLimitNotifier, int>(AiLimitNotifier.new);
final runsLimitProvider = NotifierProvider.autoDispose<AiLimitNotifier, int>(
  AiLimitNotifier.new,
);
final batchesLimitProvider = NotifierProvider.autoDispose<AiLimitNotifier, int>(
  AiLimitNotifier.new,
);
final usageLimitProvider = NotifierProvider.autoDispose<AiLimitNotifier, int>(
  AiLimitNotifier.new,
);

/// Suggestion queue filter; default is the pending queue.
final class SuggestionStatusNotifier extends Notifier<String?> {
  @override
  String? build() {
    _workspaceId(ref);
    return 'pending';
  }

  void set(String? status) => state = status;
}

final suggestionStatusProvider =
    NotifierProvider.autoDispose<SuggestionStatusNotifier, String?>(
      SuggestionStatusNotifier.new,
    );

final suggestionsProvider = FutureProvider.autoDispose<Page<AiSuggestion>>((
  ref,
) async {
  _workspaceId(ref);
  final status = ref.watch(suggestionStatusProvider);
  final limit = ref.watch(suggestionsLimitProvider);
  final result = await ref
      .watch(aiRepositoryProvider)
      .suggestions(status: status, limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

final engineRunsProvider = FutureProvider.autoDispose<Page<AiEngineRun>>((
  ref,
) async {
  _workspaceId(ref);
  final limit = ref.watch(runsLimitProvider);
  final result = await ref.watch(aiRepositoryProvider).engineRuns(limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

final analysisBatchesProvider = FutureProvider.autoDispose<Page<AnalysisBatch>>(
  (ref) async {
    _workspaceId(ref);
    final limit = ref.watch(batchesLimitProvider);
    final result = await ref
        .watch(aiRepositoryProvider)
        .analysisBatches(limit: limit);
    return result.fold((page) => page, (failure) => throw failure);
  },
);

/// Batch selected for the detail view. Null = nothing selected,
/// nothing fetched.
final class SelectedBatchNotifier extends Notifier<String?> {
  @override
  String? build() {
    _workspaceId(ref);
    return null;
  }

  void set(String? batchId) => state = batchId;
}

final selectedBatchProvider =
    NotifierProvider.autoDispose<SelectedBatchNotifier, String?>(
      SelectedBatchNotifier.new,
    );

final analysisBatchProvider = FutureProvider.autoDispose
    .family<AnalysisBatch, String>((ref, batchId) async {
      _workspaceId(ref);
      final result = await ref
          .watch(aiRepositoryProvider)
          .analysisBatch(batchId);
      return result.fold((batch) => batch, (failure) => throw failure);
    });

final usageProvider = FutureProvider.autoDispose<Page<AiUsageEvent>>((
  ref,
) async {
  _workspaceId(ref);
  final limit = ref.watch(usageLimitProvider);
  final result = await ref.watch(aiRepositoryProvider).usage(limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

/// Last manual-trigger acknowledgement this session, shown with
/// the server's own message. Never a progress guess.
final class LastTriggerNotifier extends Notifier<AiTrigger?> {
  @override
  AiTrigger? build() {
    _workspaceId(ref);
    return null;
  }

  void set(AiTrigger trigger) => state = trigger;
}

final lastTriggerProvider =
    NotifierProvider.autoDispose<LastTriggerNotifier, AiTrigger?>(
      LastTriggerNotifier.new,
    );

/// Last decision result this session (lead status after the
/// decision, whether approval moved it, task created).
final class LastDecisionNotifier extends Notifier<AiDecision?> {
  @override
  AiDecision? build() {
    _workspaceId(ref);
    return null;
  }

  void set(AiDecision decision) => state = decision;
}

final lastDecisionProvider =
    NotifierProvider.autoDispose<LastDecisionNotifier, AiDecision?>(
      LastDecisionNotifier.new,
    );

/// Last batch returned by start/refresh this session.
final class LastBatchNotifier extends Notifier<AnalysisBatch?> {
  @override
  AnalysisBatch? build() {
    _workspaceId(ref);
    return null;
  }

  void set(AnalysisBatch batch) => state = batch;
}

final lastBatchProvider =
    NotifierProvider.autoDispose<LastBatchNotifier, AnalysisBatch?>(
      LastBatchNotifier.new,
    );

Failure aiFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
