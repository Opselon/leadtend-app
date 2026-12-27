import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';

/// Staff growth port: contact triage, saved segments, sender
/// profiles. Every call is permission-gated server-side
/// (contact_submissions.* / segments.* / sender_profiles.* in the
/// backend rbac_guard; triage additionally requires the platform
/// workspace). The UI mirrors the same keys and never fetches what
/// the session cannot see. Submission PII is never cached offline.
abstract interface class GrowthRepository {
  Future<Result<Page<ContactSubmission>>> submissions({
    String? status,
    String? search,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<ContactSubmission>> submission(String id);
  Future<Result<ContactSubmission>> markSubmissionRead(String id);
  Future<Result<ContactSubmission>> archiveSubmission(String id);
  Future<Result<ConvertResult>> convertSubmission(
    String id,
    ConvertDraft draft,
  );

  Future<Result<Page<SavedSegment>>> segments({int limit = 50, int offset = 0});
  Future<Result<SavedSegment>> segment(String id);
  Future<Result<SavedSegment>> createSegment(SegmentDraft draft);
  Future<Result<SavedSegment>> updateSegment(String id, SegmentDraft draft);
  Future<Result<void>> deleteSegment(String id);

  /// POST /saved-segments/{id}/execute (pagination in query).
  Future<Result<Page<SegmentLead>>> executeSegment(
    String id, {
    int limit = 50,
    int offset = 0,
  });

  /// POST /saved-segments/{id}/apply (pagination in body). Same
  /// server semantics as execute; used for subsequent pages.
  Future<Result<Page<SegmentLead>>> applySegment(
    String id, {
    int limit = 50,
    int offset = 0,
  });

  Future<Result<List<SenderProfile>>> senderProfiles({String? channel});
  Future<Result<SenderProfile>> createSenderProfile(SenderProfileDraft draft);
  Future<Result<SenderProfile>> updateSenderProfile(
    String id,
    SenderProfileDraft draft,
  );
  Future<Result<void>> deleteSenderProfile(String id);
}
