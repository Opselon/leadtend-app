import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';

/// DTO → entity anti-corruption mappers. Tolerant: unknown fields are
/// ignored, missing optional fields stay null — never invented.
abstract final class LeadModels {
  static Lead lead(JsonMap json) {
    final nested = json.nested('lead');
    return Lead(JsonRecord(nested.isEmpty ? json : nested));
  }

  static Page<Lead> page(JsonMap json) => Page(
    items: json.nestedList('items').map(lead).toList(growable: false),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static LeadBrief brief(JsonMap json) => LeadBrief(json);

  static LeadIntelligence intelligence(JsonMap json) =>
      LeadIntelligence(JsonRecord(json));

  static List<MessageDraft> drafts(JsonMap json) => json
      .nestedList('items')
      .map((item) => MessageDraft(JsonRecord(item)))
      .toList(growable: false);

  static List<ProposalDraft> proposals(JsonMap json) => json
      .nestedList('items')
      .map((item) => ProposalDraft(JsonRecord(item)))
      .toList(growable: false);

  static NegotiationState negotiation(JsonMap json) =>
      NegotiationState(JsonRecord(json));

  static List<NegotiationHistoryEntry> negotiationHistory(JsonMap json) => json
      .nestedList('items')
      .map((item) => NegotiationHistoryEntry(JsonRecord(item)))
      .toList(growable: false);

  static List<NegotiationEvent> negotiationEvents(JsonMap json) => json
      .nestedList('items')
      .map((item) => NegotiationEvent(JsonRecord(item)))
      .toList(growable: false);

  static List<LeadTag> tags(JsonMap json) => json
      .nestedList('items')
      .map((item) => LeadTag(JsonRecord(item)))
      .toList(growable: false);

  static List<CompetitorLink> competitors(JsonMap json) => json
      .nestedList('items')
      .map((item) => CompetitorLink(JsonRecord(item)))
      .toList(growable: false);

  /// Service-matches wraps its payload: `{data: {matches: [...], basis}}`.
  static ServiceMatches serviceMatches(JsonMap json) {
    final data = json.nested('data');
    final source = data.isEmpty ? json : data;
    return ServiceMatches(
      matches: source
          .nestedList('matches')
          .map(ServiceMatch.new)
          .toList(growable: false),
      basis: source.str('basis'),
    );
  }

  static List<AnalysisPoint> analysisPoints(JsonMap json) => json
      .nestedList('items')
      .map((item) => AnalysisPoint(JsonRecord(item)))
      .toList(growable: false);

  static List<CompetitorSuggestion> competitorSuggestions(JsonMap json) => json
      .nestedList('items')
      .map(CompetitorSuggestion.new)
      .toList(growable: false);

  static NextBestAction nextBestAction(JsonMap json) => NextBestAction(json);

  static LeadContextExport contextExport(JsonMap json) =>
      LeadContextExport(json);

  /// `{item: ...}` envelope; item null = no link / not enqueued yet.
  static ShareableAnalysisLink? shareableAnalysis(JsonMap json) {
    final item = json.nested('item');
    return item.isEmpty ? null : ShareableAnalysisLink(item);
  }

  static LeadAnalysisCoverage? analysisCoverage(JsonMap json) {
    final item = json.nested('item');
    return item.isEmpty ? null : LeadAnalysisCoverage(item);
  }

  static NegotiationSession negotiationSession(JsonMap json) =>
      NegotiationSession(JsonRecord(json));

  static NegotiationEvent negotiationEvent(JsonMap json) =>
      NegotiationEvent(JsonRecord(json));

  static NegotiationAssist negotiationAssist(JsonMap json) =>
      NegotiationAssist(json);

  static NegotiationSimulation negotiationSimulation(JsonMap json) =>
      NegotiationSimulation(json);

  static NegotiationBoard negotiationBoard(JsonMap json) =>
      NegotiationBoard(json);

  static List<LeadContactPoint> leadContactPoints(JsonMap json) => json
      .nestedList('items')
      .map((item) => LeadContactPoint(JsonRecord(item)))
      .toList(growable: false);

  static LeadContactPoint leadContactPoint(JsonMap json) =>
      LeadContactPoint(JsonRecord(json));

  static List<LeadMediaReference> leadMedia(JsonMap json) => json
      .nestedList('items')
      .map((item) => LeadMediaReference(JsonRecord(item)))
      .toList(growable: false);

  static LeadMediaReference leadMediaReference(JsonMap json) =>
      LeadMediaReference(JsonRecord(json));

  static List<LeadProvenanceEntry> leadProvenance(JsonMap json) => json
      .nestedList('items')
      .map(LeadProvenanceEntry.new)
      .toList(growable: false);

  static AnalysisJob analysisJob(JsonMap json) => AnalysisJob(JsonRecord(json));

  static List<AnalysisJob> analysisJobs(JsonMap json) => json
      .nestedList('items')
      .map((item) => AnalysisJob(JsonRecord(item)))
      .toList(growable: false);

  // Lead lifecycle (wave 50).
  /// `{data: {items,total,leads_scanned,leads_total,truncated,basis}}`.
  static DuplicateCandidates duplicateCandidates(JsonMap json) {
    final data = json.nested('data');
    return DuplicateCandidates(data.isEmpty ? json : data);
  }

  static DuplicateReviewQueue duplicateReviews(JsonMap json) {
    final data = json.nested('data');
    return DuplicateReviewQueue(data.isEmpty ? json : data);
  }

  static DuplicateScanResult duplicateScan(JsonMap json) {
    final data = json.nested('data');
    return DuplicateScanResult(data.isEmpty ? json : data);
  }

  static DuplicateDecisionResult duplicateDecision(JsonMap json) {
    final data = json.nested('data');
    return DuplicateDecisionResult(data.isEmpty ? json : data);
  }

  static CsvImportReport csvImportReport(JsonMap json) => CsvImportReport(json);

  static ConvertedLead convertedLead(JsonMap json) => ConvertedLead(json);

  static MessageDraft messageDraft(JsonMap json) =>
      MessageDraft(JsonRecord(json));

  static ProposalDraft proposalDraft(JsonMap json) =>
      ProposalDraft(JsonRecord(json));
}
