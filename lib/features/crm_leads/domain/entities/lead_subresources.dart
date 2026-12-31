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
  String? get model => fields.str('model');
  String? get promptVersion => fields.str('prompt_version');
  String? get leadId => fields.str('lead_id');
  String? get reviewedBy => fields.str('reviewed_by');
  DateTime? get updatedAt => record.updatedAt;

  /// Generation basis the server recorded, when present: a
  /// string stays verbatim, a list joins, an object renders its
  /// entries — never invented when absent.
  String? get basedOn {
    final raw = fields['based_on'];
    if (raw is String && raw.isNotEmpty) return raw;
    if (raw is List) {
      final parts = raw.whereType<String>().toList();
      return parts.isEmpty ? null : parts.join(', ');
    }
    if (raw is Map && raw.isNotEmpty) {
      return raw.entries.map((e) => '${e.key}: ${e.value}').join(', ');
    }
    return null;
  }

  String? get printPath => fields.str('print_path');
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
  List<JsonMap> get evidenceCitations =>
      _content.nestedList('evidence_citations');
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

  String get id => record.id;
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

  String get id => record.id;
  String? get leadId => fields.str('lead_id');
  String? get status => fields.str('status');
  String? get promptVersion => fields.str('prompt_version');
  String? get model => fields.str('model');
  String? get batchId => fields.str('batch_id');
  DateTime? get availableAt => fields.date('available_at');
  DateTime? get updatedAt => record.updatedAt;

  /// Structured result, present only on success. Kept raw; the UI
  /// shows a capped summary, never an unbounded dump.
  Object? get result => fields['result'];
  bool get hasResult => fields['result'] != null;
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

/// Negotiation session (`GET|POST /leads/{id}/negotiation/session`
/// [contextSummary] is the server-built compact summary;
/// [summary] carries the structured excerpts. Reading never creates
/// a session — creation is the explicit POST (`negotiation.update`).
final class NegotiationSession {
  const NegotiationSession(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;
  JsonMap get _summary => fields.nested('summary');

  String get id => record.id;
  String get contextSummary => fields.str('context_summary') ?? '';
  int get eventCount => fields.integer('event_count') ?? 0;
  DateTime? get lastEventAt => fields.date('last_event_at');
  DateTime? get updatedAt => record.updatedAt;
  NextBestAction get nextBestAction =>
      NextBestAction(fields.nested('next_best_action'));
  String? get summaryStage => _summary.str('stage');
  List<String> get objections => _summary.stringList('objections');
  String? get lastLeadReplyExcerpt => _summary.str('last_lead_reply_excerpt');
  String? get lastAiSuggestionExcerpt =>
      _summary.str('last_ai_suggestion_excerpt');
}

/// Event kinds an operator may record (`POST .../negotiation/events`).
/// Recording is internal only — nothing is sent to the lead.
abstract final class NegotiationEventKinds {
  static const all = ['operator_note', 'lead_reply', 'objection'];
}

/// Channels an assist draft can be written for (`DraftChannelDto`).
abstract final class DraftChannels {
  static const all = [
    'email',
    'whatsapp',
    'instagram',
    'telegram',
    'sms',
    'other',
  ];
}

final class ObjectionSuggestion {
  const ObjectionSuggestion(this.fields);
  final JsonMap fields;

  String get objection => fields.str('objection') ?? '';
  String get responseAngle => fields.str('response_angle') ?? '';
  String get evidence => fields.str('evidence') ?? '';
}

/// Assist result (`POST .../negotiation/assist`, `negotiation.update`).
/// Server-computed suggestions; [draft] sits in the approval queue
/// and was NOT sent. [simulation] is always false for assist.
final class NegotiationAssist {
  const NegotiationAssist(this.fields);
  final JsonMap fields;

  List<ObjectionSuggestion> get suggestions => fields
      .nestedList('objection_suggestions')
      .map(ObjectionSuggestion.new)
      .toList(growable: false);
  NextBestAction get nextBestAction =>
      NextBestAction(fields.nested('next_best_action'));
  MessageDraft get draft => MessageDraft(JsonRecord(fields.nested('draft')));
  String? get generationSource => fields.str('generation_source');
  List<String> get guardrails => fields.stringList('guardrails_applied');
  bool get simulation => fields.boolean('simulation') ?? false;
}

final class SimulationTurn {
  const SimulationTurn(this.fields);
  final JsonMap fields;

  String? get speaker => fields.str('speaker');
  String get text => fields.str('text') ?? '';
  bool get isLead => speaker == 'simulated_lead';
}

/// Rehearsal simulation (`POST .../negotiation/simulate`,
/// `negotiation.view`). Always a labelled simulation: the lead side
/// is fictional, and nothing is persisted as conversation.
final class NegotiationSimulation {
  const NegotiationSimulation(this.fields);
  final JsonMap fields;

  bool get simulation => fields.boolean('simulation') ?? true;
  bool get persisted => fields.boolean('persisted') ?? false;
  String? get label => fields.str('label');
  String get scenario => fields.str('scenario') ?? '';
  List<SimulationTurn> get turns => fields
      .nestedList('turns')
      .map(SimulationTurn.new)
      .toList(growable: false);
  List<String> get coachingNotes => fields.stringList('coaching_notes');
  String? get generationSource => fields.str('generation_source');
}

final class NegotiationBoardEntry {
  const NegotiationBoardEntry(this.fields);
  final JsonMap fields;

