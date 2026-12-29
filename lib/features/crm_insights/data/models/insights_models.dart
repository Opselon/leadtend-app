import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';

/// Anti-corruption mappers: Wave6ObjectResponse wraps its read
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
}
