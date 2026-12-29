import 'package:leadtend_app/core/domain/json_record.dart';

/// Read-only lead subresources (staff CRM, permission-gated server-side).
///
/// Shapes mirror the real backend OpenAPI schemas
/// (`LeadBriefResponse`, `LeadIntelligenceResponse`, `MessageDraftResponse`,
/// `ProposalDraftResponse`, `NegotiationResponse`, `TagResponse`,
/// `CompetitorLinkResponse`, `LeadAnalysisPointResponse`,
/// `AnalysisJobResponse`, service-matches `data.matches[]`).
/// Tolerant parsing: missing optional fields stay null, never invented.

final class NextBestAction {
  const NextBestAction(this.fields);
  final JsonMap fields;

  String? get stage => fields.str('stage');
  String? get code => fields.str('code');
  String? get title => fields.str('title');
  String? get detail => fields.str('detail');
  String? get priority => fields.str('priority');
  DateTime? get dueAt => fields.date('due_at');
}

/// Aggregated one-page brief (`GET /leads/{id}/brief`,
/// requires `intelligence.view`). Sections the caller may not see are
/// omitted by the server; counts here reflect only what was returned.
final class LeadBrief {
  const LeadBrief(this.fields);
  final JsonMap fields;

  NextBestAction get nextBestAction =>
      NextBestAction(fields.nested('next_best_action'));
  int get awaitingApprovalDrafts =>
      fields.integer('awaiting_approval_drafts') ?? 0;
  int get competitorCount => fields.nestedList('competitors').length;
  int get analysisPointCount => fields.nestedList('analysis_points').length;
  int get openTaskCount => fields.nestedList('open_tasks').length;
  int get recentActivityCount => fields.nestedList('recent_activities').length;
  bool get hasIntelligence => fields.nested('intelligence').isNotEmpty;
  bool get hasNegotiation => fields.nested('negotiation').isNotEmpty;
  String? get latestAnalysisStatus =>
      fields.nested('latest_analysis_job').str('status');
}

final class LeadIntelligence {
  const LeadIntelligence(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String? get summary => fields.str('summary');
  String? get source => fields.str('source');
  int? get overallConfidence => fields.integer('overall_confidence');
  List<String> get skills => fields.stringList('skills');
  List<String> get capabilities => fields.stringList('capabilities');
  List<String> get needs => fields.stringList('needs');
  List<String> get painPoints => fields.stringList('pain_points');
  List<String> get recommendedServices =>
      fields.stringList('recommended_services');
  String? get talkTrack => fields.str('talk_track');
  String? get objectionHandling => fields.str('objection_handling');
  String? get locationNotes => fields.str('location_notes');
  String? get region => fields.str('region');
  String? get timezone => fields.str('timezone');
  int? get revenueMinUsd => fields.integer('revenue_potential_min_usd');
  int? get revenueMaxUsd => fields.integer('revenue_potential_max_usd');
  String? get revenueBasis => fields.str('revenue_potential_basis');
  int? get teamSizeMin => fields.integer('team_size_min');
  int? get teamSizeMax => fields.integer('team_size_max');
  String? get teamSizeBasis => fields.str('team_size_basis');
  int get evidenceCount => fields.nestedList('evidence_citations').length;
  DateTime? get updatedAt => record.updatedAt;

  bool get isEmpty =>
      summary == null &&
      skills.isEmpty &&
      capabilities.isEmpty &&
      needs.isEmpty &&
      painPoints.isEmpty &&
      recommendedServices.isEmpty;
}

/// Message draft. Approval never sends — sending is a separate,
/// explicitly approved action outside this read view.
final class MessageDraft {
  const MessageDraft(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String? get channel => fields.str('channel');
  String? get subject => fields.str('subject');
  String get body => fields.str('body') ?? '';
  String? get status => fields.str('status');
  String? get generationSource => fields.str('generation_source');
  String? get origin => fields.str('origin');
  String? get model => fields.str('model');
  DateTime? get approvedAt => fields.date('approved_at');
  DateTime? get createdAt => record.createdAt;
  bool get awaitingApproval =>
      status == 'pending_approval' || status == 'awaiting_approval';
}

final class ProposalServiceLine {
  const ProposalServiceLine(this.fields);
  final JsonMap fields;

