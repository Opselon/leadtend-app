import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';

/// Anti-corruption mappers: OpenAPI DTOs -> domain entities.
/// Bare typed objects everywhere except `GET /ai/overview`
/// (`{data:{...}}`); lists are `{items,total,limit,offset}`.
/// Missing fields stay null; nothing is invented.
abstract final class AiModels {
  static AiEngineRun engineRun(JsonMap json) => AiEngineRun(
    id: json.str('id') ?? '',
    trigger: json.str('trigger') ?? '',
    status: json.str('status') ?? '',
    reason: json.str('reason'),
    batchSize: json.integer('batch_size') ?? 0,
    leadsSelected: json.integer('leads_selected') ?? 0,
    leadsSucceeded: json.integer('leads_succeeded') ?? 0,
    leadsFailed: json.integer('leads_failed') ?? 0,
    promptVersion: json.str('prompt_version') ?? '',
    model: json.str('model'),
    promptTokens: json.integer('prompt_tokens'),
    completionTokens: json.integer('completion_tokens'),
    totalTokens: json.integer('total_tokens'),
    costUsdMicros: json.integer('cost_usd_micros'),
    slotStart: json.date('slot_start'),
    startedAt: json.date('started_at'),
    finishedAt: json.date('finished_at'),
    createdAt: json.date('created_at'),
  );

  static AiEngineRun? _runOrNull(Object? value) =>
      value is Map ? engineRun(asJsonMap(value)) : null;

  static AiEngineStatus engineStatus(JsonMap json) => AiEngineStatus(
    enabled: json.boolean('enabled') ?? false,
    providerConfigured: json.boolean('provider_configured') ?? false,
    provider: json.str('provider') ?? '',
    model: json.str('model'),
    providerReason: json.str('provider_reason'),
    intervalMinutes: json.integer('interval_minutes') ?? 0,
    batchSize: json.integer('batch_size') ?? 0,
    dailyTokenCap: json.integer('daily_token_cap') ?? 0,
    staleHours: json.integer('stale_hours') ?? 0,
    promptVersion: json.str('prompt_version') ?? '',
    nextRunAt: json.date('next_run_at'),
    lastRun: _runOrNull(json['last_run']),
    runningRun: _runOrNull(json['running_run']),
    leadsTotal: json.integer('leads_total') ?? 0,
    leadsAssessed: json.integer('leads_assessed') ?? 0,
    leadsPendingAssessment: json.integer('leads_pending_assessment') ?? 0,
    suggestionsPending: json.integer('suggestions_pending') ?? 0,
    suggestionsApproved: json.integer('suggestions_approved') ?? 0,
    suggestionsRejected: json.integer('suggestions_rejected') ?? 0,
    runsTotal: json.integer('runs_total') ?? 0,
    runsSucceeded: json.integer('runs_succeeded') ?? 0,
    runsPartial: json.integer('runs_partial') ?? 0,
    runsFailed: json.integer('runs_failed') ?? 0,
    runsSkipped: json.integer('runs_skipped') ?? 0,
    tokensTodayCounted: json.integer('tokens_today_counted') ?? 0,
    tokensTodayReported: json.integer('tokens_today_reported'),
    costTodayUsdMicros: json.integer('cost_today_usd_micros'),
    tokensAllTimeReported: json.integer('tokens_all_time_reported'),
    costAllTimeUsdMicros: json.integer('cost_all_time_usd_micros'),
    sent: json.boolean('sent') ?? false,
  );

  static AiSuggestion suggestion(JsonMap json) => AiSuggestion(
    id: json.str('id') ?? '',
    leadId: json.str('lead_id') ?? '',
    businessName: json.str('business_name'),
    selectionReason: json.str('selection_reason') ?? '',
    status: json.str('status') ?? '',
    currentStatus: json.str('current_status') ?? '',
    suggestedStatus: json.str('suggested_status') ?? '',
    score: json.integer('score') ?? 0,
    confidence: json.integer('confidence') ?? 0,
    summary: json.str('summary') ?? '',
    nextAction: json.str('next_action') ?? '',
    nextActionDueInDays: json.integer('next_action_due_in_days') ?? 0,
    servicePotential: json
        .nestedList('service_potential')
        .map(
          (item) => SuggestionServicePotential(
            slug: item.str('slug') ?? '',
            potential: item.integer('potential') ?? 0,
            rationale: item.str('rationale') ?? '',
            confidence: item.integer('confidence') ?? 0,
          ),
        )
        .toList(),
    negotiationApproach: json.str('negotiation_approach') ?? '',
    risks: json.stringList('risks'),
    evidence: json
        .nestedList('evidence')
        .map(
          (item) => SuggestionEvidence(
            field: item.str('field') ?? '',
            detail: item.str('detail') ?? '',
          ),
        )
        .toList(),
    model: json.str('model'),
    promptVersion: json.str('prompt_version') ?? '',
    totalTokens: json.integer('total_tokens'),
    costUsdMicros: json.integer('cost_usd_micros'),
    latencyMs: json.integer('latency_ms'),
    decidedAt: json.date('decided_at'),
    decisionNote: json.str('decision_note'),
    appliedStatus: json.boolean('applied_status') ?? false,
    createdTaskId: json.str('created_task_id'),
    createdAt: json.date('created_at'),
  );

