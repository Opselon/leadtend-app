import 'package:leadtend_app/core/domain/json_record.dart';

/// Staff insights & global search (wave 49). Every entity wraps the
/// backend's documented JSON object verbatim (Wave6ObjectResponse
/// `data`, GlobalSearchResponse, TaskListResponse); a missing field
/// stays null and the UI shows an honest empty state — nothing is
/// invented or summed client-side.

/// One global-search hit (`GET /search`, `search.view`). The server
/// only includes kinds the caller may view (leads need `leads.view`,
/// accounts `accounts.view`, contacts `contacts.view`).
final class SearchHit {
  const SearchHit(this.fields);
  final JsonMap fields;

  String get id => fields.str('id') ?? '';
  String get kind => fields.str('kind') ?? '';
  String get title => fields.str('title') ?? 'Untitled';
  String? get subtitle => fields.str('subtitle');
  DateTime? get updatedAt => fields.date('updated_at');
}

final class GlobalSearchResult {
  const GlobalSearchResult(this.fields);
  final JsonMap fields;

  String get query => fields.str('query') ?? '';
  List<SearchHit> get items =>
      fields.nestedList('items').map(SearchHit.new).toList(growable: false);
}

/// One revenue category of `GET /revenue/summary` (`revenue.view`).
/// Categories are strictly separated server-side and never summed.
final class RevenueCategory {
  const RevenueCategory(this.fields);
  final JsonMap fields;

  int? get amountUsd => fields.integer('amount_usd');
  String? get basis => fields.str('basis');
  int? count(String key) => fields.integer(key);
}

final class RevenueSummary {
  const RevenueSummary(this.fields);
  final JsonMap fields;

  String get currency => fields.str('currency') ?? 'USD';
  RevenueCategory get potential => RevenueCategory(fields.nested('potential'));
  RevenueCategory get forecast => RevenueCategory(fields.nested('forecast'));
  RevenueCategory get contracted =>
      RevenueCategory(fields.nested('contracted'));
  RevenueCategory get collected => RevenueCategory(fields.nested('collected'));
}

/// One upcoming task (`GET /tasks/upcoming`, `tasks.view`): open
/// tasks due soonest, scoped to the caller's assignment.
final class UpcomingTask {
  const UpcomingTask(this.fields);
  final JsonMap fields;

  String get id => fields.str('id') ?? '';
  String get title => fields.str('title') ?? 'Untitled task';
  DateTime? get dueAt => fields.date('due_at');
  String? get leadId => fields.str('lead_id');
  String? get notes => fields.str('notes');
  DateTime? get completedAt => fields.date('completed_at');
}

final class UpcomingTasks {
  const UpcomingTasks(this.fields);
  final JsonMap fields;

  List<UpcomingTask> get items =>
      fields.nestedList('items').map(UpcomingTask.new).toList(growable: false);
  int get total => fields.integer('total') ?? 0;
  int get limit => fields.integer('limit') ?? 0;
}

/// One geo count row of `GET /geo/summary` (`geo.view`).
final class GeoCountRow {
  const GeoCountRow(this.fields);
  final JsonMap fields;

  String? get countryCode => fields.str('country_code');
  String? get city => fields.str('city');
  String? get industry => fields.str('industry');
  int get leadCount => fields.integer('lead_count') ?? 0;
}

final class GeoSummary {
  const GeoSummary(this.fields);
  final JsonMap fields;

  List<GeoCountRow> get byCountry => fields
      .nestedList('by_country')
      .map(GeoCountRow.new)
      .toList(growable: false);
  List<GeoCountRow> get byCity =>
      fields.nestedList('by_city').map(GeoCountRow.new).toList(growable: false);
  List<GeoCountRow> get industryDensity => fields
      .nestedList('industry_density')
      .map(GeoCountRow.new)
      .toList(growable: false);
  int? get coordinatesInRetention => fields.integer('coordinates_in_retention');
  String? get basis => fields.str('basis');
}

/// Relationship graph (`GET /graph`, `graph.view`): nodes and edges
/// over leads/accounts/contacts/opportunities/decision-makers. The
/// server caps each node type at the requested limit.
final class GraphNode {
  const GraphNode(this.fields);
  final JsonMap fields;