  String? get slug => fields.str('slug');
  String? get title => fields.str('title');
  String? get rationale => fields.str('rationale');
  String? get evidence => fields.str('evidence');
  String? get pricingText => fields.str('pricing_text');
  int? get matchScore => fields.integer('match_score');
  int? get approvedMinUsd => fields.integer('approved_min_usd');
  int? get approvedMaxUsd => fields.integer('approved_max_usd');
}

final class ProposalDraft {
  const ProposalDraft(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  JsonMap get _content => fields.nested('content');

  String get id => record.id;
  int? get version => fields.integer('version');
  String? get status => fields.str('status');
  String? get title => fields.str('title');
  String? get pricingNote => fields.str('pricing_note');
  String? get generationSource => fields.str('generation_source');
  String? get reviewNote => fields.str('review_note');
  DateTime? get reviewedAt => fields.date('reviewed_at');
  DateTime? get createdAt => record.createdAt;

  String? get executiveSummary => _content.str('executive_summary');

  /// Raw content object, round-tripped verbatim on edit so fields the
  /// UI does not edit are never dropped.
  JsonMap get contentFields => _content;
  List<String> get observedNeeds => _content.stringList('observed_needs');
  List<String> get approach => _content.stringList('approach');
  List<String> get nextSteps => _content.stringList('next_steps');
  List<String> get unknowns => _content.stringList('unknowns');
  int get evidenceCount => _content.nestedList('evidence_citations').length;
  List<ProposalServiceLine> get services => _content
      .nestedList('services')
      .map(ProposalServiceLine.new)
      .toList(growable: false);
}

final class NegotiationState {
  const NegotiationState(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String? get stage => fields.str('stage');
  DateTime? get stageChangedAt => fields.date('stage_changed_at');
  String? get nextAction => fields.str('next_action');
  DateTime? get nextActionDueAt => fields.date('next_action_due_at');
  String? get notes => fields.str('notes');
  DateTime? get updatedAt => record.updatedAt;
}

final class NegotiationHistoryEntry {
  const NegotiationHistoryEntry(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String? get fromStage => fields.str('from_stage');
  String? get toStage => fields.str('to_stage');
  String? get reason => fields.str('reason');
  DateTime? get createdAt => record.createdAt;
}

final class NegotiationEvent {
  const NegotiationEvent(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String? get kind => fields.str('kind');
  String? get actorType => fields.str('actor_type');
  String get body => fields.str('body') ?? '';
  DateTime? get createdAt => record.createdAt;
}

final class LeadTag {
  const LeadTag(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String get name => fields.str('name') ?? 'Untitled tag';
  String? get color => fields.str('color');
  int? get leadCount => fields.integer('lead_count');
}

final class CompetitorLink {
  const CompetitorLink(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;

  String get otherLeadId => fields.str('other_lead_id') ?? '';
  String get otherBusinessName =>
      fields.str('other_business_name') ?? 'Unknown business';
  String? get relation => fields.str('relation');
  String? get evidenceNote => fields.str('evidence_note');
  String? get source => fields.str('source');
  int? get confidence => fields.integer('confidence');
  String? get otherCategory => fields.str('other_category');
  String? get otherCity => fields.str('other_city');
  String? get otherIndustryGroup => fields.str('other_industry_group');
}

/// Deterministic service match (`GET /leads/{id}/service-matches`):
/// every score point carries an evidence reason from the server.
final class ServiceMatch {
  const ServiceMatch(this.fields);
  final JsonMap fields;

  String get serviceCode => fields.str('service_code') ?? '';
  int? get score => fields.integer('score');
  List<String> get reasons => fields.stringList('reasons');
  bool get initialOffer => fields.boolean('initial_offer') ?? false;
}

final class ServiceMatches {
  const ServiceMatches({required this.matches, this.basis});
  final List<ServiceMatch> matches;

  /// Server-documented scoring basis, shown verbatim when present.
  final String? basis;

