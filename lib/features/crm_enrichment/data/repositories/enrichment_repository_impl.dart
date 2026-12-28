import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_enrichment/data/datasources/enrichment_remote_datasource.dart';
import 'package:leadtend_app/features/crm_enrichment/data/models/enrichment_models.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/repositories/enrichment_repository.dart';

final class EnrichmentRepositoryImpl implements EnrichmentRepository {
  const EnrichmentRepositoryImpl(this._remote);
  final EnrichmentRemoteDataSource _remote;

  @override
  Future<Result<EnrichmentCoverage>> coverage() async {
    final result = await _remote.coverage();
    return result.fold((json) => Ok(EnrichmentModels.coverage(json)), Err.new);
  }

  @override
  Future<Result<Page<DecisionMaker>>> decisionMakers({
    String? leadId,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.decisionMakers(
      leadId: leadId,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(
        EnrichmentModels.decisionMakerPage(json, limit: limit, offset: offset),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<Page<RelationshipEdge>>> edges({
    String? type,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.edges(
      type: type,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) =>
          Ok(EnrichmentModels.edgePage(json, limit: limit, offset: offset)),
      Err.new,
    );
  }

  @override
  Future<Result<GenerateEdgesResult>> generateEdges({int? maxEdges}) async {
    final result = await _remote.generateEdges(
      EnrichmentModels.generateEdgesBody(maxEdges),
    );
    return result.fold(
      (json) => Ok(EnrichmentModels.generateEdgesResult(json)),
      Err.new,
    );
  }

  @override
  Future<Result<LeadAudit>> leadAudit(String leadId) async {
    final result = await _remote.leadAudit(leadId);
    return result.fold((json) => Ok(EnrichmentModels.leadAudit(json)), Err.new);
  }

  @override
  Future<Result<EnrichmentRun>> createRun({
    List<String>? leadIds,
    int? limit,
  }) async {
    final result = await _remote.createRun(
      EnrichmentModels.createRunBody(leadIds: leadIds, limit: limit),
    );
    return result.fold((json) => Ok(EnrichmentModels.run(json)), Err.new);
  }

  @override
  Future<Result<EnrichmentRun>> run(String id) async {
    final result = await _remote.run(id);
    return result.fold((json) => Ok(EnrichmentModels.run(json)), Err.new);
  }
}
