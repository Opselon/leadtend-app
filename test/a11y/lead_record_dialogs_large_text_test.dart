// Large-text layout on the remaining lead record dialogs,
// sheets and menus — delete-lead, remove-tag, unlink-competitor
// and rerun-analysis confirms, the link-competitor evidence
// step, contact-point actions menu plus add/edit/delete, media
// reference add/delete, analysis job detail, intelligence
// profile editor, analysis point add/delete, share-link rotate
// options, negotiation event/assist/simulation forms and their
// result dialogs, proposal draft view and printable proposal,
// and on the leads list the new-lead form, possible-duplicates
// queue with its dismiss/merge/step-up dialogs, and the CSV
// import dialog. Denominator by grep for showDialog /
// showModalBottomSheet / PopupMenuButton / showMenu /
// showDatePicker / showTimePicker over lib/: 217 opener call
// sites, 37 of them in lib/features/crm_leads/.
//
// Exclusions with evidence: the draft/proposal decision and
// edit dialogs, assign-tag and link-competitor pickers, update
// negotiation, convert lead, generate draft/proposal and add
// activity note were probed in
// test/a11y/staff_dialogs_large_text_test.dart; bulk assign,
// bulk tag, bulk edit and purge-expired-coordinates were probed
// in test/a11y/staff_operations_dialogs_large_text_test.dart.
// The surfaces below are the crm_leads remainder, expanded to
// distinct add/edit/result variants (30 surfaces).
//
// 30 surfaces x 6 checks = 180 checks (360dp at 1.3x/2.0x light
// and dark, 1280dp at 2.0x dark, tap-target and labeled-target
// guidelines at 360dp 1.3x), all at a realistic 800dp viewport
// height so vertical fit inside each dialog is probed too;
// below-fold openers are scrolled to, never viewport-inflated. Each surface is opened through its
// real production control on the real lead detail or leads list
// page and proven by a content marker inside the dialog, sheet
// or menu itself.
//
// Fixture rows are test-only (example.com business with long
// names, subjects and notes so wrapping is exercised); no real
// customer data and no network — every repository is overridden
// with a fixture. Staff surfaces render only under the granted
// permission keys, mirroring /permissions/me; the full staff
// lead key set is granted so every permission-gated opener is
// present. Dependencies: the lead detail and leads list pages
// plus the leads, CRM completeness and profile repositories.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/repositories/crm_completeness_repository.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/lead_detail_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/golden_fonts.dart';

const _business = 'Example International Business Services Limited';
const _longNote =
    'Confirmed during the qualification call that the current '
    'website cannot take online bookings and that most new '
    'customers still arrive through word of mouth.';

JsonRecord _record(JsonMap fields) => JsonRecord(fields);

final class _FixtureLeadsRepository extends Fake implements LeadsRepository {
  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async {
    final lead = (await get('lead-1')).valueOrNull!;
    return Ok(Page(items: [lead], total: 1, limit: limit, offset: offset));
  }

  @override
  Future<Result<Lead>> get(String id) async => Ok(
    Lead(
      _record({
        'id': id,
        'business_name': _business,
        'status': 'qualified',
        'segment': 'no_website',
        'category': 'Business consulting and managed services',
        'city': 'Berlin',
        'country_code': 'DE',
        'address': 'Example Street 123, 10115 Berlin, Germany',
        'phone': '+49 30 555 0102',
        'email': 'operations@example.com',
        'website_url': 'https://example.com/business-services',
        'website_status': 'no_website',
        'rating': 4.8,
        'review_count': 132,
        'proposed_price_usd': 1200,
        'proposed_package': 'Managed website and CRM onboarding',
        'success_probability': 65,
        'do_not_contact': false,
        'notes': _longNote,
        'created_at': '2026-12-20T09:00:00Z',
        'updated_at': '2026-12-28T10:30:00Z',
      }),
    ),
  );

  @override
  Future<Result<List<JsonRecord>>> activities(String id) async => Ok([
    _record({
      'id': 'activity-1',
      'kind': 'note',
      'body':
          'Qualification call completed; the owner asked for a '
          'written proposal covering website, CRM and support.',
      'created_at': '2026-12-28T10:30:00Z',
    }),
  ]);

