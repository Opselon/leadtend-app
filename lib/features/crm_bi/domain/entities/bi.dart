import 'package:leadtend_app/core/domain/json_record.dart';

/// BI / KPI / usage read models (backend contract issue #58,
/// docs/bi/metric-catalog.md in leadgen-crm-platform, PR #126).
///
/// Binding semantics: unavailable is never zero. A KPI whose source
/// cannot compute renders `value == null` with
/// `dataStatus == 'missing'`; a forecast with insufficient history
/// renders `available == false`. Money metrics are USD minor units.
final class BiMetric {
  const BiMetric(this.fields);
  final JsonMap fields;
  String get key => fields.str('key') ?? '';
  String get label => fields.str('label') ?? key;
  String? get source => fields.str('source');
  String? get kind => fields.str('kind');
  String? get category => fields.str('category');
  String? get calculation => fields.str('calculation');
  List<String> get dimensions => fields.stringList('dimensions');
  String? get currency => fields.str('currency');
  bool get hasDayDimension => dimensions.contains('day');
}

final class KpiDefinition {
  const KpiDefinition(this.fields);
  final JsonMap fields;
  String get id => fields.str('id') ?? '';
  String get key => fields.str('key') ?? '';
  String get name => fields.str('name') ?? key;
  String? get description => fields.str('description');
  String get unit => fields.str('unit') ?? '';
  String? get direction => fields.str('direction');
  double? get targetValue => fields.decimal('target_value');
  double? get warningThreshold => fields.decimal('warning_threshold');
  int? get periodDays => fields.integer('period_days');
  bool get isActive => fields.boolean('is_active') ?? true;
  String? get numerator => fields.nested('formula').str('numerator');
  String? get denominator => fields.nested('formula').str('denominator');

  /// Formula multiplier; null means the server default (1).
  double? get scale => fields.nested('formula').decimal('scale');
  DateTime? get createdAt => fields.date('created_at');
  DateTime? get updatedAt => fields.date('updated_at');
}

/// GET /kpis page: every definition (active AND inactive),
/// server-ordered by key, capped at the requested limit.
final class KpiDefinitionList {
  const KpiDefinitionList(this.fields);
  final JsonMap fields;
  List<KpiDefinition> get items =>
      fields.nestedList('items').map(KpiDefinition.new).toList(growable: false);
  int get total => fields.integer('total') ?? items.length;
  int get inactiveCount => items.where((d) => !d.isActive).length;
}

/// One persisted KPI snapshot from GET /kpis/{id}/history.
/// Snapshots accumulate only from real computations server-side;
/// [value] is null when that period's data was missing — render
/// unavailable, never a fabricated zero.
final class KpiSnapshot {
  const KpiSnapshot(this.fields);
  final JsonMap fields;
  String get id => fields.str('id') ?? '';
  DateTime? get periodStart => fields.date('period_start');
  DateTime? get periodEnd => fields.date('period_end');
  double? get value => fields.decimal('value');
  double? get numerator => fields.decimal('numerator');
  double? get denominator => fields.decimal('denominator');
  int? get sampleSize => fields.integer('sample_size');
  String get dataStatus => fields.str('data_status') ?? 'missing';
  DateTime? get computedAt => fields.date('computed_at');
  bool get isMissing => value == null || dataStatus == 'missing';
}

/// Paginated snapshot history, newest period first (server order).
final class KpiHistory {
  const KpiHistory(this.fields);
  final JsonMap fields;
  String get definitionId => fields.str('definition_id') ?? '';
  List<KpiSnapshot> get items =>
      fields.nestedList('items').map(KpiSnapshot.new).toList(growable: false);
  int get total => fields.integer('total') ?? items.length;
}

final class KpiValue {
  const KpiValue(this.fields);
  final JsonMap fields;
  KpiDefinition get definition => KpiDefinition(fields.nested('definition'));

  /// Null when [dataStatus] is `missing` — render unavailable,
  /// never a fabricated zero.
  double? get value => fields.decimal('value');
  double? get previousValue => fields.decimal('previous_value');
  double? get deltaPct => fields.decimal('delta_pct');
  int? get sampleSize => fields.integer('sample_size');
  String get dataStatus => fields.str('data_status') ?? 'missing';
  String get targetStatus => fields.str('target_status') ?? 'missing';
  DateTime? get periodStart => fields.date('period_start');
  DateTime? get periodEnd => fields.date('period_end');
  bool get isMissing => value == null || dataStatus == 'missing';
}

final class KpiLibraryItem {
  const KpiLibraryItem(this.fields);
  final JsonMap fields;
  String get key => fields.str('key') ?? '';
  String get name => fields.str('name') ?? key;
  String? get category => fields.str('category');
  String? get description => fields.str('description');
  String get unit => fields.str('unit') ?? '';
  double? get suggestedTarget => fields.decimal('suggested_target');

