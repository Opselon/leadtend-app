/// AI domain: the AI Engine reassessment cycle (status,
/// runs, suggestions), lead-analysis batches/coverage, provider
/// status and usage. The engine only ever produces suggestions for
/// human decision — approving one applies internal effects only
/// (lead pipeline status when the transition is still valid, plus
/// an internal follow-up task); nothing is ever sent externally.
/// Token/cost figures are provider-reported: null means the
/// provider did not report them, never zero.
final class AiEngineRun {
  const AiEngineRun({
    required this.id,
    required this.trigger,
    required this.status,
    required this.batchSize,
    required this.leadsSelected,
    required this.leadsSucceeded,
    required this.leadsFailed,
    required this.promptVersion,
    this.reason,
    this.model,
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
    this.costUsdMicros,
    this.slotStart,
    this.startedAt,
    this.finishedAt,
    this.createdAt,
  });
  final String id;

  /// scheduled | manual.
  final String trigger;

  /// running | succeeded | partial | failed | skipped.
  final String status;
  final String? reason;
  final int batchSize;
  final int leadsSelected;
  final int leadsSucceeded;
  final int leadsFailed;
  final String promptVersion;
  final String? model;
  final int? promptTokens;
  final int? completionTokens;
  final int? totalTokens;

  /// Micro-USD, provider-reported; null = unreported.
  final int? costUsdMicros;
  final DateTime? slotStart;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final DateTime? createdAt;
}

final class AiEngineStatus {
  const AiEngineStatus({
    required this.enabled,
    required this.providerConfigured,
    required this.provider,
    required this.intervalMinutes,
    required this.batchSize,
    required this.dailyTokenCap,
    required this.staleHours,
    required this.promptVersion,
    required this.leadsTotal,
    required this.leadsAssessed,
    required this.leadsPendingAssessment,
    required this.suggestionsPending,
    required this.suggestionsApproved,
    required this.suggestionsRejected,
    required this.runsTotal,
    required this.runsSucceeded,
    required this.runsPartial,
    required this.runsFailed,
    required this.runsSkipped,
    required this.tokensTodayCounted,
    required this.sent,
    this.model,
    this.providerReason,
    this.nextRunAt,
    this.lastRun,
    this.runningRun,
    this.tokensTodayReported,
    this.costTodayUsdMicros,
    this.tokensAllTimeReported,
    this.costAllTimeUsdMicros,
  });

  /// Scheduler enabled in the backend process.
  final bool enabled;
  final bool providerConfigured;
  final String provider;
  final String? model;
  final String? providerReason;
  final int intervalMinutes;
  final int batchSize;
  final int dailyTokenCap;
  final int staleHours;
  final String promptVersion;
  final DateTime? nextRunAt;
  final AiEngineRun? lastRun;
  final AiEngineRun? runningRun;
  final int leadsTotal;
  final int leadsAssessed;
  final int leadsPendingAssessment;
  final int suggestionsPending;
  final int suggestionsApproved;
  final int suggestionsRejected;
  final int runsTotal;
  final int runsSucceeded;
  final int runsPartial;
  final int runsFailed;
  final int runsSkipped;

  /// Tokens counted against today's cap (unreported calls count at
  /// a reserve estimate server-side).
  final int tokensTodayCounted;
  final int? tokensTodayReported;
  final int? costTodayUsdMicros;
  final int? tokensAllTimeReported;
  final int? costAllTimeUsdMicros;

  /// Always false: the engine never sends anything.
  final bool sent;
}

final class SuggestionServicePotential {
  const SuggestionServicePotential({
    required this.slug,
    required this.potential,
    required this.rationale,
    required this.confidence,
  });
  final String slug;

  /// Fit estimate 0..100, never a price.
  final int potential;
  final String rationale;
  final int confidence;
}

final class SuggestionEvidence {
  const SuggestionEvidence({required this.field, required this.detail});
  final String field;
  final String detail;
}

/// One validated reassessment suggestion awaiting (or past) a human
/// decision. Approving applies internal effects only.
final class AiSuggestion {
  const AiSuggestion({
    required this.id,
    required this.leadId,
    required this.selectionReason,
    required this.status,
    required this.currentStatus,
    required this.suggestedStatus,
    required this.score,
    required this.confidence,
    required this.summary,
    required this.nextAction,
    required this.nextActionDueInDays,
    required this.servicePotential,
    required this.negotiationApproach,
    required this.risks,
    required this.evidence,
    required this.promptVersion,
    required this.appliedStatus,
    this.businessName,
    this.model,
    this.totalTokens,
    this.costUsdMicros,
    this.latencyMs,
    this.decidedAt,
    this.decisionNote,
    this.createdTaskId,
    this.createdAt,
  });
  final String id;
  final String leadId;
  final String? businessName;

