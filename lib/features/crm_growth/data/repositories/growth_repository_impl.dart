import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_growth/data/datasources/growth_remote_datasource.dart';
import 'package:leadtend_app/features/crm_growth/data/models/growth_models.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/domain/repositories/growth_repository.dart';

/// Live-only: triage submissions are pre-tenant PII and are never
/// written to the offline cache.
final class GrowthRepositoryImpl implements GrowthRepository {
  const GrowthRepositoryImpl(this._remote);
  final GrowthRemoteDataSource _remote;

  @override
  Future<Result<Page<ContactSubmission>>> submissions({
    String? status,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.submissions(
      status: status,
      search: search,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(GrowthModels.submissionPage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ContactSubmission>> submission(String id) async {
    final result = await _remote.submission(id);
    return result.fold((json) => Ok(GrowthModels.submission(json)), Err.new);
  }

  @override
  Future<Result<ContactSubmission>> markSubmissionRead(String id) async {
    final result = await _remote.markSubmissionRead(id);
    return result.fold((json) => Ok(GrowthModels.submission(json)), Err.new);
  }

  @override
  Future<Result<ContactSubmission>> archiveSubmission(String id) async {
    final result = await _remote.archiveSubmission(id);
    return result.fold((json) => Ok(GrowthModels.submission(json)), Err.new);
  }

  @override
  Future<Result<ConvertResult>> convertSubmission(
    String id,
    ConvertDraft draft,
  ) async {
    final result = await _remote.convertSubmission(
      id,
      GrowthModels.convertBody(draft),
    );
    return result.fold((json) => Ok(GrowthModels.convertResult(json)), Err.new);
  }

  @override
  Future<Result<Page<SavedSegment>>> segments({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.segments(limit: limit, offset: offset);
    return result.fold((json) => Ok(GrowthModels.segmentPage(json)), Err.new);
  }

  @override
  Future<Result<SavedSegment>> segment(String id) async {
    final result = await _remote.segment(id);
    return result.fold((json) => Ok(GrowthModels.segment(json)), Err.new);
  }

  @override
  Future<Result<SavedSegment>> createSegment(SegmentDraft draft) async {
    final result = await _remote.createSegment(GrowthModels.segmentBody(draft));
    return result.fold((json) => Ok(GrowthModels.segment(json)), Err.new);
  }

  @override
  Future<Result<SavedSegment>> updateSegment(
    String id,
    SegmentDraft draft,
  ) async {
    final result = await _remote.updateSegment(
      id,
      GrowthModels.segmentBody(draft),
    );
    return result.fold((json) => Ok(GrowthModels.segment(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteSegment(String id) => _remote.deleteSegment(id);

  @override
  Future<Result<Page<SegmentLead>>> executeSegment(
    String id, {
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.executeSegment(
      id,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(GrowthModels.segmentLeadPage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<SegmentLead>>> applySegment(
    String id, {
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.applySegment(id, {
      'limit': limit,
      'offset': offset,
    });
    return result.fold(
      (json) => Ok(GrowthModels.segmentLeadPage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<SenderProfile>>> senderProfiles({String? channel}) async {
    final result = await _remote.senderProfiles(channel: channel);
    return result.fold(
      (json) => Ok(GrowthModels.senderProfileList(json)),
      Err.new,
    );
  }

  @override
  Future<Result<SenderProfile>> createSenderProfile(
    SenderProfileDraft draft,
  ) async {
    final result = await _remote.createSenderProfile(
      GrowthModels.senderProfileBody(draft),
    );
    return result.fold((json) => Ok(GrowthModels.senderProfile(json)), Err.new);
  }

  @override
  Future<Result<SenderProfile>> updateSenderProfile(
    String id,
    SenderProfileDraft draft,
  ) async {
    final result = await _remote.updateSenderProfile(
      id,
      GrowthModels.senderProfileBody(draft),
    );
    return result.fold((json) => Ok(GrowthModels.senderProfile(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteSenderProfile(String id) =>
      _remote.deleteSenderProfile(id);
}
