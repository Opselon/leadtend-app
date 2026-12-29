import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';

/// Staff insights port (wave 49). Each read needs its own exact
/// backend RBAC key; the backend enforces RBAC + workspace
/// isolation and this client only renders what it is given.
/// Nothing here is cached on device.
abstract interface class InsightsRepository {
  /// `GET /search` (`search.view`); limit clamps server-side 1–50.
  Future<Result<GlobalSearchResult>> globalSearch({
    required String query,
    int limit = 20,
  });

  /// `GET /revenue/summary` (`revenue.view`).
  Future<Result<RevenueSummary>> revenueSummary();

  /// `GET /tasks/upcoming` (`tasks.view`): open tasks due soonest.
  /// The server has no offset here — load-more raises the limit.
  Future<Result<UpcomingTasks>> upcomingTasks({int limit = 20});

  /// `GET /geo/summary` (`geo.view`), workspace counts only; the
  /// app never asks for per-lead coordinates.
  Future<Result<GeoSummary>> geoSummary({int limit = 50});

  /// `GET /graph` (`graph.view`); limit caps each node type.
  Future<Result<RelationshipGraph>> relationshipGraph({int limit = 100});

  /// `GET /discovery/status` (`discovery.view`), read-only.
  Future<Result<DiscoveryStatus>> discoveryStatus();

  /// `GET /integrations/status` (`integrations.view`), no secrets.
  Future<Result<IntegrationsStatus>> integrationsStatus();
}