  /// new | changed | stale.
  final String selectionReason;

  /// pending | approved | rejected | superseded.
  final String status;
  final String currentStatus;
  final String suggestedStatus;

  /// Opportunity score 0..100.
  final int score;

  /// Model confidence 0..100.
  final int confidence;
  final String summary;
  final String nextAction;
  final int nextActionDueInDays;
  final List<SuggestionServicePotential> servicePotential;
  final String negotiationApproach;
  final List<String> risks;
  final List<SuggestionEvidence> evidence;
  final String? model;
  final String promptVersion;
  final int? totalTokens;
  final int? costUsdMicros;
  final int? latencyMs;
  final DateTime? decidedAt;
  final String? decisionNote;

  /// True when approval actually moved the lead's pipeline status.
  final bool appliedStatus;

  /// Internal follow-up task created by approval, when any.
  final String? createdTaskId;
  final DateTime? createdAt;

  bool get isPending => status == 'pending';
}

abstract final class SuggestionStatuses {
  static const all = ['pending', 'approved', 'rejected', 'superseded'];
}

/// One-shot engine payload: status + recent runs + pending queue.
final class AiEngineOverview {
  const AiEngineOverview({
    required this.status,
    required this.runs,
    required this.suggestions,
    required this.sent,
  });
  final AiEngineStatus status;
  final List<AiEngineRun> runs;
  final List<AiSuggestion> suggestions;

  /// Always false.
  final bool sent;
}

/// Result of approving/rejecting a suggestion. [sent] is always
/// false: approval never sends anything externally.
final class AiDecision {
  const AiDecision({
    required this.suggestion,
    required this.leadStatus,
    required this.sent,
  });
  final AiSuggestion suggestion;

  /// Lead pipeline status after the decision.
  final String leadStatus;
  final bool sent;
}

/// Manual "Run now" acknowledgement; the cycle runs asynchronously.
final class AiTrigger {
  const AiTrigger({
    required this.accepted,
    required this.trigger,
    required this.message,
  });
  final bool accepted;
  final String trigger;
  final String message;
}

final class AiUsageTotals {
  const AiUsageTotals({
    required this.calls,
    required this.succeeded,
    required this.failed,
    required this.costReportedCalls,
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
    this.costUsdMicros,
  });
  final int calls;
  final int succeeded;
  final int failed;
  final int? promptTokens;
  final int? completionTokens;
  final int? totalTokens;

  /// Micro-USD; null when no provider call reported cost.
  final int? costUsdMicros;
  final int costReportedCalls;
}

/// Provider configuration status (never carries any secret) plus
/// workspace usage totals.
final class AiProviderStatus {
  const AiProviderStatus({
    required this.provider,
    required this.configured,
    required this.promptVersion,
    required this.usage,
    this.baseUrl,
    this.model,
    this.reason,
  });

  /// nine_router when configured, unavailable otherwise.
  final String provider;
  final bool configured;
  final String? baseUrl;
  final String? model;

  /// Why AI is disabled and how to enable it, when unavailable.
  final String? reason;
  final String promptVersion;
  final AiUsageTotals usage;
}

/// One draft awaiting approval in the AI center overview.
final class AiApprovalDraft {
  const AiApprovalDraft({
    required this.id,
    required this.leadId,
    required this.channel,
    required this.status,
    required this.generationSource,
    this.businessName,
    this.createdAt,
  });
  final String id;
  final String leadId;
  final String? businessName;
  final String channel;
  final String status;
  final String generationSource;
  final DateTime? createdAt;
}

/// AI center overview (`GET /ai/overview`, `{data:{...}}`
/// envelope): draft approval queue, analysis-job counts and the
/// prompt versions in use. The endpoint returns exactly these
/// sections; provider/usage figures live on their own endpoints.
final class AiCenterOverview {
  const AiCenterOverview({
    required this.awaitingApprovalCount,
    required this.recentDrafts,
    required this.jobsQueued,
    required this.jobsRunning,
    required this.jobsSucceeded,
    required this.jobsFailed,
    required this.promptVersionsInUse,
  });
  final int awaitingApprovalCount;
  final List<AiApprovalDraft> recentDrafts;
  final int jobsQueued;
  final int jobsRunning;
  final int jobsSucceeded;
  final int jobsFailed;
  final List<String> promptVersionsInUse;
}

/// Workspace lead-analysis coverage counts.
final class AnalysisCoverage {
  const AnalysisCoverage({
    required this.totalLeads,
    required this.analyzedLeads,
    required this.remainingLeads,
    required this.inFlightLeads,
    required this.failedLeads,
    required this.jobsQueued,
    required this.jobsRunning,
    required this.jobsSucceeded,
    required this.jobsFailed,
  });
  final int totalLeads;
  final int analyzedLeads;
  final int remainingLeads;
  final int inFlightLeads;

