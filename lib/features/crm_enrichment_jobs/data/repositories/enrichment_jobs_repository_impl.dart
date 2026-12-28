import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/data/datasources/enrichment_jobs_remote_datasource.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/data/models/enrichment_job_models.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/repositories/enrichment_jobs_repository.dart';

final class EnrichmentJobsRepositoryImpl implements EnrichmentJobsRepository {
  const EnrichmentJobsRepositoryImpl(this._remote);
  final EnrichmentJobsRemoteDataSource _remote;

  @override
  Future<Result<EnrichmentJobPage>> list({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.list(
      status: status,
      limit: limit,
      offset: offset,
    );
    return result.fold((json) => Ok(EnrichmentJobModels.page(json)), Err.new);
  }

  @override
  Future<Result<EnrichmentJob>> create(EnrichmentJobInput input) async {
    final result = await _remote.create(EnrichmentJobModels.createBody(input));
    return result.fold(
      (json) => Ok(EnrichmentJobModels.dataJob(json)),
      Err.new,
    );
  }

  @override
  Future<Result<EnrichmentJob>> patch(
    String id,
    EnrichmentJobPatch patch,
  ) async {
    final result = await _remote.patch(
      id,
      EnrichmentJobModels.patchBody(patch),
    );
    return result.fold(
      (json) => Ok(EnrichmentJobModels.dataJob(json)),
      Err.new,
    );
  }
}
