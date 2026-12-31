import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

final class LeadsRemoteDataSource {
  const LeadsRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/leads',
    query: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (status != null && status.isNotEmpty) 'status': status,
      if (segment != null && segment.isNotEmpty) 'segment': segment,
      if (country != null && country.isNotEmpty) 'country': country,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<Result<JsonMap>> get(String id) => _api.getMap('/api/v1/leads/$id');

  Future<Result<JsonMap>> patch(String id, JsonMap body) =>
      _api.patchMap('/api/v1/leads/$id', body: body);

  Future<Result<JsonMap>> activities(String id) =>
      _api.getMap('/api/v1/leads/$id/activities');

  Future<Result<JsonMap>> addActivity(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/activities', body: body);

  // Lead subresource reads. Endpoint paths only; permission gating is
  // server-side RBAC and mirrored in the UI capability checks.
  Future<Result<JsonMap>> brief(String id) =>
      _api.getMap('/api/v1/leads/$id/brief');

  Future<Result<JsonMap>> intelligence(String id) =>
      _api.getMap('/api/v1/leads/$id/intelligence');

  Future<Result<JsonMap>> drafts(String id) =>
      _api.getMap('/api/v1/leads/$id/drafts');

  Future<Result<JsonMap>> proposals(String id) =>
      _api.getMap('/api/v1/leads/$id/proposals');

  // Single proposal draft (proposals.view + lead-scope check).
  Future<Result<JsonMap>> proposalDraft(String proposalId) =>
      _api.getMap('/api/v1/proposal-drafts/$proposalId');

  Future<Result<JsonMap>> negotiation(String id) =>
      _api.getMap('/api/v1/leads/$id/negotiation');

  Future<Result<JsonMap>> negotiationHistory(String id) =>
      _api.getMap('/api/v1/leads/$id/negotiation/history');

  Future<Result<JsonMap>> negotiationEvents(String id) =>
      _api.getMap('/api/v1/leads/$id/negotiation/events');

  Future<Result<JsonMap>> tags(String id) =>
      _api.getMap('/api/v1/leads/$id/tags');

  Future<Result<JsonMap>> competitors(String id) =>
      _api.getMap('/api/v1/leads/$id/competitors');

  Future<Result<JsonMap>> serviceMatches(String id) =>
      _api.getMap('/api/v1/leads/$id/service-matches');

  Future<Result<JsonMap>> analysisPoints(String id) =>
      _api.getMap('/api/v1/leads/$id/analysis-points');

  Future<Result<JsonMap>> analysisJobs(String id) =>
      _api.getMap('/api/v1/leads/$id/analysis/jobs');

  //: printable proposal HTML (proposals.view in
  // rbac_guard; handler also scope-checks the lead) fetched as
  // bytes so the session cookie and verbatim error envelope
  // apply, and analysis-point delete (fields.lead.ai.update).
  Future<Result<List<int>>> printProposal(String proposalId) => _api.getBytes(
    '/api/v1/proposal-drafts/$proposalId/print',
    accept: 'text/html',
  );

  Future<Result<void>> deleteAnalysisPoint(String leadId, String pointId) =>
      _api.deleteVoid('/api/v1/leads/$leadId/analysis-points/$pointId');

  // Lead subresource writes. Every endpoint/payload verified against
  // the backend OpenAPI; approval never sends (no send endpoint used).
  Future<Result<JsonMap>> decideDraft(String draftId, JsonMap body) =>
      _api.patchMap('/api/v1/message-drafts/$draftId', body: body);

  Future<Result<JsonMap>> editDraft(String draftId, JsonMap body) => _api
      .patchMap('/api/v1/approval-center/message_draft/$draftId', body: body);

  Future<Result<JsonMap>> decideProposal(
    String proposalId,
    bool approve,
    JsonMap body,
  ) => _api.postMap(
    '/api/v1/proposal-drafts/$proposalId/${approve ? 'approve' : 'reject'}',
    body: body,
  );

  Future<Result<JsonMap>> editProposal(String proposalId, JsonMap body) =>
      _api.patchMap(
        '/api/v1/approval-center/proposal_draft/$proposalId',
        body: body,
      );

  Future<Result<JsonMap>> allTags() =>
      _api.getMap('/api/v1/tags', query: {'limit': 200, 'offset': 0});

  Future<Result<JsonMap>> createTag(JsonMap body) =>
      _api.postMap('/api/v1/tags', body: body);

  Future<Result<void>> assignTag(String leadId, JsonMap body) =>
      _api.postVoid('/api/v1/leads/$leadId/tags', body: body);

  Future<Result<void>> unassignTag(String leadId, String tagId) =>
      _api.deleteVoid('/api/v1/leads/$leadId/tags/$tagId');

  Future<Result<JsonMap>> competitorSuggestions(String leadId) =>
      _api.getMap('/api/v1/leads/$leadId/competitors/suggestions');

  Future<Result<JsonMap>> linkCompetitor(String leadId, JsonMap body) =>
      _api.postMap('/api/v1/leads/$leadId/competitors', body: body);

  Future<Result<void>> unlinkCompetitor(String leadId, String linkId) =>
      _api.deleteVoid('/api/v1/leads/$leadId/competitors/$linkId');

  Future<Result<JsonMap>> updateNegotiation(String leadId, JsonMap body) =>
      _api.patchMap('/api/v1/leads/$leadId/negotiation', body: body);

  // Lead intelligence & sharing.
  Future<Result<JsonMap>> nextBestAction(String id) =>
      _api.getMap('/api/v1/leads/$id/next-best-action');

  Future<Result<JsonMap>> contextExport(String id) =>
      _api.getMap('/api/v1/leads/$id/context-export');

  Future<Result<JsonMap>> shareableAnalysis(String id) =>
      _api.getMap('/api/v1/leads/$id/shareable-analysis');

  Future<Result<JsonMap>> createShareableAnalysis(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/shareable-analysis', body: body);

  Future<Result<JsonMap>> regenerateShareableAnalysis(String id) =>
      _api.postMap('/api/v1/leads/$id/shareable-analysis/regenerate');

  Future<Result<JsonMap>> revokeShareableAnalysis(String id) =>
      _api.postMap('/api/v1/leads/$id/shareable-analysis/revoke');

  Future<Result<JsonMap>> analysisCoverage(String id) =>
      _api.getMap('/api/v1/leads/$id/analysis-coverage');

  Future<Result<JsonMap>> requeueAnalysisCoverage(String id) =>
      _api.postMap('/api/v1/leads/$id/analysis-coverage/requeue');

  // Staff lead bulk actions. Atomic server-side: an
  // unknown lead/tag/member fails the whole request (422) and
  // nothing changes. `assigned_to: null` unassigns.
  Future<Result<JsonMap>> bulkAssign(JsonMap body) =>
      _api.postMap('/api/v1/leads/bulk-assign', body: body);

  Future<Result<JsonMap>> bulkTag(JsonMap body) =>
      _api.postMap('/api/v1/leads/bulk-tag', body: body);

  Future<Result<JsonMap>> purgeExpiredCoordinates() =>
      _api.postMap('/api/v1/leads/purge-expired-coordinates');

  // Negotiation depth.
  Future<Result<JsonMap>> negotiationSession(String id) =>
      _api.getMap('/api/v1/leads/$id/negotiation/session');

  Future<Result<JsonMap>> startNegotiationSession(String id) =>
      _api.postMap('/api/v1/leads/$id/negotiation/session');

  Future<Result<JsonMap>> recordNegotiationEvent(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/negotiation/events', body: body);

  Future<Result<JsonMap>> negotiationAssist(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/negotiation/assist', body: body);

  Future<Result<JsonMap>> negotiationSimulate(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/negotiation/simulate', body: body);

  Future<Result<JsonMap>> negotiationBoard({
    String? stage,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/negotiation/board',
    query: {
      if (stage != null && stage.isNotEmpty) 'stage': stage,
      'limit': limit,
      'offset': offset,
    },
  );

  // Lead detail depth.
  Future<Result<JsonMap>> leadContactPoints(String id) =>
      _api.getMap('/api/v1/leads/$id/contact-points');

  Future<Result<JsonMap>> createLeadContactPoint(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/contact-points', body: body);

  Future<Result<JsonMap>> patchLeadContactPoint(
    String id,
    String pointId,
    JsonMap body,
  ) => _api.patchMap('/api/v1/leads/$id/contact-points/$pointId', body: body);

  Future<Result<void>> deleteLeadContactPoint(String id, String pointId) =>
      _api.deleteVoid('/api/v1/leads/$id/contact-points/$pointId');

  Future<Result<JsonMap>> leadMedia(String id) =>
      _api.getMap('/api/v1/leads/$id/media');

  Future<Result<JsonMap>> createLeadMedia(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/media', body: body);

  Future<Result<void>> deleteLeadMedia(String id, String mediaId) =>
      _api.deleteVoid('/api/v1/leads/$id/media/$mediaId');

  Future<Result<JsonMap>> leadProvenance(String id) =>
      _api.getMap('/api/v1/leads/$id/provenance');

  Future<Result<JsonMap>> analysisJob(String jobId) =>
      _api.getMap('/api/v1/analysis-jobs/$jobId');

  Future<Result<JsonMap>> runAnalysis(String leadId, {required bool rerun}) =>
      _api.postMap(
        rerun
            ? '/api/v1/leads/$leadId/analysis/rerun'
            : '/api/v1/leads/$leadId/analysis',
      );

  // Lead lifecycle + duplicate-review queue; generated drafts/proposals await approval
  // and are never sent automatically.
  Future<Result<JsonMap>> duplicateCandidates({required int limit}) =>
      _api.getMap('/api/v1/leads/duplicates', query: {'limit': limit});

  // Duplicate-review queue. Merge is step-up gated
  // server-side; scan/dismiss are not.
  Future<Result<JsonMap>> duplicateReviews({
    String? status,
    required int limit,
  }) => _api.getMap(
    '/api/v1/leads/duplicates/reviews',
    query: {'limit': limit, 'status': ?status},
  );

  Future<Result<JsonMap>> scanDuplicates() =>
      _api.postMap('/api/v1/leads/duplicates/scan');

  Future<Result<JsonMap>> dismissDuplicate(String reviewId, JsonMap body) =>
      _api.postMap('/api/v1/leads/duplicates/$reviewId/dismiss', body: body);

  Future<Result<JsonMap>> mergeDuplicate(String reviewId, JsonMap body) =>
      _api.postMap('/api/v1/leads/duplicates/$reviewId/merge', body: body);

  Future<Result<JsonMap>> importLeadsCsv(String csv) => _api.postTextMap(
    '/api/v1/leads/import',
    text: csv,
    contentType: 'text/csv',
  );

  Future<Result<JsonMap>> convertLead(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/convert', body: body);

  Future<Result<JsonMap>> generateDraft(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/drafts/generate', body: body);

  Future<Result<JsonMap>> generateProposal(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/proposals/generate', body: body);

  // Lead completion. Permission keys verified in the
  // backend rbac_guard: create leads.create, delete leads.delete
  // (soft delete into trash, restore exists since),
  // intelligence upsert intelligence.update, analysis-point
  // create fields.lead.ai.update, bulk edit leads.bulk_update.
  Future<Result<JsonMap>> createLead(JsonMap body) =>
      _api.postMap('/api/v1/leads', body: body);

  Future<Result<JsonMap>> deleteLead(String id) =>
      _api.deleteMap('/api/v1/leads/$id');

  Future<Result<JsonMap>> upsertIntelligence(String id, JsonMap body) =>
      _api.putMap('/api/v1/leads/$id/intelligence', body: body);

  Future<Result<JsonMap>> createAnalysisPoint(String id, JsonMap body) =>
      _api.postMap('/api/v1/leads/$id/analysis-points', body: body);

  Future<Result<JsonMap>> bulkUpdate(JsonMap body) =>
      _api.postMap('/api/v1/leads/bulk-update', body: body);
}
