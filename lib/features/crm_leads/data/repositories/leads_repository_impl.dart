import 'dart:convert';

import 'package:leadtend_app/core/domain/bulk_edit.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/models/lead_models.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';

final class LeadsRepositoryImpl implements LeadsRepository {
  const LeadsRepositoryImpl(this._remote);
  final LeadsRemoteDataSource _remote;

  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.list(
      search: search,
      status: status,
      segment: segment,
      country: country,
      limit: limit,
      offset: offset,
    );
    return result.fold((json) => Ok(LeadModels.page(json)), Err.new);
  }

  @override
  Future<Result<Lead>> get(String id) async {
    final result = await _remote.get(id);
    return result.fold((json) => Ok(LeadModels.lead(json)), Err.new);
  }

  @override
  Future<Result<Lead>> updateStatus(String id, String status) async {
    final result = await _remote.patch(id, {'status': status});
    return result.fold((json) => Ok(LeadModels.lead(json)), Err.new);
  }

  @override
  Future<Result<List<JsonRecord>>> activities(String id) async {
    final result = await _remote.activities(id);
    return result.fold(
      (json) => Ok(
        json.nestedList('items').map(JsonRecord.new).toList(growable: false),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<void>> addActivity(String id, String kind, String body) async {
    final result = await _remote.addActivity(id, {'kind': kind, 'body': body});
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<LeadBrief>> brief(String id) async {
    final result = await _remote.brief(id);
    return result.fold((json) => Ok(LeadModels.brief(json)), Err.new);
  }

  @override
  Future<Result<LeadIntelligence?>> intelligence(String id) async {
    final result = await _remote.intelligence(id);
    // 404 = no profile yet: an honest empty state, not an error.
    return result.fold(
      (json) => Ok<LeadIntelligence?>(LeadModels.intelligence(json)),
      (failure) => failure is NotFoundFailure
          ? const Ok<LeadIntelligence?>(null)
          : Err<LeadIntelligence?>(failure),
    );
  }

  @override
  Future<Result<List<MessageDraft>>> drafts(String id) async {
    final result = await _remote.drafts(id);
    return result.fold((json) => Ok(LeadModels.drafts(json)), Err.new);
  }

  @override
  Future<Result<List<ProposalDraft>>> proposals(String id) async {
    final result = await _remote.proposals(id);
    return result.fold((json) => Ok(LeadModels.proposals(json)), Err.new);
  }

  @override
  Future<Result<ProposalDraft>> proposalDraft(String proposalId) async {
    final result = await _remote.proposalDraft(proposalId);
    return result.fold((json) => Ok(LeadModels.proposalDraft(json)), Err.new);
  }

  @override
  Future<Result<NegotiationState?>> negotiation(String id) async {
    final result = await _remote.negotiation(id);
    // 404 = negotiation not started (implicit not_started on the server).
    return result.fold(
      (json) => Ok<NegotiationState?>(LeadModels.negotiation(json)),
      (failure) => failure is NotFoundFailure
          ? const Ok<NegotiationState?>(null)
          : Err<NegotiationState?>(failure),
    );
  }

  @override
  Future<Result<List<NegotiationHistoryEntry>>> negotiationHistory(
    String id,
  ) async {
    final result = await _remote.negotiationHistory(id);
    return result.fold(
      (json) => Ok(LeadModels.negotiationHistory(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<NegotiationEvent>>> negotiationEvents(String id) async {
    final result = await _remote.negotiationEvents(id);
    return result.fold(
      (json) => Ok(LeadModels.negotiationEvents(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<LeadTag>>> tags(String id) async {
    final result = await _remote.tags(id);
    return result.fold((json) => Ok(LeadModels.tags(json)), Err.new);
  }

  @override
  Future<Result<List<CompetitorLink>>> competitors(String id) async {
    final result = await _remote.competitors(id);
    return result.fold((json) => Ok(LeadModels.competitors(json)), Err.new);
  }

  @override
  Future<Result<ServiceMatches>> serviceMatches(String id) async {
    final result = await _remote.serviceMatches(id);
    return result.fold((json) => Ok(LeadModels.serviceMatches(json)), Err.new);
  }

  @override
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id) async {
    final result = await _remote.analysisPoints(id);
    return result.fold((json) => Ok(LeadModels.analysisPoints(json)), Err.new);
  }

  @override
  Future<Result<String>> printProposal(String proposalId) async {
    final result = await _remote.printProposal(proposalId);
    return result.fold(
      (bytes) => Ok(utf8.decode(bytes, allowMalformed: true)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> deleteAnalysisPoint(
    String leadId,
    String pointId,
  ) async {
    final result = await _remote.deleteAnalysisPoint(leadId, pointId);
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<List<AnalysisJob>>> analysisJobs(String id) async {
    final result = await _remote.analysisJobs(id);
    return result.fold((json) => Ok(LeadModels.analysisJobs(json)), Err.new);
  }

  @override
  Future<Result<void>> decideDraft(String draftId, String status) async {
    final result = await _remote.decideDraft(draftId, {'status': status});
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<void>> editDraft(
    String draftId, {
    String? subject,
    required String body,
  }) async {
    final result = await _remote.editDraft(draftId, {
      'subject': subject,
      'body': body,
    });
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<void>> decideProposal(
    String proposalId, {
    required bool approve,
    String? reviewNote,
  }) async {
    final result = await _remote.decideProposal(proposalId, approve, {
      'review_note': reviewNote,
    });
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<void>> editProposal(
    String proposalId, {
    required String title,
    required String pricingNote,
    required JsonMap content,
  }) async {
    final result = await _remote.editProposal(proposalId, {
      'title': title,
      'pricing_note': pricingNote,
      'content': content,
    });
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<List<LeadTag>>> allTags() async {
    final result = await _remote.allTags();
    return result.fold((json) => Ok(LeadModels.tags(json)), Err.new);
  }

  @override
  Future<Result<LeadTag>> createTag(String name) async {
    final result = await _remote.createTag({'name': name});
    return result.fold((json) => Ok(LeadTag(JsonRecord(json))), Err.new);
  }

  @override
  Future<Result<void>> assignTag(String leadId, String tagId) =>
      _remote.assignTag(leadId, {'tag_id': tagId});

  @override
  Future<Result<void>> unassignTag(String leadId, String tagId) =>
      _remote.unassignTag(leadId, tagId);

  @override
  Future<Result<List<CompetitorSuggestion>>> competitorSuggestions(
    String leadId,
  ) async {
    final result = await _remote.competitorSuggestions(leadId);
    return result.fold(
      (json) => Ok(LeadModels.competitorSuggestions(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> linkCompetitor(
    String leadId, {
    required String competitorLeadId,
    required String relation,
    required String evidenceNote,
  }) async {
    final result = await _remote.linkCompetitor(leadId, {
      'competitor_lead_id': competitorLeadId,
      'relation': relation,
      'evidence_note': evidenceNote,
      'source': 'manual',
    });
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<void>> unlinkCompetitor(String leadId, String linkId) =>
      _remote.unlinkCompetitor(leadId, linkId);

  @override
  Future<Result<void>> updateNegotiation(
    String leadId, {
    String? stage,
    String? nextAction,
    String? notes,
    String? reason,
  }) async {
    final result = await _remote.updateNegotiation(leadId, {
      'stage': ?stage,
      'next_action': ?nextAction,
      'notes': ?notes,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  @override
  Future<Result<NextBestAction>> nextBestAction(String id) async {
    final result = await _remote.nextBestAction(id);
    return result.fold((json) => Ok(LeadModels.nextBestAction(json)), Err.new);
  }

  @override
  Future<Result<LeadContextExport>> contextExport(String id) async {
    final result = await _remote.contextExport(id);
    return result.fold((json) => Ok(LeadModels.contextExport(json)), Err.new);
  }

  @override
  Future<Result<ShareableAnalysisLink?>> shareableAnalysis(String id) async {
    final result = await _remote.shareableAnalysis(id);
    return result.fold(
      (json) => Ok(LeadModels.shareableAnalysis(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ShareableAnalysisLink?>> createShareableAnalysis(
    String id, {
    int? expiresInDays,
  }) async {
    final result = await _remote.createShareableAnalysis(id, {
      'expires_in_days': ?expiresInDays,
    });
    return result.fold(
      (json) => Ok(LeadModels.shareableAnalysis(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ShareableAnalysisLink?>> regenerateShareableAnalysis(
    String id,
  ) async {
    final result = await _remote.regenerateShareableAnalysis(id);
    return result.fold(
      (json) => Ok(LeadModels.shareableAnalysis(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ShareableAnalysisLink?>> revokeShareableAnalysis(
    String id,
  ) async {
    final result = await _remote.revokeShareableAnalysis(id);
    return result.fold(
      (json) => Ok(LeadModels.shareableAnalysis(json)),
      Err.new,
    );
  }

  @override
  Future<Result<LeadAnalysisCoverage?>> analysisCoverage(String id) async {
    final result = await _remote.analysisCoverage(id);
    return result.fold(
      (json) => Ok(LeadModels.analysisCoverage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<LeadAnalysisCoverage?>> requeueAnalysisCoverage(
    String id,
  ) async {
    final result = await _remote.requeueAnalysisCoverage(id);
    return result.fold(
      (json) => Ok(LeadModels.analysisCoverage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<AnalysisJob>> runAnalysis(
    String leadId, {
    required bool rerun,
  }) async {
    final result = await _remote.runAnalysis(leadId, rerun: rerun);
    return result.fold((json) => Ok(AnalysisJob(JsonRecord(json))), Err.new);
  }

  @override
  Future<Result<int>> bulkAssign(
    List<String> leadIds,
    String? assignedTo,
  ) async {
    final result = await _remote.bulkAssign({
      'lead_ids': leadIds,
      'assigned_to': assignedTo,
    });
    return result.fold((json) => Ok(json.integer('updated') ?? 0), Err.new);
  }

  @override
  Future<Result<int>> bulkTag(List<String> leadIds, List<String> tagIds) async {
    final result = await _remote.bulkTag({
      'lead_ids': leadIds,
      'tag_ids': tagIds,
    });
    return result.fold((json) => Ok(json.integer('updated') ?? 0), Err.new);
  }

  @override
  Future<Result<int>> purgeExpiredCoordinates() async {
    final result = await _remote.purgeExpiredCoordinates();
    return result.fold((json) => Ok(json.integer('purged') ?? 0), Err.new);
  }

  @override
  Future<Result<NegotiationSession?>> negotiationSession(String id) async {
    final result = await _remote.negotiationSession(id);
    // 404 = no session yet: honest empty, and reading never creates.
    return result.fold(
      (json) => Ok<NegotiationSession?>(LeadModels.negotiationSession(json)),
      (failure) => failure is NotFoundFailure
          ? const Ok<NegotiationSession?>(null)
          : Err<NegotiationSession?>(failure),
    );
  }

  @override
  Future<Result<NegotiationSession>> startNegotiationSession(String id) async {
    final result = await _remote.startNegotiationSession(id);
    return result.fold(
      (json) => Ok(LeadModels.negotiationSession(json)),
      Err.new,
    );
  }

  @override
  Future<Result<NegotiationEvent>> recordNegotiationEvent(
    String id, {
    required String kind,
    required String body,
  }) async {
    final result = await _remote.recordNegotiationEvent(id, {
      'kind': kind,
      'body': body,
    });
    return result.fold(
      (json) => Ok(LeadModels.negotiationEvent(json)),
      Err.new,
    );
  }

  @override
  Future<Result<NegotiationAssist>> negotiationAssist(
    String id, {
    String? focus,
    String? channel,
  }) async {
    final result = await _remote.negotiationAssist(id, {
      if (focus != null && focus.isNotEmpty) 'focus': focus,
      'channel': ?channel,
    });
    return result.fold(
      (json) => Ok(LeadModels.negotiationAssist(json)),
      Err.new,
    );
  }

  @override
  Future<Result<NegotiationSimulation>> negotiationSimulate(
    String id, {
    required String scenario,
    int? turns,
  }) async {
    final result = await _remote.negotiationSimulate(id, {
      'scenario': scenario,
      'turns': ?turns,
    });
    return result.fold(
      (json) => Ok(LeadModels.negotiationSimulation(json)),
      Err.new,
    );
  }

  @override
  Future<Result<NegotiationBoard>> negotiationBoard({
    String? stage,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.negotiationBoard(
      stage: stage,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(LeadModels.negotiationBoard(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<LeadContactPoint>>> leadContactPoints(String id) async {
    final result = await _remote.leadContactPoints(id);
    return result.fold(
      (json) => Ok(LeadModels.leadContactPoints(json)),
      Err.new,
    );
  }

  @override
  Future<Result<LeadContactPoint>> createLeadContactPoint(
    String id, {
    required String channel,
    required String value,
    bool? isPrimary,
    bool? isVerified,
    bool? doNotContact,
  }) async {
    final result = await _remote.createLeadContactPoint(id, {
      'channel': channel,
      'value': value,
      'is_primary': ?isPrimary,
      'is_verified': ?isVerified,
      'do_not_contact': ?doNotContact,
    });
    return result.fold(
      (json) => Ok(LeadModels.leadContactPoint(json)),
      Err.new,
    );
  }

  @override
  Future<Result<LeadContactPoint>> patchLeadContactPoint(
    String id,
    String pointId, {
    String? value,
    bool? isPrimary,
    bool? isVerified,
    bool? doNotContact,
  }) async {
    final result = await _remote.patchLeadContactPoint(id, pointId, {
      'value': ?value,
      'is_primary': ?isPrimary,
      'is_verified': ?isVerified,
      'do_not_contact': ?doNotContact,
    });
    return result.fold(
      (json) => Ok(LeadModels.leadContactPoint(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> deleteLeadContactPoint(String id, String pointId) =>
      _remote.deleteLeadContactPoint(id, pointId);

  @override
  Future<Result<List<LeadMediaReference>>> leadMedia(String id) async {
    final result = await _remote.leadMedia(id);
    return result.fold((json) => Ok(LeadModels.leadMedia(json)), Err.new);
  }

  @override
  Future<Result<LeadMediaReference>> createLeadMedia(
    String id, {
    required String mediaKind,
    required String url,
    required String source,
    String? caption,
  }) async {
    final result = await _remote.createLeadMedia(id, {
      'media_kind': mediaKind,
      'url': url,
      'source': source,
      if (caption != null && caption.isNotEmpty) 'caption': caption,
    });
    return result.fold(
      (json) => Ok(LeadModels.leadMediaReference(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> deleteLeadMedia(String id, String mediaId) =>
      _remote.deleteLeadMedia(id, mediaId);

  @override
  Future<Result<List<LeadProvenanceEntry>>> leadProvenance(String id) async {
    final result = await _remote.leadProvenance(id);
    return result.fold((json) => Ok(LeadModels.leadProvenance(json)), Err.new);
  }

  @override
  Future<Result<AnalysisJob>> analysisJob(String jobId) async {
    final result = await _remote.analysisJob(jobId);
    return result.fold((json) => Ok(LeadModels.analysisJob(json)), Err.new);
  }

  @override
  Future<Result<DuplicateCandidates>> duplicateCandidates({
    int limit = 50,
  }) async {
    final result = await _remote.duplicateCandidates(limit: limit);
    return result.fold(
      (json) => Ok(LeadModels.duplicateCandidates(json)),
      Err.new,
    );
  }

  @override
  Future<Result<DuplicateReviewQueue>> duplicateReviews({
    String? status,
    int limit = 100,
  }) async {
    final result = await _remote.duplicateReviews(status: status, limit: limit);
    return result.fold(
      (json) => Ok(LeadModels.duplicateReviews(json)),
      Err.new,
    );
  }

  @override
  Future<Result<DuplicateScanResult>> scanDuplicates() async {
    final result = await _remote.scanDuplicates();
    return result.fold((json) => Ok(LeadModels.duplicateScan(json)), Err.new);
  }

  @override
  Future<Result<DuplicateDecisionResult>> dismissDuplicate(
    String reviewId, {
    String? note,
  }) async {
    final result = await _remote.dismissDuplicate(reviewId, {
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    return result.fold(
      (json) => Ok(LeadModels.duplicateDecision(json)),
      Err.new,
    );
  }

  @override
  Future<Result<DuplicateDecisionResult>> mergeDuplicate(
    String reviewId, {
    required String keepLeadId,
  }) async {
    final result = await _remote.mergeDuplicate(reviewId, {
      'keep_lead_id': keepLeadId,
    });
    return result.fold(
      (json) => Ok(LeadModels.duplicateDecision(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CsvImportReport>> importLeadsCsv(String csv) async {
    final result = await _remote.importLeadsCsv(csv);
    return result.fold((json) => Ok(LeadModels.csvImportReport(json)), Err.new);
  }

  @override
  Future<Result<ConvertedLead>> convertLead(
    String id, {
    String? accountName,
    int? amountUsd,
    bool? createContact,
  }) async {
    final result = await _remote.convertLead(id, {
      if (accountName != null && accountName.isNotEmpty)
        'account_name': accountName,
      'amount_usd': ?amountUsd,
      'create_contact': ?createContact,
    });
    return result.fold((json) => Ok(LeadModels.convertedLead(json)), Err.new);
  }

  @override
  Future<Result<MessageDraft>> generateDraft(
    String id, {
    String? channel,
    String? tone,
    String? instructions,
  }) async {
    final result = await _remote.generateDraft(id, {
      'channel': ?channel,
      if (tone != null && tone.isNotEmpty) 'tone': tone,
      if (instructions != null && instructions.isNotEmpty)
        'instructions': instructions,
    });
    return result.fold((json) => Ok(LeadModels.messageDraft(json)), Err.new);
  }

  @override
  Future<Result<ProposalDraft>> generateProposal(
    String id, {
    String? instructions,
  }) async {
    final result = await _remote.generateProposal(id, {
      if (instructions != null && instructions.isNotEmpty)
        'instructions': instructions,
    });
    return result.fold((json) => Ok(LeadModels.proposalDraft(json)), Err.new);
  }

  // Lead completion.
  @override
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
  }) async {
    String? clean(String? value) {
      final trimmed = value?.trim();
      return trimmed == null || trimmed.isEmpty ? null : trimmed;
    }

    final result = await _remote.createLead({
      'business_name': businessName.trim(),
      'segment': ?clean(segment),
      'category': ?clean(category),
      'city': ?clean(city),
      'country_code': ?clean(countryCode),
      'email': ?clean(email),
      'phone': ?clean(phone),
      'website_url': ?clean(websiteUrl),
      'notes': ?clean(notes),
    });
    return result.fold((json) => Ok(LeadModels.lead(json)), Err.new);
  }

  @override
  Future<Result<LeadTrashReceipt>> deleteLead(String id) async {
    final result = await _remote.deleteLead(id);
    return result.fold((json) => Ok(LeadTrashReceipt(json)), Err.new);
  }

  @override
  Future<Result<LeadIntelligence>> upsertIntelligence(
    String id,
    JsonMap body,
  ) async {
    final result = await _remote.upsertIntelligence(id, body);
    return result.fold((json) => Ok(LeadModels.intelligence(json)), Err.new);
  }

  @override
  Future<Result<AnalysisPoint>> createAnalysisPoint(
    String id, {
    required String kind,
    required String text,
    String? evidence,
    int? confidence,
  }) async {
    final result = await _remote.createAnalysisPoint(id, {
      'kind': kind,
      'text': text.trim(),
      if (evidence != null && evidence.trim().isNotEmpty)
        'evidence': evidence.trim(),
      'confidence': ?confidence,
    });
    return result.fold((json) => Ok(AnalysisPoint(JsonRecord(json))), Err.new);
  }

  @override
  Future<Result<BulkEditOutcome>> bulkUpdateLeads(
    List<String> leadIds, {
    String? status,
    String? segment,
    bool? doNotContact,
    List<String> addTagIds = const [],
    List<String> removeTagIds = const [],
    bool dryRun = false,
  }) async {
    final result = await _remote.bulkUpdate({
      'lead_ids': leadIds,
      'status': ?status,
      'segment': ?segment,
      'do_not_contact': ?doNotContact,
      'add_tag_ids': addTagIds,
      'remove_tag_ids': removeTagIds,
      'dry_run': dryRun,
    });
    return result.fold((json) => Ok(BulkEditOutcome(json)), Err.new);
  }
}