  static AiEngineOverview engineOverview(JsonMap json) => AiEngineOverview(
    status: engineStatus(json.nested('status')),
    runs: json.nestedList('runs').map(engineRun).toList(),
    suggestions: json.nestedList('suggestions').map(suggestion).toList(),
    sent: json.boolean('sent') ?? false,
  );

  static Page<AiEngineRun> engineRunPage(JsonMap json) => Page(
    items: json.nestedList('items').map(engineRun).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static Page<AiSuggestion> suggestionPage(JsonMap json) => Page(
    items: json.nestedList('items').map(suggestion).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static JsonMap decisionBody(String? note) => {'note': ?note};

  static AiDecision decision(JsonMap json) => AiDecision(
    suggestion: suggestion(json.nested('suggestion')),
    leadStatus: json.str('lead_status') ?? '',
    sent: json.boolean('sent') ?? false,
  );

  static AiTrigger trigger(JsonMap json) => AiTrigger(
    accepted: json.boolean('accepted') ?? false,
    trigger: json.str('trigger') ?? '',
    message: json.str('message') ?? '',
  );

  static AiProviderStatus providerStatus(JsonMap json) {
    final usage = json.nested('usage');
    return AiProviderStatus(
      provider: json.str('provider') ?? '',
      configured: json.boolean('configured') ?? false,
      baseUrl: json.str('base_url'),
      model: json.str('model'),
      reason: json.str('reason'),
      promptVersion: json.str('prompt_version') ?? '',
      usage: AiUsageTotals(
        calls: usage.integer('calls') ?? 0,
        succeeded: usage.integer('succeeded') ?? 0,
        failed: usage.integer('failed') ?? 0,
        promptTokens: usage.integer('prompt_tokens'),
        completionTokens: usage.integer('completion_tokens'),
        totalTokens: usage.integer('total_tokens'),
        costUsdMicros: usage.integer('cost_usd_micros'),
        costReportedCalls: usage.integer('cost_reported_calls') ?? 0,
      ),
    );
  }

  static AiUsageEvent usageEvent(JsonMap json) => AiUsageEvent(
    id: json.str('id') ?? '',
    provider: json.str('provider') ?? '',
    operation: json.str('operation') ?? '',
    status: json.str('status') ?? '',
    leadId: json.str('lead_id'),
    model: json.str('model'),
    promptVersion: json.str('prompt_version'),
    promptTokens: json.integer('prompt_tokens'),
    completionTokens: json.integer('completion_tokens'),
    totalTokens: json.integer('total_tokens'),
    costUsdMicros: json.integer('cost_usd_micros'),
    latencyMs: json.integer('latency_ms'),
    errorCode: json.str('error_code'),
    createdAt: json.date('created_at'),
  );

  static Page<AiUsageEvent> usagePage(JsonMap json) => Page(
    items: json.nestedList('items').map(usageEvent).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// data envelope: `{data: {approval_queue, analysis_jobs,
  /// prompt_versions_in_use}}` (verified against the backend
  /// `ai_overview_data` query, not just the OpenAPI description).
  static AiCenterOverview centerOverview(JsonMap json) {
    final data = json['data'] is Map ? json.nested('data') : json;
    final queue = data.nested('approval_queue');
    final jobs = data.nested('analysis_jobs');
    return AiCenterOverview(
      awaitingApprovalCount: queue.integer('awaiting_approval_count') ?? 0,
      recentDrafts: queue
          .nestedList('recent')
          .map(
            (item) => AiApprovalDraft(
              id: item.str('id') ?? '',
              leadId: item.str('lead_id') ?? '',
              businessName: item.str('business_name'),
              channel: item.str('channel') ?? '',
              status: item.str('status') ?? '',
              generationSource: item.str('generation_source') ?? '',
              createdAt: item.date('created_at'),
            ),
          )
          .toList(),
      jobsQueued: jobs.integer('queued') ?? 0,
      jobsRunning: jobs.integer('running') ?? 0,
      jobsSucceeded: jobs.integer('succeeded') ?? 0,
      jobsFailed: jobs.integer('failed') ?? 0,
      promptVersionsInUse: data.stringList('prompt_versions_in_use'),
    );
  }

  static AnalysisCoverage analysisCoverage(JsonMap json) => AnalysisCoverage(
    totalLeads: json.integer('total_leads') ?? 0,
    analyzedLeads: json.integer('analyzed_leads') ?? 0,
    remainingLeads: json.integer('remaining_leads') ?? 0,
    inFlightLeads: json.integer('in_flight_leads') ?? 0,
    failedLeads: json.integer('failed_leads') ?? 0,
    jobsQueued: json.integer('jobs_queued') ?? 0,
    jobsRunning: json.integer('jobs_running') ?? 0,
    jobsSucceeded: json.integer('jobs_succeeded') ?? 0,
    jobsFailed: json.integer('jobs_failed') ?? 0,
  );

  static CoverageBucket _bucket(JsonMap json) => CoverageBucket(
    key: json.str('key') ?? '',
    total: json.integer('total') ?? 0,
    complete: json.integer('complete') ?? 0,
    queued: json.integer('queued') ?? 0,
    running: json.integer('running') ?? 0,
    incomplete: json.integer('incomplete') ?? 0,
    failed: json.integer('failed') ?? 0,
    missing: json.integer('missing') ?? 0,
    coveragePercent: json.decimal('coverage_percent') ?? 0,
  );

  static CoverageFailure _failure(JsonMap json) => CoverageFailure(
    leadId: json.str('lead_id') ?? '',
    status: json.str('status') ?? '',
    attempts: json.integer('attempts') ?? 0,
    businessName: json.str('business_name'),
    countryCode: json.str('country_code'),
    lastError: json.str('last_error'),
    nextRetryAt: json.date('next_retry_at'),
    updatedAt: json.date('updated_at'),
  );

  static AnalysisCoverageSummary coverageSummary(JsonMap json) =>
      AnalysisCoverageSummary(
        analysisVersion: json.str('analysis_version') ?? '',
        enabled: json.boolean('enabled') ?? false,
        aiConfigured: json.boolean('ai_configured') ?? false,
        concurrency: json.integer('concurrency') ?? 0,
        maxAttempts: json.integer('max_attempts') ?? 0,
        staleDays: json.integer('stale_days') ?? 0,
        totalLeads: json.integer('total_leads') ?? 0,
        complete: json.integer('complete') ?? 0,
        queued: json.integer('queued') ?? 0,
        running: json.integer('running') ?? 0,
        incomplete: json.integer('incomplete') ?? 0,
        failed: json.integer('failed') ?? 0,
        missing: json.integer('missing') ?? 0,
        coveragePercent: json.decimal('coverage_percent') ?? 0,
        byCountry: asJsonMapList(json['by_country']).map(_bucket).toList(),
        bySegment: asJsonMapList(json['by_segment']).map(_bucket).toList(),
        recentFailures: asJsonMapList(json['recent_failures'])
            .map(_failure)
            .toList(),
        tokensTodayCoverage: json.integer('tokens_today_coverage') ?? 0,
        tokensTodayShared: json.integer('tokens_today_shared') ?? 0,
        dailyTokenCapCoverage: json.integer('daily_token_cap_coverage') ?? 0,
        dailyTokenCapShared: json.integer('daily_token_cap_shared') ?? 0,
        attemptsLastHour: json.integer('attempts_last_hour') ?? 0,
        completesLastHour: json.integer('completes_last_hour') ?? 0,
        throughputPerMinLastHour:
            json.decimal('throughput_per_min_last_hour') ?? 0,
        rateLimitPerMin: json.integer('rate_limit_per_min') ?? 0,
        rabbitmqTransport: json.boolean('rabbitmq_transport') ?? false,
        lastCompletedAt: json.date('last_completed_at'),
        nextRetryAt: json.date('next_retry_at'),
        avgLatencyMsLastHour: json.decimal('avg_latency_ms_last_hour'),
        p95LatencyMsLastHour: json.decimal('p95_latency_ms_last_hour'),
      );

  static CoverageEnqueueResult coverageEnqueue(JsonMap json) =>
      CoverageEnqueueResult(
        inserted: json.integer('inserted') ?? 0,
        requeued: json.integer('requeued') ?? 0,
      );

  static AnalysisBatch analysisBatch(JsonMap json) => AnalysisBatch(
    id: json.str('id') ?? '',
    status: json.str('status') ?? '',
    force: json.boolean('force') ?? false,
    batchLimit: json.integer('batch_limit') ?? 0,
    concurrencyCap: json.integer('concurrency_cap') ?? 0,
    promptVersion: json.str('prompt_version') ?? '',
    totalLeads: json.integer('total_leads') ?? 0,
    enqueuedCount: json.integer('enqueued_count') ?? 0,
    skippedAlreadyAnalyzed: json.integer('skipped_already_analyzed') ?? 0,
    skippedInFlight: json.integer('skipped_in_flight') ?? 0,
    queued: json.integer('queued') ?? 0,
    running: json.integer('running') ?? 0,
    succeeded: json.integer('succeeded') ?? 0,
    failed: json.integer('failed') ?? 0,
    usageCalls: json.integer('usage_calls') ?? 0,
    usageTotalTokens: json.integer('usage_total_tokens'),
    usageCostUsdMicros: json.integer('usage_cost_usd_micros'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static Page<AnalysisBatch> analysisBatchPage(JsonMap json) => Page(
    items: json.nestedList('items').map(analysisBatch).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static JsonMap startBatchBody({
    int? batchLimit,
    int? concurrencyCap,
    bool? force,
  }) => {
    'batch_limit': ?batchLimit,
    'concurrency_cap': ?concurrencyCap,
    'force': ?force,
  };

  /// Budget overview: `{data:{...}}` envelope. Missing
  /// figures stay null (unknown), never invented as zero.
  static AiBudget budget(JsonMap json) {
    final r = json.nested('data').isEmpty ? json : json.nested('data');
    return AiBudget(
      configured: r.boolean('configured') ?? false,
      enabled: r.boolean('enabled') ?? true,
      dailyTokenCap: r.integer('daily_token_cap'),
      monthlyTokenCap: r.integer('monthly_token_cap'),
      dailyCostCapMicros: r.integer('daily_cost_cap_micros'),
      monthlyCostCapMicros: r.integer('monthly_cost_cap_micros'),
      effectiveDailyTokenCap: r.integer('effective_daily_token_cap'),
      effectiveMonthlyTokenCap: r.integer('effective_monthly_token_cap'),
      envDailyTokenCap: r.integer('env_daily_token_cap'),
      envMonthlyTokenCap: r.integer('env_monthly_token_cap'),
      fallbackModels: r.stringList('fallback_models'),
      maxFallbackAttempts: r.integer('max_fallback_attempts'),
      dailyTokensUsed: r.integer('daily_tokens_used'),
      monthlyTokensUsed: r.integer('monthly_tokens_used'),
      dailyTokensRemaining: r.integer('daily_tokens_remaining'),
      monthlyTokensRemaining: r.integer('monthly_tokens_remaining'),
      dailyCostMicros: r.integer('daily_cost_micros'),
      monthlyCostMicros: r.integer('monthly_cost_micros'),
      blockedAttemptsToday: r.integer('blocked_attempts_today'),
      blockedAttemptsThisMonth: r.integer('blocked_attempts_this_month'),
      injectionFlaggedToday: r.integer('injection_flagged_today'),
      piiRedactionsToday: r.integer('pii_redactions_today'),
      outputRejectedToday: r.integer('output_rejected_today'),
      fallbackUsedToday: r.integer('fallback_used_today'),
      byOperationThisMonth: r
          .nestedList('by_operation_this_month')
          .map(
            (o) => AiBudgetOperationUsage(
              operation: o.str('operation'),
              calls: o.integer('calls'),
              tokens: o.integer('tokens'),
              blocked: o.integer('blocked'),
            ),
          )
          .toList(growable: false),
      recentDecisions: r
          .nestedList('recent_decisions')
          .map(
            (d) => AiBudgetDecision(
              id: d.str('id'),
              leadId: d.str('lead_id'),
              operation: d.str('operation'),
              decision: d.str('decision'),
              signals: d.stringList('signals'),
              model: d.str('model'),
              promptVersion: d.str('prompt_version'),
              detail: d.str('detail'),
              createdAt: d.date('created_at'),
            ),
          )
          .toList(growable: false),
    );
  }

  /// Full-replacement PUT body; null caps are sent explicitly
  /// (uncapped), never omitted into a partial update.
  static JsonMap budgetBody(AiBudgetInput input) => {
    'enabled': input.enabled,
    'daily_token_cap': input.dailyTokenCap,
    'monthly_token_cap': input.monthlyTokenCap,
    'daily_cost_cap_micros': input.dailyCostCapMicros,
    'monthly_cost_cap_micros': input.monthlyCostCapMicros,
    'fallback_models': input.fallbackModels,
    'max_fallback_attempts': input.maxFallbackAttempts,
  };
}