  ServiceMatch? get recommended {
    for (final match in matches) {
      if (match.initialOffer) return match;
    }
    return matches.isEmpty ? null : matches.first;
  }
}

final class AnalysisPoint {
  const AnalysisPoint(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String? get kind => fields.str('kind');
  String get text => fields.str('text') ?? '';
  String? get source => fields.str('source');
  int? get confidence => fields.integer('confidence');
  String? get evidence => fields.str('evidence');
  DateTime? get createdAt => record.createdAt;
}

final class AnalysisJob {
  const AnalysisJob(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String? get status => fields.str('status');
  String? get model => fields.str('model');
  int? get attempts => fields.integer('attempts');
  int? get maxAttempts => fields.integer('max_attempts');
  String? get lastError => fields.str('last_error');
  DateTime? get startedAt => fields.date('started_at');
  DateTime? get finishedAt => fields.date('finished_at');
  DateTime? get createdAt => record.createdAt;
  bool get isRunning => status == 'running' || status == 'queued';
}

/// Same-city / same-industry candidate from
/// `GET /leads/{id}/competitors/suggestions` — a real lead row, not a
/// link yet. Linking still requires human evidence.
final class CompetitorSuggestion {
  const CompetitorSuggestion(this.fields);
  final JsonMap fields;

  String get leadId => fields.str('lead_id') ?? '';
  String get businessName => fields.str('business_name') ?? 'Unknown business';
  String? get category => fields.str('category');
  String? get city => fields.str('city');
  String? get industryGroup => fields.str('industry_group');
  List<String> get matchBasis => fields.stringList('match_basis');
}

/// Agent-ready context export (`GET /leads/{id}/context-export`,
/// `intelligence.view`): brief + export metadata, verbatim.
final class LeadContextExport {
  const LeadContextExport(this.fields);
  final JsonMap fields;
  String? get exportVersion => fields.str('export_version');
  DateTime? get exportedAt => fields.date('exported_at');
  List<String> get serviceSlugs => fields.stringList('service_slugs');
  LeadBrief get brief => LeadBrief(fields.nested('brief'));
}

/// Shareable analysis link (`leads.share_analysis`). [urlPath] is
/// present ONLY in the create/rotate response — the token is never
/// stored server-side, so later reads honestly cannot show it again.
/// Creating a link sends nothing; staff copy and share it manually.
final class ShareableAnalysisLink {
  const ShareableAnalysisLink(this.fields);
  final JsonMap fields;
  String? get status => fields.str('status');
  String? get urlPath => fields.str('url_path');
  String? get aiStatus => fields.str('ai_status');
  bool get generating => fields.boolean('generating') ?? false;
  int? get version => fields.integer('version');
  int? get viewCount => fields.integer('view_count');
  DateTime? get generatedAt => fields.date('generated_at');
  DateTime? get expiresAt => fields.date('expires_at');
  DateTime? get lastViewedAt => fields.date('last_viewed_at');
  bool get isActive => status == 'active';
}

/// Per-lead analysis coverage (`GET .../analysis-coverage`,
/// `ai.analysis.view`; requeue needs `analysis_coverage.manage`).
final class LeadAnalysisCoverage {
  const LeadAnalysisCoverage(this.fields);
  final JsonMap fields;
  String? get status => fields.str('status');
  String? get aiStatus => fields.str('ai_status');
  String? get aiModel => fields.str('ai_model');
  String? get analysisVersion => fields.str('analysis_version');
  int? get attempts => fields.integer('attempts');
  int? get maxAttempts => fields.integer('max_attempts');
  bool get hasReport => fields.boolean('has_report') ?? false;
  String? get lastError => fields.str('last_error');
  DateTime? get nextRetryAt => fields.date('next_retry_at');
  DateTime? get completedAt => fields.date('completed_at');
  DateTime? get updatedAt => fields.date('updated_at');
  JsonMap get _completeness => fields.nested('completeness');
  int? get sectionsOk => _completeness.integer('sections_ok');
  int? get sectionsTotal => _completeness.integer('sections_total');
  bool? get isComplete => _completeness.boolean('complete');
}

/// Negotiation stages in backend order (`NegotiationStageDto`).
/// The server validates transitions authoritatively.
abstract final class NegotiationStages {
  static const all = [
    'not_started',
    'researching',
    'ready_to_contact',
    'contacted',
    'replied',
    'negotiating',
    'proposal',
    'verbal_agreement',
    'won',
    'lost',
    'opted_out',
  ];
}