  @override
  Future<Result<LeadBrief>> brief(String id) async => const Ok(
    LeadBrief({
      'next_best_action': {
        'stage': 'qualified',
        'code': 'send_proposal',
        'title': 'Send the managed website proposal for approval',
        'detail':
            'The owner confirmed budget during the qualification '
            'call and is waiting for the written proposal.',
        'priority': 'high',
        'due_at': '2026-12-30T09:00:00Z',
      },
      'awaiting_approval_drafts': 1,
      'competitors': [
        {'id': 'competitor-1'},
      ],
      'analysis_points': [
        {'id': 'point-1'},
      ],
      'open_tasks': [
        {'id': 'task-1'},
      ],
      'recent_activities': [
        {'id': 'activity-1'},
      ],
      'intelligence': {'summary': 'present'},
      'negotiation': {'stage': 'discovery'},
      'latest_analysis_job': {'status': 'completed'},
    }),
  );

  @override
  Future<Result<LeadIntelligence?>> intelligence(String id) async => Ok(
    LeadIntelligence(
      _record({
        'summary':
            'Established local services business without a '
            'website; bookings still arrive by phone and most '
            'new customers find the business through referrals.',
        'source': 'ai_analysis',
        'overall_confidence': 82,
        'needs': ['Managed website', 'Online booking', 'CRM pipeline'],
        'pain_points': [
          'No online booking',
          'Missed calls outside opening hours',
        ],
        'recommended_services': ['managed_website', 'crm_onboarding'],
        'skills': ['Consulting', 'Managed services'],
        'capabilities': ['Local service delivery'],
        'talk_track':
            'Lead with the booking page and the missed-call '
            'problem, then show the CRM follow-up flow.',
        'objection_handling':
            'If price comes up, compare against one month of '
            'missed bookings rather than the build cost alone.',
        'location_notes': 'Central Berlin, walk-in customers daily',
        'region': 'Berlin-Brandenburg',
        'timezone': 'Europe/Berlin',
        'revenue_potential_min_usd': 800,
        'revenue_potential_max_usd': 1500,
        'revenue_potential_basis': 'Comparable local accounts',
        'team_size_min': 5,
        'team_size_max': 12,
        'team_size_basis': 'Public listings and the call',
        'evidence_citations': [
          {'url': 'https://example.com', 'quote': 'No website listed'},
        ],
        'updated_at': '2026-12-28T10:30:00Z',
      }),
    ),
  );

  @override
  Future<Result<NegotiationState?>> negotiation(String id) async => Ok(
    NegotiationState(
      _record({
        'stage': 'discovery',
        'stage_changed_at': '2026-12-27T09:00:00Z',
        'next_action':
            'Send the written proposal and book the decision '
            'call with both owners present',
        'next_action_due_at': '2026-12-30T09:00:00Z',
        'notes': _longNote,
        'updated_at': '2026-12-28T10:30:00Z',
      }),
    ),
  );

  @override
  Future<Result<List<NegotiationHistoryEntry>>> negotiationHistory(
    String id,
  ) async => Ok([
    NegotiationHistoryEntry(
      _record({
        'id': 'history-1',
        'from_stage': 'new',
        'to_stage': 'discovery',
        'reason': 'Qualification call completed with the owner',
        'created_at': '2026-12-27T09:00:00Z',
      }),
    ),
  ]);

  @override
  Future<Result<List<NegotiationEvent>>> negotiationEvents(String id) async =>
      Ok([
        NegotiationEvent(
          _record({
            'id': 'event-1',
            'kind': 'lead_reply',
            'actor_type': 'lead',
            'body':
                'Thanks for the call. Please send the proposal in '
                'writing so we can review it with our accountant.',
            'created_at': '2026-12-28T08:15:00Z',
          }),
        ),
      ]);

  @override
  Future<Result<NegotiationSession?>> negotiationSession(String id) async => Ok(
    NegotiationSession(
      _record({
        'id': 'session-1',
        'context_summary':
            'Discovery stage. The owner confirmed the '
            'booking problem and asked for a written '
            'proposal before the decision call.',
        'event_count': 3,
        'last_event_at': '2026-12-28T08:15:00Z',
        'next_best_action': {
          'title': 'Send the written proposal for approval',
          'detail': 'Both owners review it before the call.',
          'priority': 'high',
        },
        'summary': {
          'stage': 'discovery',
          'objections': [
            'Concerned the monthly fee keeps rising after '
                'the first year of the contract',
          ],
          'last_lead_reply_excerpt':
              'Please send the proposal in writing so we '
              'can review it with our accountant.',
          'last_ai_suggestion_excerpt':
              'Anchor the fee against missed bookings and '
              'offer a twelve-month price guarantee.',
        },
        'updated_at': '2026-12-28T10:30:00Z',
      }),
    ),
  );

