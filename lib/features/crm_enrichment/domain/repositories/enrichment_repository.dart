import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';

/// Staff enrichment port (7 backend operations). Reads are gated by
/// `enrichment.view`, writes by `enrichment.run` in the backend
/// rbac_guard; the UI mirrors the same keys and fetches nothing
/// without them. The separate `enrichment_jobs.*` queue operations
/// are deliberately not wired in this slice. Staff data is never
/// cached offline.
abstract interface class EnrichmentRepository {
  Future<Result<EnrichmentCoverage>> coverage();
  Future<Result<Page<DecisionMaker>>> decisionMakers({
    String? leadId,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Page<RelationshipEdge>>> edges({
    String? type,
    int limit = 50,
    int offset = 0,
  });

  /// Idempotent competitor-edge generation from stored records.
  /// [maxEdges] is clamped server-side to 1..5000.
  Future<Result<GenerateEdgesResult>> generateEdges({int? maxEdges});
  Future<Result<LeadAudit>> leadAudit(String leadId);

  /// Creates a run (202): with no [leadIds] the whole workspace is
  /// considered, bounded by [limit] (clamped 1..1000, default 500).
  /// Competitor edges are also generated server-side in the same
  /// transaction; audit jobs drain asynchronously afterwards.
  Future<Result<EnrichmentRun>> createRun({List<String>? leadIds, int? limit});
  Future<Result<EnrichmentRun>> run(String id);
}