  /// Leads with a failed job and no successful analysis yet.
  final int failedLeads;
  final int jobsQueued;
  final int jobsRunning;
  final int jobsSucceeded;
  final int jobsFailed;
}

/// Whole-workspace analysis-coverage summary
/// (`GET /api/v1/analysis-coverage`, `analysis_coverage.view`):
/// real row counts over all leads, country/segment buckets,
/// recent failures and the shared token-budget state. Distinct
/// from [AnalysisCoverage] (`/ai/analysis/coverage` job counts).
final class AnalysisCoverageSummary {
  const AnalysisCoverageSummary({
    required this.analysisVersion,
    required this.enabled,
    required this.aiConfigured,
    required this.concurrency,
    required this.maxAttempts,
    required this.staleDays,
    required this.totalLeads,
    required this.complete,
    required this.queued,
    required this.running,
    required this.incomplete,
    required this.failed,
    required this.missing,
    required this.coveragePercent,
    required this.byCountry,
    required this.bySegment,
    required this.recentFailures,
    required this.tokensTodayCoverage,
    required this.tokensTodayShared,
    required this.dailyTokenCapCoverage,
    required this.dailyTokenCapShared,
    required this.attemptsLastHour,
    required this.completesLastHour,
    required this.throughputPerMinLastHour,
    required this.rateLimitPerMin,
    required this.rabbitmqTransport,
    this.lastCompletedAt,
    this.nextRetryAt,
    this.avgLatencyMsLastHour,
    this.p95LatencyMsLastHour,
  });
  final String analysisVersion;
  final bool enabled;
  final bool aiConfigured;
  final int concurrency;
  final int maxAttempts;
  final int staleDays;
  final int totalLeads;
  final int complete;
  final int queued;
  final int running;

  /// Retrying with backoff (server alias `retrying`).
  final int incomplete;
  final int failed;
  final int missing;
  final double coveragePercent;
  final List<CoverageBucket> byCountry;
  final List<CoverageBucket> bySegment;
  final List<CoverageFailure> recentFailures;
  final int tokensTodayCoverage;
  final int tokensTodayShared;
  final int dailyTokenCapCoverage;
  final int dailyTokenCapShared;
  final int attemptsLastHour;
  final int completesLastHour;
  final double throughputPerMinLastHour;
  final int rateLimitPerMin;
  final bool rabbitmqTransport;
  final DateTime? lastCompletedAt;
  final DateTime? nextRetryAt;
  final double? avgLatencyMsLastHour;
  final double? p95LatencyMsLastHour;
}

/// One country/segment slice of the coverage summary.
final class CoverageBucket {
  const CoverageBucket({
    required this.key,
    required this.total,
    required this.complete,
    required this.queued,
    required this.running,
    required this.incomplete,
    required this.failed,
    required this.missing,
    required this.coveragePercent,
  });
  final String key;
  final int total;
  final int complete;
  final int queued;
  final int running;
  final int incomplete;
  final int failed;
  final int missing;
  final double coveragePercent;
}

/// One recent coverage failure, exactly as the server reports it.
final class CoverageFailure {
  const CoverageFailure({
    required this.leadId,
    required this.status,
    required this.attempts,
    this.businessName,
    this.countryCode,
    this.lastError,
    this.nextRetryAt,
    this.updatedAt,
  });
  final String leadId;
  final String status;
  final int attempts;
  final String? businessName;
  final String? countryCode;
  final String? lastError;
  final DateTime? nextRetryAt;
  final DateTime? updatedAt;
}

/// Result of the coverage enqueue sweep (inserted = newly queued
/// missing leads, requeued = changed/stale leads queued again).
final class CoverageEnqueueResult {
  const CoverageEnqueueResult({required this.inserted, required this.requeued});
  final int inserted;
  final int requeued;
}

/// One analysis batch with live progress and provider usage.
final class AnalysisBatch {
  const AnalysisBatch({
    required this.id,
    required this.status,
    required this.force,
    required this.batchLimit,
    required this.concurrencyCap,
    required this.promptVersion,
    required this.totalLeads,
    required this.enqueuedCount,
    required this.skippedAlreadyAnalyzed,
    required this.skippedInFlight,
    required this.queued,
    required this.running,
    required this.succeeded,
    required this.failed,
    required this.usageCalls,
    this.usageTotalTokens,
    this.usageCostUsdMicros,
    this.createdAt,
    this.updatedAt,
  });
  final String id;

  /// empty | in_progress | completed | completed_with_failures.
  final String status;
  final bool force;
  final int batchLimit;
  final int concurrencyCap;
  final String promptVersion;
  final int totalLeads;
  final int enqueuedCount;
  final int skippedAlreadyAnalyzed;
  final int skippedInFlight;
  final int queued;
  final int running;
  final int succeeded;
  final int failed;
  final int usageCalls;