  String get leadId => fields.str('lead_id') ?? '';
  String get businessName => fields.str('business_name') ?? 'Unknown business';
  String? get city => fields.str('city');
  String? get category => fields.str('category');
  String? get stage => fields.str('stage');
  DateTime? get stageChangedAt => fields.date('stage_changed_at');
  String? get nextAction => fields.str('next_action');
  DateTime? get nextActionDueAt => fields.date('next_action_due_at');
  String? get assignedTo => fields.str('assigned_to');
  bool get doNotContact => fields.boolean('do_not_contact') ?? false;
}

final class NegotiationStageCount {
  const NegotiationStageCount(this.fields);
  final JsonMap fields;

  String? get stage => fields.str('stage');
  int get count => fields.integer('count') ?? 0;
}

/// Stage board (`GET /negotiation/board`, `negotiation.view`): one
/// page of entries plus unfiltered per-stage counts. The server
/// scopes rows to the caller's assignment scope.
final class NegotiationBoard {
  const NegotiationBoard(this.fields);
  final JsonMap fields;

  List<NegotiationBoardEntry> get items => fields
      .nestedList('items')
      .map(NegotiationBoardEntry.new)
      .toList(growable: false);
  int get total => fields.integer('total') ?? 0;
  int get limit => fields.integer('limit') ?? 0;
  int get offset => fields.integer('offset') ?? 0;
  List<NegotiationStageCount> get stageCounts => fields
      .nestedList('stage_counts')
      .map(NegotiationStageCount.new)
      .toList(growable: false);
  int get allStagesTotal =>
      stageCounts.fold(0, (sum, entry) => sum + entry.count);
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

/// Lead contact point (`GET /leads/{id}/contact-points`,
/// `fields.lead.contact.view`; writes need
/// `fields.lead.contact.update`). Values are staff PII:
/// shown only behind the view key and never cached by the app.
final class LeadContactPoint {
  const LeadContactPoint(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String? get channel => fields.str('channel');
  String get valueRaw => fields.str('value_raw') ?? '';
  String? get valueNormalized => fields.str('value_normalized');
  bool get isPrimary => fields.boolean('is_primary') ?? false;
  bool get isVerified => fields.boolean('is_verified') ?? false;
  bool get doNotContact => fields.boolean('do_not_contact') ?? false;
  String? get source => fields.str('source');
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => record.updatedAt;
}

/// Contact-point channels in backend order (`ContactChannelDto`).
abstract final class ContactChannels {
  static const all = [
    'whatsapp',
    'instagram',
    'website',
    'email',
    'phone',
    'mobile',
    'telegram',
    'facebook',
    'linkedin',
  ];
}

/// Lead media reference (`GET /leads/{id}/media`, `media.view`;
/// writes need `media.manage`). A reference only: the app
/// shows the URL as text and never fetches/renders the remote
/// asset, so viewing a lead makes no third-party request.
final class LeadMediaReference {
  const LeadMediaReference(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String? get mediaKind => fields.str('media_kind');
  String get url => fields.str('url') ?? '';
  String? get source => fields.str('source');
  String? get caption => fields.str('caption');
  DateTime? get capturedAt => fields.date('captured_at');
  DateTime? get createdAt => record.createdAt;

  /// Allowlisted provenance keys only, as returned by the server.
  JsonMap get provenance => fields.nested('provenance');
}

/// Media kinds (`MediaKindDto`).
abstract final class MediaKinds {
  static const all = ['photo', 'video'];
}

/// One per-attribute provenance row (`GET /leads/{id}/provenance`,
/// `fields.lead.provenance.view`). Keys mirror the
/// backend `crm.attribute_provenance` row returned verbatim;
/// missing values stay null and are never invented.
final class LeadProvenanceEntry {
  const LeadProvenanceEntry(this.fields);
  final JsonMap fields;

  String get attribute => fields.str('attribute') ?? '';
  String? get source => fields.str('source');
  String? get sourceUrl => fields.str('source_url');
  String? get method => fields.str('method');
  String? get verificationState => fields.str('verification_state');
  int? get confidence => fields.integer('confidence');
  DateTime? get collectedAt => fields.date('collected_at');
  DateTime? get verifiedAt => fields.date('verified_at');
  DateTime? get updatedAt => fields.date('updated_at');
}

/// Analysis-point kinds (`AnalysisKindDto`, create).
abstract final class AnalysisKinds {
  static const all = ['strength', 'weakness', 'opportunity', 'approach'];
}

/// Soft-delete receipt (`DELETE /leads/{id}`): the lead
/// lands in trash and stays restorable until [restoreUntil]
/// (restore shipped in). Values are the server's own.
final class LeadTrashReceipt {
  const LeadTrashReceipt(this.fields);
  final JsonMap fields;

  String get id => fields.str('id') ?? '';
  String? get label => fields.str('label');
  DateTime? get deletedAt => fields.date('deleted_at');
  DateTime? get restoreUntil => fields.date('restore_until');
}