  /// Non-null when the template cannot be calculated from workspace
  /// data; instantiating it returns 422 with this reason.
  String? get unavailableReason => fields.str('unavailable_reason');
  bool get isAvailable => unavailableReason == null;
}

final class BiSeriesPoint {
  const BiSeriesPoint(this.fields);
  final JsonMap fields;
  String get day => fields.str('day') ?? '';
  double get value => fields.decimal('value') ?? 0;
}

final class BiSeries {
  const BiSeries(this.fields);
  final JsonMap fields;
  String get metric => fields.str('metric') ?? '';
  int? get windowDays => fields.integer('window_days');
  double? get total => fields.decimal('total');
  List<BiSeriesPoint> get points => fields
      .nestedList('points')
      .map(BiSeriesPoint.new)
      .toList(growable: false);
}

final class BiForecast {
  const BiForecast(this.fields);
  final JsonMap fields;
  String get metric => fields.str('metric') ?? '';

  /// False when history is insufficient — forecast fields are then
  /// null/empty and must render as unavailable, not zeros.
  bool get available => fields.boolean('available') ?? false;
  String? get method => fields.str('method');
  int? get historyDays => fields.integer('history_days');
  int? get pointsUsed => fields.integer('points_used');
  int? get horizonDays => fields.integer('horizon_days');
  double? get rSquared => fields.decimal('r_squared');
  String? get confidence => fields.str('confidence');
  List<String> get assumptions => fields.stringList('assumptions');
  List<BiSeriesPoint> get forecast => fields
      .nestedList('forecast')
      .map(BiSeriesPoint.new)
      .toList(growable: false);
}

final class BiDashboard {
  const BiDashboard(this.fields);
  final JsonMap fields;
  String get id => fields.str('id') ?? '';
  String get name => fields.str('name') ?? 'Dashboard';

  /// `private` (owner-only) or `workspace` (shared).
  String get visibility => fields.str('visibility') ?? 'private';
  JsonMap get layout => fields.nested('layout');
  List<String> get metricKeys => layout.stringList('metric_keys');
  String? get ownerUserId => fields.str('owner_user_id');
  JsonMap get filters => fields.nested('filters');
  DateTime? get createdAt => fields.date('created_at');
  DateTime? get updatedAt => fields.date('updated_at');
}

final class BiReport {
  const BiReport(this.fields);
  final JsonMap fields;
  String get id => fields.str('id') ?? '';
  String get name => fields.str('name') ?? 'Report';
  List<String> get metricKeys => fields.stringList('metric_keys');
  int? get periodDays => fields.integer('period_days');
  String get format => fields.str('format') ?? 'csv';
  String? get scheduleCron => fields.str('schedule_cron');
  String get visibility => fields.str('visibility') ?? 'private';
  bool get isActive => fields.boolean('is_active') ?? true;
  DateTime? get nextRunAt => fields.date('next_run_at');
  DateTime? get lastRunAt => fields.date('last_run_at');
}

final class BiReportRun {
  const BiReportRun(this.fields);
  final JsonMap fields;
  String get id => fields.str('id') ?? '';
  String get status => fields.str('status') ?? 'unknown';
  int? get rowCount => fields.integer('row_count');
  String? get error => fields.str('error');
  DateTime? get startedAt => fields.date('started_at');
  DateTime? get finishedAt => fields.date('finished_at');
}

final class UsageBucket {
  const UsageBucket(this.fields);
  final JsonMap fields;
  String get key => fields.str('key') ?? '';
  int get events => fields.integer('events') ?? 0;
  int get quantity => fields.integer('quantity') ?? 0;
}

final class UsageSummary {
  const UsageSummary(this.fields);
  final JsonMap fields;

  /// `workspace` (staff) or `own` (customer own-account).
  String get scope => fields.str('scope') ?? 'own';
  int? get windowDays => fields.integer('window_days');
  int? get activeUsers => fields.integer('active_users');
  int? get totalEvents => fields.integer('total_events');
  List<UsageBucket> get byEventType => fields
      .nestedList('by_event_type')
      .map(UsageBucket.new)
      .toList(growable: false);
  List<UsageBucket> get byFeature => fields
      .nestedList('by_feature')
      .map(UsageBucket.new)
      .toList(growable: false);
  int? get leadsCreated => fields.integer('leads_created');
  int? get activitiesCreated => fields.integer('activities_created');
  int? get orders => fields.integer('orders');
  int? get ordersPaid => fields.integer('orders_paid');
  int? get aiEvents => fields.integer('ai_events');
  int? get aiTokens => fields.integer('ai_tokens');
  int? get providerUnits => fields.integer('provider_units');
  int? get mediaAssets => fields.integer('media_assets');

  /// Null when byte size is not tracked — missing, not zero.
  int? get storageBytes => fields.integer('storage_bytes');
  List<String> get missingDimensions => fields.stringList('missing_dimensions');
}
