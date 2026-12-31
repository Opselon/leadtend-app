import 'package:leadtend_app/core/domain/bulk_edit.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';

abstract interface class LeadsRepository {
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Lead>> get(String id);
  Future<Result<Lead>> updateStatus(String id, String status);
  Future<Result<List<JsonRecord>>> activities(String id);
  Future<Result<void>> addActivity(String id, String kind, String body);

  // Lead subresource read views (staff only, each permission-gated
  // server-side; the UI only requests what the session may see).
  Future<Result<LeadBrief>> brief(String id);

  /// Null when the lead has no intelligence profile yet (server 404).
  Future<Result<LeadIntelligence?>> intelligence(String id);
  Future<Result<List<MessageDraft>>> drafts(String id);
  Future<Result<List<ProposalDraft>>> proposals(String id);

  /// `GET /api/v1/proposal-drafts/{id}` (`proposals.view` +
  /// server lead-scope check, 404 when missing/out of scope):
  /// one draft fetched fresh, never the list row. Live-only.
  Future<Result<ProposalDraft>> proposalDraft(String proposalId);

  /// Null when negotiation has not started for the lead (server 404).
  Future<Result<NegotiationState?>> negotiation(String id);
  Future<Result<List<NegotiationHistoryEntry>>> negotiationHistory(String id);
  Future<Result<List<NegotiationEvent>>> negotiationEvents(String id);
  Future<Result<List<LeadTag>>> tags(String id);
  Future<Result<List<CompetitorLink>>> competitors(String id);
  Future<Result<ServiceMatches>> serviceMatches(String id);
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id);

  /// `GET /api/v1/proposal-drafts/{id}/print` (`proposals.view`):
  /// printable HTML rendering, returned verbatim. Nothing is
  /// sent; the UI shows/copies it only.
  Future<Result<String>> printProposal(String proposalId);

  /// `DELETE /api/v1/leads/{id}/analysis-points/{point_id}`
  /// (`fields.lead.ai.update`, 204).
  Future<Result<void>> deleteAnalysisPoint(String leadId, String pointId);
  Future<Result<List<AnalysisJob>>> analysisJobs(String id);

  // Safe write actions (issue #10). Each maps to one real backend
  // endpoint; approval is internal only and never sends anything.
  /// `PATCH /message-drafts/{id}` with `approved`/`rejected`
  /// (`ai.drafts.update`). Never sends.
  Future<Result<void>> decideDraft(String draftId, String status);

  /// `PATCH /approval-center/message_draft/{id}` — guardrail-checked
  /// edit (`approvals.decide`).
  Future<Result<void>> editDraft(
    String draftId, {
    String? subject,
    required String body,
  });

  /// `POST /proposal-drafts/{id}/approve|reject` (`proposals.approve`).
  /// Internal approval only — never sends.
  Future<Result<void>> decideProposal(
    String proposalId, {
    required bool approve,
    String? reviewNote,
  });

  /// `PATCH /approval-center/proposal_draft/{id}` — creates a new
  /// version (`approvals.decide`). [content] round-trips verbatim.
  Future<Result<void>> editProposal(
    String proposalId, {
    required String title,
    required String pricingNote,
    required JsonMap content,
  });

  /// `GET /tags` — workspace tag catalog (`tags.view`).
  Future<Result<List<LeadTag>>> allTags();

  /// `POST /tags` (`tags.manage`).
  Future<Result<LeadTag>> createTag(String name);

  /// `POST /leads/{id}/tags` (`tags.assign`, idempotent).
  Future<Result<void>> assignTag(String leadId, String tagId);

  /// `DELETE /leads/{id}/tags/{tag_id}` (`tags.assign`).
  Future<Result<void>> unassignTag(String leadId, String tagId);

  /// `GET /leads/{id}/competitors/suggestions` (`competitors.view`).
  Future<Result<List<CompetitorSuggestion>>> competitorSuggestions(
    String leadId,
  );

  /// `POST /leads/{id}/competitors` (`competitors.manage`).
  /// Evidence is required by the backend — a link is not a guess.
  Future<Result<void>> linkCompetitor(
    String leadId, {
    required String competitorLeadId,
    required String relation,
    required String evidenceNote,
  });

  /// `DELETE /leads/{id}/competitors/{link_id}` (`competitors.manage`).
  Future<Result<void>> unlinkCompetitor(String leadId, String linkId);

  /// `PATCH /leads/{id}/negotiation` (`negotiation.update`).
  /// Omitted fields stay unchanged; empty string clears next action.
  Future<Result<void>> updateNegotiation(
    String leadId, {
    String? stage,
    String? nextAction,
    String? notes,
    String? reason,
  });

  /// `POST /leads/{id}/analysis[/rerun]` (`ai.analysis.run`) — queues
  /// a job (202); the returned job carries the honest queued state.
  Future<Result<AnalysisJob>> runAnalysis(String leadId, {required bool rerun});

  // Lead intelligence & sharing.
  /// `GET /leads/{id}/next-best-action` (`intelligence.view`).
  Future<Result<NextBestAction>> nextBestAction(String id);

  /// `GET /leads/{id}/context-export` (`intelligence.view`).
  Future<Result<LeadContextExport>> contextExport(String id);

  /// `GET /leads/{id}/shareable-analysis` (`leads.share_analysis`);
  /// null when no link was generated yet.
  Future<Result<ShareableAnalysisLink?>> shareableAnalysis(String id);

  /// `POST /leads/{id}/shareable-analysis` — create/rotate. The only
  /// response carrying `url_path`; sends nothing to anyone.
  Future<Result<ShareableAnalysisLink?>> createShareableAnalysis(
    String id, {
    int? expiresInDays,
  });

  /// `POST .../shareable-analysis/regenerate` — new report version
  /// behind the same link; `url_path` is null.
  Future<Result<ShareableAnalysisLink?>> regenerateShareableAnalysis(String id);

  /// `POST .../shareable-analysis/revoke` — token stops resolving.
  Future<Result<ShareableAnalysisLink?>> revokeShareableAnalysis(String id);

  /// `GET /leads/{id}/analysis-coverage` (`ai.analysis.view`);
  /// null when not yet enqueued.
  Future<Result<LeadAnalysisCoverage?>> analysisCoverage(String id);

  /// `POST .../analysis-coverage/requeue`
  /// (`analysis_coverage.manage`).
  Future<Result<LeadAnalysisCoverage?>> requeueAnalysisCoverage(String id);

  // Staff lead bulk actions. Atomic server-side.
  /// `POST /leads/bulk-assign` (`leads.bulk_assign`).
  /// [assignedTo] null unassigns; otherwise it must be a workspace
  /// member. Returns the exact `updated` count.
  Future<Result<int>> bulkAssign(List<String> leadIds, String? assignedTo);

  /// `POST /leads/bulk-tag` (`leads.bulk_tag`). Returns the exact
  /// `updated` count (lead/tag pairs present after the call).
  Future<Result<int>> bulkTag(List<String> leadIds, List<String> tagIds);

  /// `POST /leads/purge-expired-coordinates`
  /// (`leads.purge_coordinates`). Returns the exact `purged` count.
  Future<Result<int>> purgeExpiredCoordinates();

  // Negotiation depth.
  /// `GET /leads/{id}/negotiation/session` (`negotiation.view`);
  /// null when no session exists yet (server 404). Never creates.
  Future<Result<NegotiationSession?>> negotiationSession(String id);

  /// `POST /leads/{id}/negotiation/session` (`negotiation.update`) —
  /// get-or-create, no request body.
  Future<Result<NegotiationSession>> startNegotiationSession(String id);

  /// `POST /leads/{id}/negotiation/events` (`negotiation.update`).
  /// [kind] is operator_note/lead_reply/objection only. Internal
  /// record — sends nothing to the lead.
  Future<Result<NegotiationEvent>> recordNegotiationEvent(
    String id, {
    required String kind,
    required String body,
  });

  /// `POST /leads/{id}/negotiation/assist` (`negotiation.update`).
  /// Suggestions + a draft in the approval queue; never sent.
  /// Do-not-contact/opted-out leads are refused (403).
  Future<Result<NegotiationAssist>> negotiationAssist(
    String id, {
    String? focus,
    String? channel,
  });

  /// `POST /leads/{id}/negotiation/simulate` (`negotiation.view`).
  /// Labelled rehearsal simulation, not persisted. [turns] 2..6.
  Future<Result<NegotiationSimulation>> negotiationSimulate(
    String id, {
    required String scenario,
    int? turns,
  });

  /// `GET /negotiation/board` (`negotiation.view`) — staff pipeline
  /// board, optionally filtered to one [stage].
  Future<Result<NegotiationBoard>> negotiationBoard({
    String? stage,
    int limit = 50,
    int offset = 0,
  });

  // Lead detail depth.
  /// `GET /leads/{id}/contact-points`
  /// (`fields.lead.contact.view`).
  Future<Result<List<LeadContactPoint>>> leadContactPoints(String id);

  /// `POST /leads/{id}/contact-points`
  /// (`fields.lead.contact.update`); 409 on duplicate value or a
  /// second primary for the same channel.
  Future<Result<LeadContactPoint>> createLeadContactPoint(
    String id, {
    required String channel,
    required String value,
    bool? isPrimary,
    bool? isVerified,
    bool? doNotContact,
  });

  /// `PATCH /leads/{id}/contact-points/{point_id}`
  /// (`fields.lead.contact.update`); `isPrimary: true` demotes the
  /// previous primary for the channel server-side.
  Future<Result<LeadContactPoint>> patchLeadContactPoint(
    String id,
    String pointId, {
    String? value,
    bool? isPrimary,
    bool? isVerified,
    bool? doNotContact,
  });

  /// `DELETE /leads/{id}/contact-points/{point_id}`
  /// (`fields.lead.contact.update`).
  Future<Result<void>> deleteLeadContactPoint(String id, String pointId);

  /// `GET /leads/{id}/media` (`media.view`).
  Future<Result<List<LeadMediaReference>>> leadMedia(String id);

  /// `POST /leads/{id}/media` (`media.manage`); 409 on duplicate
  /// URL. Reference only — nothing is uploaded or fetched.
  Future<Result<LeadMediaReference>> createLeadMedia(
    String id, {
    required String mediaKind,
    required String url,
    required String source,
    String? caption,
  });

  /// `DELETE /leads/{id}/media/{media_id}` (`media.manage`).
  Future<Result<void>> deleteLeadMedia(String id, String mediaId);

  /// `GET /leads/{id}/provenance`
  /// (`fields.lead.provenance.view`) — per-attribute provenance.
  Future<Result<List<LeadProvenanceEntry>>> leadProvenance(String id);

  /// `GET /analysis-jobs/{job_id}` (`ai.analysis.view`).
  Future<Result<AnalysisJob>> analysisJob(String jobId);

  // Lead lifecycle.
  /// `GET /leads/duplicates` (`leads.duplicates.view`) — candidate
  /// pairs for human review, never auto-merged. No offset exists
  /// server-side; load-more raises [limit].
  Future<Result<DuplicateCandidates>> duplicateCandidates({int limit = 50});

  /// `GET /leads/duplicates/reviews` (`leads.duplicates.view`) —
  /// persisted review queue. [status] is pending|merged|dismissed
  /// when given; server clamps [limit] to 1..200.
  Future<Result<DuplicateReviewQueue>> duplicateReviews({
    String? status,
    int limit = 100,
  });

  /// `POST /leads/duplicates/scan` (`leads.duplicates.manage`) —
  /// sync candidate pairs into the queue; decided pairs are
  /// never resurrected. No body, no step-up.
  Future<Result<DuplicateScanResult>> scanDuplicates();

  /// `POST /leads/duplicates/{id}/dismiss`
  /// (`leads.duplicates.manage`, no step-up). 409 when the pair
  /// was already decided. [note] max 500 chars server-side.
  Future<Result<DuplicateDecisionResult>> dismissDuplicate(
    String reviewId, {
    String? note,
  });

  /// `POST /leads/duplicates/{id}/merge`
  /// (`leads.duplicates.manage` + fresh step-up; a stale step-up
  /// answers `step_up_required`, prompt and retry once).
  /// [keepLeadId] must be one of the pair; the other lead moves
  /// to trash with merge provenance. Human-confirmed only.
  Future<Result<DuplicateDecisionResult>> mergeDuplicate(
    String reviewId, {
    required String keepLeadId,
  });

  /// `POST /leads/import` (`leads.import`), raw `text/csv` body.
  /// Valid rows import even when others fail; duplicates are
  /// skipped, never overwritten.
  Future<Result<CsvImportReport>> importLeadsCsv(String csv);

  /// `POST /leads/{id}/convert` (`leads.convert`, 201). The lead
  /// is kept unchanged. Omitted fields default server-side
  /// (account name = business name, amount = proposed price).
  /// Opportunity creation is not offered by this app.
  Future<Result<ConvertedLead>> convertLead(
    String id, {
    String? accountName,
    int? amountUsd,
    bool? createContact,
  });

  /// `POST /leads/{id}/drafts/generate` (`ai.drafts.generate`,
  /// 201) — draft awaiting approval, never sent automatically.
  /// Do-not-contact leads are refused (403, shown verbatim).
  /// [channel] is email|whatsapp|instagram|telegram|sms|other.
  Future<Result<MessageDraft>> generateDraft(
    String id, {
    String? channel,
    String? tone,
    String? instructions,
  });

  /// `POST /leads/{id}/proposals/generate` (`proposals.create`,
  /// 201) — new proposal version awaiting approval, never sent.
  /// 422 when no evidence-backed service exists (verbatim).
  Future<Result<ProposalDraft>> generateProposal(
    String id, {
    String? instructions,
  });

  // Lead completion.
  /// `POST /leads` (`leads.create`, 201). Only [businessName] is
  /// required server-side; omitted optionals stay unset and the
  /// lead starts in status `new`. [segment] is
  /// `no_website`|`website_upgrade` when given.
  Future<Result<Lead>> createLead({
    required String businessName,
    String? segment,
    String? category,
    String? city,
    String? countryCode,
    String? email,
    String? phone,
    String? websiteUrl,
    String? notes,
  });

  /// `DELETE /leads/{id}` (`leads.delete`): soft delete into
  /// trash; the receipt carries the server restore deadline.
  Future<Result<LeadTrashReceipt>> deleteLead(String id);

  /// `PUT /leads/{id}/intelligence` (`intelligence.update`).
  /// Full-profile upsert: [body] must carry the complete profile
  /// (the caller echoes the current server profile and overrides
  /// edited fields, so nothing is silently wiped).
  Future<Result<LeadIntelligence>> upsertIntelligence(String id, JsonMap body);

  /// `POST /leads/{id}/analysis-points`
  /// (`fields.lead.ai.update`, 201). [kind] is an
  /// `AnalysisKinds` value; [confidence] is 0–100 when known.
  Future<Result<AnalysisPoint>> createAnalysisPoint(
    String id, {
    required String kind,
    required String text,
    String? evidence,
    int? confidence,
  });

  /// `POST /leads/bulk-update` (`leads.bulk_update`): one patch
  /// applied atomically after per-lead validation. With
  /// [dryRun] the server validates and previews only. Tag
  /// attach/detach additionally needs `tags.assign` server-side.
  Future<Result<BulkEditOutcome>> bulkUpdateLeads(
    List<String> leadIds, {
    String? status,
    String? segment,
    bool? doNotContact,
    List<String> addTagIds = const [],
    List<String> removeTagIds = const [],
    bool dryRun = false,
  });
}