  @override
  Future<Result<NegotiationAssist>> negotiationAssist(
    String id, {
    String? focus,
    String? channel,
  }) async => const Ok(
    NegotiationAssist({
      'objection_suggestions': [
        {
          'objection':
              'The monthly fee might keep rising after the '
              'first year of the contract',
          'response_angle':
              'Anchor the fee against one month of missed '
              'evening bookings and offer a twelve-month '
              'price guarantee in writing.',
          'evidence': 'Qualification call, 28 December',
        },
      ],
      'next_best_action': {
        'stage': 'discovery',
        'code': 'send_proposal',
        'title': 'Send the written proposal for approval',
        'detail': 'Both owners review it before the decision call.',
        'priority': 'high',
      },
      'draft': {
        'id': 'draft-2',
        'channel': 'email',
        'subject':
            'Your managed website and CRM proposal, as discussed '
            'on our call',
        'body':
            'Hello, thank you for the call. The monthly fee is '
            'fixed for the first twelve months, and the written '
            'proposal covers the website, online booking and '
            'CRM follow-up for the whole team.',
        'status': 'awaiting_approval',
        'generation_source': 'ai_draft',
        'created_at': '2026-12-28T11:00:00Z',
      },
      'generation_source': 'ai_assist',
      'guardrails_applied': ['never_sends', 'approval_queue_only'],
      'simulation': false,
    }),
  );

  @override
  Future<Result<NegotiationSimulation>> negotiationSimulate(
    String id, {
    required String scenario,
    int? turns,
  }) async => Ok(
    NegotiationSimulation({
      'simulation': true,
      'persisted': false,
      'label': 'Rehearsal simulation',
      'scenario': scenario,
      'turns': [
        {
          'speaker': 'simulated_lead',
          'text':
              'The monthly fee sounds high for a business of '
              'our size, and we already manage bookings by '
              'phone most of the time.',
        },
        {
          'speaker': 'simulated_operator',
          'text':
              'Evening requests are the ones being lost today; '
              'one recovered booking a month covers the fee, '
              'and the price is fixed for twelve months.',
        },
      ],
      'coaching_notes': [
        'Name the missed-booking cost before discussing the fee.',
        'Offer the twelve-month price guarantee in writing.',
      ],
      'generation_source': 'ai_simulation',
    }),
  );

  @override
  Future<Result<List<MessageDraft>>> drafts(String id) async => Ok([
    MessageDraft(
      _record({
        'id': 'draft-1',
        'channel': 'email',
        'subject':
            'Your managed website and CRM proposal, as discussed '
            'on our call',
        'body':
            'Hello, thank you for the call. As promised, here '
            'is the written proposal covering the managed '
            'website, online booking and CRM follow-up.',
        'status': 'awaiting_approval',
        'generation_source': 'ai_draft',
        'created_at': '2026-12-28T11:00:00Z',
      }),
    ),
  ]);

  ProposalDraft get _proposal => ProposalDraft(
    _record({
      'id': 'proposal-1',
      'lead_id': 'lead-1',
      'version': 2,
      'status': 'draft',
      'title':
          'Managed website, online booking and CRM onboarding '
          'proposal',
      'pricing_note':
          'Monthly fee fixed for the first twelve months, '
          'then reviewed together.',
      'generation_source': 'ai_draft',
      'created_at': '2026-12-28T11:30:00Z',
      'updated_at': '2026-12-28T12:00:00Z',
      'content': {
        'executive_summary':
            'A managed website with online booking and a CRM '
            'pipeline replaces phone-only bookings and '
            'spreadsheet follow-up for the whole team.',
        'observed_needs': [
          'Online booking outside opening hours',
          'One place to track every customer conversation',
        ],
        'approach': [
          'Launch the booking website first, then migrate '
              'the customer list into the CRM',
        ],
        'next_steps': [
          'Approve this proposal, then book the onboarding '
              'call with both owners',
        ],
        'unknowns': [
          'Whether the existing phone number can move to '
              'the new booking system',
        ],
        'evidence_citations': [
          {
            'field': 'website_status',
            'source': 'directory_listing',
            'detail': 'No website on the public listing',
          },
        ],
        'services': [
          {
            'slug': 'managed_website',
            'title': 'Managed website with online booking',
            'rationale':
                'Bookings currently arrive by phone only, '
                'so evening requests are lost.',
            'evidence': 'Qualification call, 28 December',
            'pricing_text': 'Included in the monthly plan',
            'match_score': 92,
            'approved_min_usd': 900,
            'approved_max_usd': 1400,
          },
        ],
      },
    }),
  );

  @override
  Future<Result<List<ProposalDraft>>> proposals(String id) async =>
      Ok([_proposal]);