  String get id => fields.str('id') ?? '';
  String get type => fields.str('type') ?? '';
  String get label => fields.str('label') ?? 'Untitled';
  String? get subtitle => fields.str('subtitle');
}

final class GraphEdge {
  const GraphEdge(this.fields);
  final JsonMap fields;

  String get source => fields.str('source') ?? '';
  String get target => fields.str('target') ?? '';
  String get type => fields.str('type') ?? '';
  String? get label => fields.str('label');
}

final class RelationshipGraph {
  const RelationshipGraph(this.fields);
  final JsonMap fields;

  List<GraphNode> get nodes =>
      fields.nestedList('nodes').map(GraphNode.new).toList(growable: false);
  List<GraphEdge> get edges =>
      fields.nestedList('edges').map(GraphEdge.new).toList(growable: false);

  /// Node counts by type, in first-seen order.
  Map<String, int> get nodeCountsByType {
    final counts = <String, int>{};
    for (final node in nodes) {
      counts[node.type] = (counts[node.type] ?? 0) + 1;
    }
    return counts;
  }

  String labelOf(String id) {
    for (final node in nodes) {
      if (node.id == id) return node.label;
    }
    return 'Unknown';
  }
}

/// One recorded discovery run (`GET /discovery/status`,
/// `discovery.view`). Read-only: discovery runs on the operator
/// scheduler; there is no trigger endpoint.
final class DiscoveryRun {
  const DiscoveryRun(this.fields);
  final JsonMap fields;

  String? get status => fields.str('status');
  String? get sliceLabel => fields.str('slice_label');
  String? get city => fields.str('city');
  String? get countryCode => fields.str('country_code');
  String? get categoryQuery => fields.str('category_query');
  int? get candidatesSeen => fields.integer('candidates_seen');
  int? get qualified => fields.integer('qualified');
  int? get leadsAdded => fields.integer('leads_added');
  DateTime? get startedAt => fields.date('started_at');
  DateTime? get finishedAt => fields.date('finished_at');
  String? get error => fields.str('error');
}

final class DiscoveryStatus {
  const DiscoveryStatus(this.fields);
  final JsonMap fields;

  bool get configured => fields.boolean('configured') ?? false;
  bool get running => fields.boolean('running') ?? false;
  String? get basis => fields.str('basis');
  int? get intervalHours => fields.integer('interval_hours');
  DateTime? get nextRunAt => fields.date('next_run_at');
  DiscoveryRun? get latestRun {
    final run = fields.nested('latest_run');
    return run.isEmpty ? null : DiscoveryRun(run);
  }

  List<DiscoveryRun> get recentRuns => fields
      .nestedList('recent_runs')
      .map(DiscoveryRun.new)
      .toList(growable: false);
  JsonMap get totals => fields.nested('totals');
  JsonMap get coverage => fields.nested('coverage');
  List<JsonMap> get errors => fields.nestedList('errors');
  int get slicesCovered => fields.nestedList('slices_covered').length;
}

/// Integration configuration status (`GET /integrations/status`,
/// `integrations.view`). The server returns no secrets; the app
/// renders status only.
final class IntegrationsStatus {
  const IntegrationsStatus(this.fields);
  final JsonMap fields;

  JsonMap get database => fields.nested('database');
  JsonMap get redis => fields.nested('redis');
  JsonMap get placesProvider => fields.nested('places_provider');
  JsonMap get aiProvider => fields.nested('ai_provider');
  JsonMap get publicContactForm => fields.nested('public_contact_form');
}

/// Per-provider discovery spend budget (`GET /discovery/budget`,
/// `discovery.view`, wave 76). Providers are the governed places
/// sources (`google_places`, `geoapify`); a null cap means
/// uncapped for that window (still ledgered), a null unit price
/// means cost is unknown — never shown as $0. [budgetFieldsKnown]
/// is false when the server omitted a budget key entirely, so the
/// UI never edits blind from a partial payload. Live-only, never
/// cached.
final class DiscoveryProviderBudget {
  const DiscoveryProviderBudget({
    this.provider,
    this.configured,
    this.enabled,
    this.dailyUnitCap,
    this.monthlyUnitCap,
    this.effectiveDailyUnitCap,
    this.effectiveMonthlyUnitCap,
    this.envDailyUnitCap,
    this.envMonthlyUnitCap,
    this.unitCostMicros,
    this.dailyUnitsUsed,
    this.monthlyUnitsUsed,
    this.dailyUnitsRemaining,
    this.monthlyUnitsRemaining,
    this.dailyEstimatedCostMicros,
    this.monthlyEstimatedCostMicros,
    this.unpricedEntriesThisMonth,
    this.blockedAttemptsToday,
    this.blockedAttemptsThisMonth,
    required this.budgetFieldsKnown,
  });
  final String? provider;