  /// Null when the provider reported no token totals / cost.
  final int? usageTotalTokens;
  final int? usageCostUsdMicros;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// One provider usage event (tokens/cost only as reported).
final class AiUsageEvent {
  const AiUsageEvent({
    required this.id,
    required this.provider,
    required this.operation,
    required this.status,
    this.leadId,
    this.model,
    this.promptVersion,
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
    this.costUsdMicros,
    this.latencyMs,
    this.errorCode,
    this.createdAt,
  });
  final String id;
  final String provider;
  final String operation;
  final String status;
  final String? leadId;
  final String? model;
  final String? promptVersion;
  final int? promptTokens;
  final int? completionTokens;
  final int? totalTokens;
  final int? costUsdMicros;
  final int? latencyMs;
  final String? errorCode;
  final DateTime? createdAt;
}

/// Per-workspace AI token budget (`GET /ai/budget`,;
/// `{data:{...}}`). Null caps mean uncapped (still
/// ledgered); null reported cost means the provider reported
/// none — unknown, never zero. Live-only, never cached.
final class AiBudget {
  const AiBudget({
    required this.configured,
    required this.enabled,
    this.dailyTokenCap,
    this.monthlyTokenCap,
    this.dailyCostCapMicros,
    this.monthlyCostCapMicros,
    this.effectiveDailyTokenCap,
    this.effectiveMonthlyTokenCap,
    this.envDailyTokenCap,
    this.envMonthlyTokenCap,
    required this.fallbackModels,
    this.maxFallbackAttempts,
    this.dailyTokensUsed,
    this.monthlyTokensUsed,
    this.dailyTokensRemaining,
    this.monthlyTokensRemaining,
    this.dailyCostMicros,
    this.monthlyCostMicros,
    this.blockedAttemptsToday,
    this.blockedAttemptsThisMonth,
    this.injectionFlaggedToday,
    this.piiRedactionsToday,
    this.outputRejectedToday,
    this.fallbackUsedToday,
    required this.byOperationThisMonth,
    required this.recentDecisions,
  });
  final bool configured;

  /// Kill switch: false refuses every AI call for the workspace.
  final bool enabled;
  final int? dailyTokenCap;
  final int? monthlyTokenCap;
  final int? dailyCostCapMicros;
  final int? monthlyCostCapMicros;
  final int? effectiveDailyTokenCap;
  final int? effectiveMonthlyTokenCap;
  final int? envDailyTokenCap;
  final int? envMonthlyTokenCap;
  final List<String> fallbackModels;
  final int? maxFallbackAttempts;
  final int? dailyTokensUsed;
  final int? monthlyTokensUsed;
  final int? dailyTokensRemaining;
  final int? monthlyTokensRemaining;
  final int? dailyCostMicros;
  final int? monthlyCostMicros;
  final int? blockedAttemptsToday;
  final int? blockedAttemptsThisMonth;
  final int? injectionFlaggedToday;
  final int? piiRedactionsToday;
  final int? outputRejectedToday;
  final int? fallbackUsedToday;
  final List<AiBudgetOperationUsage> byOperationThisMonth;
  final List<AiBudgetDecision> recentDecisions;
}

final class AiBudgetOperationUsage {
  const AiBudgetOperationUsage({
    this.operation,
    this.calls,
    this.tokens,
    this.blocked,
  });
  final String? operation;
  final int? calls;
  final int? tokens;
  final int? blocked;
}

/// One guardrail decision audit row. Lead ids are staff data:
/// live-only, never cached.
final class AiBudgetDecision {
  const AiBudgetDecision({
    this.id,
    this.leadId,
    this.operation,
    this.decision,
    required this.signals,
    this.model,
    this.promptVersion,
    this.detail,
    this.createdAt,
  });
  final String? id;
  final String? leadId;
  final String? operation;
  final String? decision;
  final List<String> signals;
  final String? model;
  final String? promptVersion;
  final String? detail;
  final DateTime? createdAt;
}

/// Full replacement input for `PUT /ai/budget`
/// (`ai.budgets.manage` + fresh step-up). Null caps = uncapped.
final class AiBudgetInput {
  const AiBudgetInput({
    required this.enabled,
    this.dailyTokenCap,
    this.monthlyTokenCap,
    this.dailyCostCapMicros,
    this.monthlyCostCapMicros,
    required this.fallbackModels,
    required this.maxFallbackAttempts,
  });
  final bool enabled;
  final int? dailyTokenCap;
  final int? monthlyTokenCap;
  final int? dailyCostCapMicros;
  final int? monthlyCostCapMicros;
  final List<String> fallbackModels;
  final int maxFallbackAttempts;
}