  @override
  Future<Result<ProposalDraft>> proposalDraft(String proposalId) async =>
      Ok(_proposal);

  @override
  Future<Result<String>> printProposal(String proposalId) async => const Ok(
    '<h1>Managed website, online booking and CRM onboarding '
    'proposal</h1><p>A managed website with online booking and '
    'a CRM pipeline replaces phone-only bookings and '
    'spreadsheet follow-up for the whole team.</p><p>Monthly '
    'fee fixed for the first twelve months, then reviewed '
    'together.</p>',
  );

  @override
  Future<Result<ServiceMatches>> serviceMatches(String id) async => const Ok(
    ServiceMatches(
      basis:
          'Scored from the recorded website status, rating, '
          'review count and category of this lead.',
      matches: [
        ServiceMatch({
          'service_code': 'managed_website',
          'score': 92,
          'initial_offer': true,
          'reasons': [
            'No website recorded for this business',
            'Strong rating with many reviews to build on',
          ],
        }),
      ],
    ),
  );

  @override
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id) async => Ok([
    AnalysisPoint(
      _record({
        'id': 'point-1',
        'kind': 'opportunity',
        'text':
            'Evening booking requests are lost because the '
            'business only takes reservations by phone.',
        'source': 'ai_analysis',
        'confidence': 84,
        'evidence': 'Qualification call notes',
        'created_at': '2026-12-28T10:00:00Z',
      }),
    ),
  ]);

  AnalysisJob get _job => AnalysisJob(
    _record({
      'id': 'job-1',
      'lead_id': 'lead-1',
      'status': 'completed',
      'model': 'deepseek-v4.1',
      'prompt_version': 'lead-analysis-v12',
      'attempts': 1,
      'max_attempts': 3,
      'result': {
        'summary':
            'Established local services business without a '
            'website; bookings arrive by phone.',
        'needs': ['Managed website', 'Online booking'],
        'confidence': 82,
      },
      'created_at': '2026-12-28T09:30:00Z',
      'updated_at': '2026-12-28T09:45:00Z',
    }),
  );

  @override
  Future<Result<List<AnalysisJob>>> analysisJobs(String id) async => Ok([_job]);

  @override
  Future<Result<AnalysisJob>> analysisJob(String jobId) async => Ok(_job);

  @override
  Future<Result<List<CompetitorLink>>> competitors(String id) async => Ok([
    CompetitorLink(
      _record({
        'id': 'competitor-1',
        'other_lead_id': 'lead-2',
        'other_business_name': 'Example Rival Consulting Group Berlin',
        'relation': 'direct_competitor',
        'evidence_note':
            'Same category and district; runs online booking '
            'already.',
        'confidence': 76,
        'other_category': 'Business consulting',
        'other_city': 'Berlin',
      }),
    ),
  ]);

  @override
  Future<Result<List<LeadTag>>> tags(String id) async => Ok([
    LeadTag(_record({'id': 'tag-1', 'name': 'Qualified', 'lead_count': 42})),
    LeadTag(
      _record({
        'id': 'tag-2',
        'name': 'No website — high priority',
        'lead_count': 17,
      }),
    ),
  ]);

  @override
  Future<Result<List<LeadTag>>> allTags() async => Ok([
    LeadTag(_record({'id': 'tag-1', 'name': 'Qualified', 'lead_count': 42})),
    LeadTag(
      _record({
        'id': 'tag-3',
        'name': 'Website upgrade — decision maker confirmed',
        'lead_count': 8,
      }),
    ),
  ]);

  @override
  Future<Result<List<CompetitorSuggestion>>> competitorSuggestions(
    String id,
  ) async => const Ok([
    CompetitorSuggestion({
      'lead_id': 'lead-9',
      'business_name': 'Example Rival Consulting Group Berlin Mitte',
      'category': 'Business consulting and managed services',
      'city': 'Berlin',
      'match_basis': ['same_city', 'same_category'],
    }),
  ]);

  @override
  Future<Result<NextBestAction>> nextBestAction(String id) async => const Ok(
    NextBestAction({
      'stage': 'qualified',
      'code': 'send_proposal',
      'title': 'Send the managed website proposal for approval',
      'detail':
          'The owner confirmed budget during the qualification '
          'call and is waiting for the written proposal.',
      'priority': 'high',
      'due_at': '2026-12-30T09:00:00Z',
    }),
  );

  @override
  Future<Result<ShareableAnalysisLink?>> shareableAnalysis(String id) async =>
      const Ok(
        ShareableAnalysisLink({
          'status': 'active',
          'ai_status': 'ready',
          'generating': false,
          'version': 3,
          'view_count': 12,
          'generated_at': '2026-12-28T12:00:00Z',
          'expires_at': '2027-01-27T12:00:00Z',
          'last_viewed_at': '2026-12-29T08:00:00Z',
        }),
      );

  @override
  Future<Result<LeadAnalysisCoverage?>> analysisCoverage(String id) async =>
      const Ok(
        LeadAnalysisCoverage({
          'status': 'completed',
          'ai_status': 'ready',
          'ai_model': 'deepseek-v4.1',
          'analysis_version': 'analysis-v12',
          'attempts': 1,
          'max_attempts': 3,
          'has_report': true,
          'completed_at': '2026-12-28T09:45:00Z',
          'updated_at': '2026-12-28T09:45:00Z',
          'completeness': {
            'sections_ok': 9,
            'sections_total': 10,
            'complete': false,
          },
        }),
      );

  @override
  Future<Result<List<LeadContactPoint>>> leadContactPoints(String id) async =>
      Ok([
        LeadContactPoint(
          _record({
            'id': 'point-phone',
            'channel': 'phone',
            'value_raw': '+49 30 555 0102',
            'is_primary': true,
            'is_verified': true,
            'do_not_contact': false,
            'source': 'qualification_call',
          }),
        ),
        LeadContactPoint(
          _record({
            'id': 'point-email',
            'channel': 'email',
            'value_raw': 'operations@example.com',
            'is_primary': false,
            'is_verified': false,
            'do_not_contact': false,
            'source': 'directory_listing',
          }),
        ),
      ]);

  @override
  Future<Result<List<LeadMediaReference>>> leadMedia(String id) async => Ok([
    LeadMediaReference(
      _record({
        'id': 'media-1',
        'media_kind': 'photo',
        'url': 'https://example.com/photos/storefront-entrance.jpg',
        'source': 'directory_listing',
        'caption': 'Storefront entrance and signage',
        'captured_at': '2026-12-20T09:00:00Z',
        'created_at': '2026-12-20T09:05:00Z',
      }),
    ),
  ]);

  @override
  Future<Result<List<LeadProvenanceEntry>>> leadProvenance(String id) async =>
      const Ok([
        LeadProvenanceEntry({
          'attribute': 'website_status',
          'source': 'directory_listing',
          'source_url': 'https://example.com/listing/business-services',
          'method': 'public_listing_check',
          'verification_state': 'verified',
          'confidence': 88,
          'collected_at': '2026-12-20T09:00:00Z',
          'verified_at': '2026-12-21T09:00:00Z',
        }),
      ]);

  @override
  Future<Result<DuplicateReviewQueue>> duplicateReviews({
    String? status,
    int limit = 50,
  }) async => const Ok(
    DuplicateReviewQueue({
      'items': [
        {
          'id': 'review-1',
          'score': 91,
          'match_reasons': ['same_phone', 'same_city'],
          'status': 'pending',
          'seen_count': 3,
          'lead_a': {
            'id': 'lead-1',
            'business_name': _business,
            'city': 'Berlin',
            'country_code': 'DE',
            'category': 'Business consulting and managed services',
            'phone': '+49 30 555 0102',
            'status': 'qualified',
          },
          'lead_b': {
            'id': 'lead-7',
            'business_name': 'Example International Business Services GmbH',
            'city': 'Berlin',
            'country_code': 'DE',
            'category': 'Business consulting',
            'phone': '+49 30 555 0102',
            'status': 'new',
          },
        },
      ],
      'quality': {
        'pending': 1,
        'merged': 4,
        'dismissed': 2,
        'decided': 6,
        'basis': 'Precision counts human decisions only.',
      },
    }),
  );

  @override
  Future<Result<DuplicateDecisionResult>> mergeDuplicate(
    String reviewId, {
    required String keepLeadId,
  }) async => const Err(
    ForbiddenFailure(
      'Confirm it is you to continue.',
      code: 'step_up_required',
    ),
  );
}

