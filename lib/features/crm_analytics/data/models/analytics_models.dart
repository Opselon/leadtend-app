import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';

abstract final class AnalyticsModels {
  static ExecutiveSummary executiveSummary(JsonMap json) =>
      ExecutiveSummary(json);
  static Coverage coverage(JsonMap json) => Coverage(json);
  static List<FunnelRow> funnel(JsonMap json) =>
      json.nestedList('items').map(FunnelRow.new).toList(growable: false);

  /// Revenue read model may be wrapped in `{data: {...}}`.
  static JsonMap revenue(JsonMap json) {
    final data = json.nested('data');
    return data.isEmpty ? json : data;
  }
}