  /// False when no workspace budget row exists yet (server
  /// defaults apply); null when the server did not say.
  final bool? configured;

  /// Kill switch: false refuses every provider call.
  final bool? enabled;
  final int? dailyUnitCap;
  final int? monthlyUnitCap;
  final int? effectiveDailyUnitCap;
  final int? effectiveMonthlyUnitCap;
  final int? envDailyUnitCap;
  final int? envMonthlyUnitCap;

  /// Operator-configured price of one unit in micro-USD.
  final int? unitCostMicros;
  final int? dailyUnitsUsed;
  final int? monthlyUnitsUsed;
  final int? dailyUnitsRemaining;
  final int? monthlyUnitsRemaining;

  /// Null when unpriced: unknown cost, never an invented figure.
  final int? dailyEstimatedCostMicros;
  final int? monthlyEstimatedCostMicros;
  final int? unpricedEntriesThisMonth;
  final int? blockedAttemptsToday;
  final int? blockedAttemptsThisMonth;

  /// True only when every replaceable budget key was present in
  /// the payload (values may be null = uncapped/unpriced).
  final bool budgetFieldsKnown;

  bool get canEdit =>
      provider != null &&
      provider!.isNotEmpty &&
      enabled != null &&
      budgetFieldsKnown;
}

final class DiscoveryBudgetOverview {
  const DiscoveryBudgetOverview({required this.providers, this.basis});
  final List<DiscoveryProviderBudget> providers;
  final String? basis;
}

/// Full replacement input for `PUT /discovery/budget/{provider}`
/// (`discovery.manage` + fresh step-up). Null caps = uncapped;
/// null unit price = cost unknown.
final class DiscoveryBudgetInput {
  const DiscoveryBudgetInput({
    required this.enabled,
    this.dailyUnitCap,
    this.monthlyUnitCap,
    this.unitCostMicros,
  });
  final bool enabled;
  final int? dailyUnitCap;
  final int? monthlyUnitCap;
  final int? unitCostMicros;
}

/// One append-only cost-ledger row (`GET /discovery/cost-ledger`,
/// `discovery.view`). Blocked rows carry their block reason and
/// never count against caps; estimated cost is null when no unit
/// price was configured. Actor/run ids are staff data: live-only,
/// never cached.
final class DiscoveryCostLedgerEntry {
  const DiscoveryCostLedgerEntry({
    this.id,
    this.provider,
    this.operation,
    this.source,
    this.units,
    this.unitCostMicros,
    this.estimatedCostMicros,
    this.status,
    this.blockReason,
    this.sliceLabel,
    this.createdAt,
    this.settledAt,
  });
  final String? id;
  final String? provider;
  final String? operation;
  final String? source;
  final int? units;
  final int? unitCostMicros;
  final int? estimatedCostMicros;

  /// reserved | succeeded | failed | blocked_budget.
  final String? status;

  /// kill_switch | daily_cap | monthly_cap on blocked rows.
  final String? blockReason;
  final String? sliceLabel;
  final DateTime? createdAt;
  final DateTime? settledAt;
}

/// Per-discovery-run cost rollup from the same ledger payload.
/// Estimated cost is null when no settled entry was priced.
final class DiscoveryRunCost {
  const DiscoveryRunCost({
    this.sliceLabel,
    this.provider,
    this.units,
    this.estimatedCostMicros,
    this.blockedAttempts,
    this.lastEntryAt,
  });
  final String? sliceLabel;
  final String? provider;
  final int? units;
  final int? estimatedCostMicros;
  final int? blockedAttempts;
  final DateTime? lastEntryAt;
}

final class DiscoveryCostLedger {
  const DiscoveryCostLedger({
    required this.entries,
    required this.perRun,
    this.basis,
  });
  final List<DiscoveryCostLedgerEntry> entries;
  final List<DiscoveryRunCost> perRun;
  final String? basis;
}