final class _FixtureProfileRepository extends Fake
    implements ProfileRepository {
  @override
  Future<Result<void>> stepUp({String? password, String? code}) async =>
      const Ok(null);
}

final class _FixtureCompletenessRepository extends Fake
    implements CrmCompletenessRepository {
  @override
  Future<Result<CustomFieldValues>> values(
    String entityType,
    String entityId,
  ) async => Ok(
    CustomFieldValues(
      entityType: entityType,
      entityId: entityId,
      values: const {
        'managed_website_budget_range': '100_to_300',
        'decision_call_notes':
            'Both owners join the decision call on Thursday '
            'morning; the accountant reviews the proposal '
            'beforehand.',
      },
      definitions: const [
        CustomFieldDefinition(
          id: 'cf-1',
          workspaceId: 'ws-1',
          entityType: 'lead',
          key: 'managed_website_budget_range',
          label: 'Managed website and CRM budget range (monthly)',
          fieldType: 'select',
          options: ['under_100', '100_to_300', 'over_300'],
          required: true,
          helpText: 'Confirmed during the qualification call',
          position: 0,
        ),
        CustomFieldDefinition(
          id: 'cf-2',
          workspaceId: 'ws-1',
          entityType: 'lead',
          key: 'decision_call_notes',
          label: 'Decision call preparation notes',
          fieldType: 'text',
          options: [],
          required: false,
          position: 1,
        ),
      ],
    ),
  );

  @override
  Future<Result<Page<CrmTimelineEntry>>> timeline(
    String entityType,
    String entityId, {
    List<String> kinds = const [],
    int limit = 50,
    int offset = 0,
  }) async => Ok(
    Page(
      total: 1,
      limit: limit,
      offset: offset,
      items: [
        CrmTimelineEntry(
          id: 'timeline-1',
          kind: 'activity',
          title: 'Qualification call completed with the owner',
          detail:
              'Budget confirmed; written proposal requested '
              'for both owners and their accountant.',
          occurredAt: DateTime.utc(2026, 12, 28, 10, 30),
        ),
      ],
    ),
  );
}

