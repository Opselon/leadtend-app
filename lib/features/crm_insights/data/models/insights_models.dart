import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';

/// Anti-corruption mappers: object-response envelope wraps its read
/// model in `data`; GlobalSearchResponse and TaskListResponse are
/// top-level. Payloads pass through verbatim — no invented fields.
abstract final class InsightsModels {
  static GlobalSearchResult globalSearch(JsonMap json) =>
      GlobalSearchResult(json);

  static RevenueSummary revenueSummary(JsonMap json) =>
      RevenueSummary(json.nested('data'));

  static UpcomingTasks upcomingTasks(JsonMap json) => UpcomingTasks(json);

  static GeoSummary geoSummary(JsonMap json) => GeoSummary(json.nested('data'));

  static RelationshipGraph relationshipGraph(JsonMap json) =>
      RelationshipGraph(json.nested('data'));

  static DiscoveryStatus discoveryStatus(JsonMap json) =>
      DiscoveryStatus(json.nested('data'));

  static IntegrationsStatus integrationsStatus(JsonMap json) =>
      IntegrationsStatus(json.nested('data'));

  static DiscoveryBudgetOverview discoveryBudget(JsonMap json) {
    final data = json.nested('data');
    return DiscoveryBudgetOverview(
      providers: data
          .nestedList('providers')
          .map(_providerBudget)
          .toList(growable: false),
      basis: data.str('basis'),
    );
  }

  static DiscoveryProviderBudget _providerBudget(JsonMap json) =>
      DiscoveryProviderBudget(
        provider: json.str('provider'),
        configured: json.boolean('configured'),
        enabled: json.boolean('enabled'),
        dailyUnitCap: json.integer('daily_unit_cap'),
        monthlyUnitCap: json.integer('monthly_unit_cap'),
        effectiveDailyUnitCap: json.integer('effective_daily_unit_cap'),
        effectiveMonthlyUnitCap: json.integer('effective_monthly_unit_cap'),
        envDailyUnitCap: json.integer('env_daily_unit_cap'),
        envMonthlyUnitCap: json.integer('env_monthly_unit_cap'),
        unitCostMicros: json.integer('unit_cost_micros'),
        dailyUnitsUsed: json.integer('daily_units_used'),
        monthlyUnitsUsed: json.integer('monthly_units_used'),
        dailyUnitsRemaining: json.integer('daily_units_remaining'),
        monthlyUnitsRemaining: json.integer('monthly_units_remaining'),
        dailyEstimatedCostMicros: json.integer('daily_estimated_cost_micros'),
        monthlyEstimatedCostMicros: json.integer(
          'monthly_estimated_cost_micros',
        ),
        unpricedEntriesThisMonth: json.integer('unpriced_entries_this_month'),
        blockedAttemptsToday: json.integer('blocked_attempts_today'),
        blockedAttemptsThisMonth: json.integer('blocked_attempts_this_month'),
        // A missing key is not the same as an explicit null,
        // and neither is a malformed value: without every
        // replaceable key present and validly typed/in range
        // the budget must never be edited from this payload,
        // or a full-replacement save could silently clear a
        // cap the client failed to decode.
        budgetFieldsKnown:
            json['enabled'] is bool &&
            _validCap(json, 'daily_unit_cap') &&
            _validCap(json, 'monthly_unit_cap') &&
            _validUnitCost(json),
      );

  static bool _validCap(JsonMap json, String key) {
    if (!json.containsKey(key)) return false;
    final value = json[key];
    return value == null || (value is int && value >= 1 && value <= 10000000);
  }

  static bool _validUnitCost(JsonMap json) {
    if (!json.containsKey('unit_cost_micros')) return false;
    final value = json['unit_cost_micros'];
    return value == null || (value is int && value >= 0 && value <= 1000000000);
  }

  static DiscoveryCostLedger discoveryCostLedger(JsonMap json) {
    final data = json.nested('data');
    return DiscoveryCostLedger(
      entries: data
          .nestedList('entries')
          .map(
            (entry) => DiscoveryCostLedgerEntry(
              id: entry.str('id'),
              provider: entry.str('provider'),
              operation: entry.str('operation'),
              source: entry.str('source'),
              units: entry.integer('units'),
              unitCostMicros: entry.integer('unit_cost_micros'),
              estimatedCostMicros: entry.integer('estimated_cost_micros'),
              status: entry.str('status'),
              blockReason: entry.str('block_reason'),
              sliceLabel: entry.str('slice_label'),
              createdAt: entry.date('created_at'),
              settledAt: entry.date('settled_at'),
            ),
          )
          .toList(growable: false),
      perRun: data
          .nestedList('per_run')
          .map(
            (run) => DiscoveryRunCost(
              sliceLabel: run.str('slice_label'),
              provider: run.str('provider'),
              units: run.integer('units'),
              estimatedCostMicros: run.integer('estimated_cost_micros'),
              blockedAttempts: run.integer('blocked_attempts'),
              lastEntryAt: run.date('last_entry_at'),
            ),
          )
          .toList(growable: false),
      basis: data.str('basis'),
    );
  }
}