const _permissions = <String>[
  Perm.leadsView,
  Perm.leadsCreate,
  Perm.leadsUpdate,
  Perm.leadsStatus,
  Perm.leadsDelete,
  Perm.leadsConvert,
  Perm.leadsShareAnalysis,
  Perm.leadsDuplicatesView,
  Perm.leadsDuplicatesManage,
  Perm.leadsImport,
  Perm.intelligenceView,
  Perm.intelligenceUpdate,
  Perm.negotiationView,
  Perm.negotiationUpdate,
  Perm.aiDraftsView,
  Perm.aiDraftsGenerate,
  Perm.aiDraftsUpdate,
  Perm.proposalsView,
  Perm.proposalsCreate,
  Perm.proposalsApprove,
  Perm.serviceMatchesView,
  Perm.leadAiFieldsView,
  Perm.leadAiFieldsUpdate,
  Perm.aiAnalysisView,
  Perm.aiAnalysisRun,
  Perm.analysisCoverageManage,
  Perm.competitorsView,
  Perm.competitorsManage,
  Perm.tagsView,
  Perm.tagsAssign,
  Perm.leadContactView,
  Perm.leadContactUpdate,
  Perm.mediaView,
  Perm.mediaManage,
  Perm.leadProvenanceView,
  Perm.approvalsDecide,
  Perm.crmCustomFieldsView,
  Perm.crmTimelineView,
];

Widget _app(Widget page, {required bool light, required double scale}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            for (final key in _permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
      leadsRepositoryProvider.overrideWithValue(_FixtureLeadsRepository()),
      profileRepositoryProvider.overrideWithValue(_FixtureProfileRepository()),
      crmCompletenessRepositoryProvider.overrideWithValue(
        _FixtureCompletenessRepository(),
      ),
    ],
    // A real router: detail pages read GoRouter state while
    // building (back affordance), exactly as in production.
    child: MaterialApp.router(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(body: page),
          ),
          GoRoute(
            path: '/crm/leads/:id',
            builder: (context, state) =>
                const Scaffold(body: Text('Lead detail')),
          ),
        ],
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 250)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  // Realistic phone height: vertical fit inside the dialog is
  // part of the probe, so openers below the fold are scrolled
  // to (see _tap) instead of inflating the viewport.
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await _settle(tester);
}

/// Jumps the page scroll position in viewport steps until
/// [finder] is built (the lead detail page stacks every staff
/// section in one lazy list, so below-fold openers do not exist
/// until scrolled to). Direct jumps keep this fast and exact.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isNotEmpty) return;
  final state = tester.state<ScrollableState>(find.byType(Scrollable).first);
  for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
    final position = state.position;
    final target = (position.pixels + 700).clamp(0.0, position.maxScrollExtent);
    if (target == position.pixels) break;
    position.jumpTo(target);
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Scrolls the main page list until [finder] sits inside the
/// phone-height viewport. Scrollable.ensureVisible computes a
/// wrong offset for this page (one huge stacked child), so the
/// jump is computed from the target rect directly.
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  // Inside a dialog the dialog's own scroll view is the right
  // one to move; the manual page jump below would scroll the
  // page behind the dialog instead.
  final inDialog = find
      .ancestor(of: finder, matching: find.byType(AlertDialog))
      .evaluate()
      .isNotEmpty;
  if (inDialog) {
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pump(const Duration(milliseconds: 300));
    return;
  }
  for (var i = 0; i < 6; i++) {
    final rect = tester.getRect(finder);
    final viewHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    if (rect.top >= 56 && rect.bottom <= viewHeight) return;
    final state = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final position = state.position;
    position.jumpTo(
      (position.pixels + rect.center.dy - viewHeight / 2).clamp(
        0.0,
        position.maxScrollExtent,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Scroll the page until the opener is built (the lead detail
  // page stacks every staff section in one lazy list).
  await _scrollTo(tester, finder);
  await _reveal(tester, finder.first);
  await tester.tap(finder.first, warnIfMissed: false);
  await _settle(tester);
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

Future<void> _tapKey(WidgetTester tester, String key) =>
    _tap(tester, find.byKey(Key(key)));

Future<void> _tapTooltip(WidgetTester tester, String tooltip) =>
    _tap(tester, find.byTooltip(tooltip));

/// Expands the proposal expansion tile so its body (refresh /
/// printable actions) is built and probed too.
Future<void> _expandProposalTile(WidgetTester tester) async {
  await _tap(
    tester,
    find.text(
      'Managed website, online booking and CRM onboarding '
      'proposal',
    ),
  );
}

typedef _Surface = ({
  Widget Function() page,
  Future<void> Function(WidgetTester tester) open,
  String marker,
});

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget leadPage() => const LeadDetailPage(leadId: 'lead-1');
  Widget leadsPage() => const LeadsPage();

  _Surface detail(
    Future<void> Function(WidgetTester tester) open,
    String marker,
  ) => (page: leadPage, open: open, marker: marker);

  _Surface list(
    Future<void> Function(WidgetTester tester) open,
    String marker,
  ) => (page: leadsPage, open: open, marker: marker);

  Future<void> openContactMenu(WidgetTester tester) =>
      _tap(tester, find.byTooltip('Contact point actions').last);

  Future<void> openDuplicates(WidgetTester tester) =>
      _tapKey(tester, 'leads-duplicates-button');

  final surfaces = <String, _Surface>{
    'delete lead confirm dialog': detail(
      (t) => _tapKey(t, 'lead-delete-button'),
      'Delete this lead?',
    ),
    'remove tag confirm dialog': detail((t) async {
      await _scrollTo(t, find.text('Qualified (42)'));
      final chip = find.ancestor(
        of: find.text('Qualified (42)'),
        matching: find.byType(Chip),
      );
      await _reveal(t, chip.first);
      await t.tap(
        find.descendant(of: chip.first, matching: find.byType(Icon)).last,
        warnIfMissed: false,
      );
      await _settle(t);
    }, 'Remove tag'),
    'unlink competitor confirm dialog': detail(
      (t) => _tapTooltip(t, 'Unlink Example Rival Consulting Group Berlin'),
      'Only the link is removed',
    ),
    'rerun analysis confirm dialog': detail(
      (t) => _tapText(t, 'Rerun analysis'),
      'Rerun analysis?',
    ),
    'link competitor evidence dialog': detail((t) async {
      await _tapText(t, 'Link competitor');
      await _tapText(t, 'Example Rival Consulting Group Berlin Mitte');
    }, 'Evidence note (required)'),
    'contact point actions menu': detail(openContactMenu, 'Make primary'),
    'add contact point dialog': detail(
      (t) => _tapKey(t, 'lead-contact-add'),
      'Primary for this channel',
    ),
    'edit contact point dialog': detail((t) async {
      await openContactMenu(t);
      await _tap(
        t,
        find.descendant(
          of: find.byType(PopupMenuItem<String>),
          matching: find.text('Edit'),
        ),
      );
    }, 'Edit contact point'),
    'delete contact point confirm dialog': detail((t) async {
      await openContactMenu(t);
      await _tap(
        t,
        find.descendant(
          of: find.byType(PopupMenuItem<String>),
          matching: find.text('Delete'),
        ),
      );
    }, 'Delete contact point?'),
    'add media reference dialog': detail(
      (t) => _tapKey(t, 'lead-media-add'),
      'Caption (optional)',
    ),
    'delete media reference confirm dialog': detail(
      (t) => _tapTooltip(t, 'Delete media reference'),
      'Delete media reference?',
    ),
    'analysis job detail dialog': detail(
      (t) => _tap(t, find.textContaining('Attempt 1/3')),
      'Result summary',
    ),
    'edit intelligence profile dialog': detail(
      (t) => _tapKey(t, 'intelligence-edit-button'),
      'Edit intelligence profile',
    ),
    'add analysis point dialog': detail(
      (t) => _tapKey(t, 'analysis-point-add-button'),
      'Confidence (0–100, blank = unknown)',
    ),
    'delete analysis point confirm dialog': detail(
      (t) => _tapTooltip(t, 'Delete analysis point'),
      'Delete this analysis point?',
    ),
    'rotate share link options dialog': detail(
      (t) => _tapText(t, 'Rotate link'),
      'Expires in 30 days',
    ),
    'record negotiation event dialog': detail(
      (t) => _tapKey(t, 'negotiation-record-event'),
      'Record negotiation event',
    ),
    'negotiation assist dialog': detail(
      (t) => _tapKey(t, 'negotiation-assist'),
      'Objection or focus (optional)',
    ),
    'assist suggestions result dialog': detail((t) async {
      await _tapKey(t, 'negotiation-assist');
      await _tap(
        t,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Get assist'),
        ),
      );
    }, 'Assist suggestions'),
    'rehearsal simulation dialog': detail(
      (t) => _tapKey(t, 'negotiation-simulate'),
      'Rehearsal simulation',
    ),
    'simulation result dialog': detail((t) async {
      await _tapKey(t, 'negotiation-simulate');
      await t.enterText(
        find.byKey(const Key('negotiation-simulate-scenario')),
        'Owner says the monthly price is too high for the team',
      );
      await t.pump(const Duration(milliseconds: 300));
      await _tapText(t, 'Run simulation');
    }, 'Simulation — rehearsal only'),
    'proposal draft view dialog': detail((t) async {
      await _expandProposalTile(t);
      await _tapText(t, 'Refresh draft');
    }, 'Draft ID: proposal-1'),
    'printable proposal dialog': detail((t) async {
      await _expandProposalTile(t);
      await _tapText(t, 'Printable version');
    }, 'Printable proposal'),
    'new lead dialog': list(
      (t) => _tapKey(t, 'leads-create-button'),
      'Create lead',
    ),
    'possible duplicates dialog': list(
      openDuplicates,
      'Possible duplicate leads',
    ),
    'dismiss duplicate dialog': list((t) async {
      await openDuplicates(t);
      await _tap(t, find.byKey(const Key('duplicate-review-dismiss-review-1')));
    }, 'Dismiss as not duplicates?'),
    'merge duplicate dialog': list((t) async {
      await openDuplicates(t);
      await _tap(t, find.byKey(const Key('duplicate-review-merge-review-1')));
    }, 'Merge duplicate leads?'),
    'duplicate merge step-up dialog': list((t) async {
      await openDuplicates(t);
      await _tap(t, find.byKey(const Key('duplicate-review-merge-review-1')));
      await _tapKey(t, 'duplicate-merge-keep-a');
      await _tapKey(t, 'duplicate-merge-confirm');
    }, 'Authenticator code'),
    'import leads csv dialog': list(
      (t) => _tapKey(t, 'leads-import-button'),
      'Supported headers:',
    ),
    'import leads csv confirm dialog': list((t) async {
      await _tapKey(t, 'leads-import-button');
      await t.enterText(
        find.byKey(const Key('lead-import-csv')),
        'business_name,city\nExample Bakery Berlin,Berlin',
      );
      await t.pump(const Duration(milliseconds: 300));
      await _tapKey(t, 'lead-import-submit');
    }, 'data row(s)?'),
  };

  for (final entry in surfaces.entries) {
    group('${entry.key} at large text', () {
      Future<void> pumpSurface(
        WidgetTester tester, {
        required bool light,
        required double scale,
        required bool wide,
      }) async {
        await _pump(
          tester,
          _app(entry.value.page(), light: light, scale: scale),
          size: Size(wide ? 1280 : 360, 800),
        );
        await entry.value.open(tester);
        expect(
          find.textContaining(entry.value.marker),
          findsWidgets,
          reason: '${entry.key} marker not rendered',
        );
      }

      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await pumpSurface(
                tester,
                light: light,
                scale: scale,
                wide: false,
              );
              expect(
                tester.takeException(),
                isNull,
                reason: '${entry.key} overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await pumpSurface(tester, light: false, scale: 2, wide: true);
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpSurface(tester, light: true, scale: 1.3, wide: false);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
