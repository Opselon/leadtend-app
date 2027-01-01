// Large-text layout on the staff detail pages — lead, contact,
// account, opportunity, submission, segment, task, approval and
// the staff support thread: each page must render without
// overflow at accessibility text sizes on a narrow phone and on
// desktop, in both themes, and pass the tap-target and
// labeled-target guidelines. This finishes the staff surface
// probe: every staff list surface and now every staff detail
// page is covered.
//
// Fixture rows are test-only (example.com businesses with long
// names, subjects and notes so wrapping is exercised, plus
// realistic short values such as a phone number); no real
// customer data. Dependencies: the pages under test plus their
// repositories, overridden here so no network is touched. Staff
// modules render only under the granted permission keys,
// mirroring /permissions/me; the full staff key set is granted
// so every permission-gated section of each page is probed.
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
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_detail_pages.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/domain/repositories/growth_repository.dart';
import 'package:leadtend_app/features/crm_growth/presentation/pages/growth_detail_pages.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/lead_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/repositories/operations_repository.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/approval_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/task_detail_page.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/repositories/pipeline_repository.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/opportunity_detail_page.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_chat_repository.dart';
import 'package:leadtend_app/features/support/presentation/pages/chat_pages.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/golden_fonts.dart';

const _business = 'Example International Business Services Limited';
const _contactName = 'Alexandra Example-Wellington';
const _longNote =
    'Confirmed during the qualification call that the current '
    'website cannot take online bookings and that most new '
    'customers still arrive through word of mouth.';

JsonRecord _record(JsonMap fields) => JsonRecord(fields);

final class _FixtureLeadsRepository extends Fake implements LeadsRepository {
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

  @override
  Future<Result<List<ProposalDraft>>> proposals(String id) async => Ok([
    ProposalDraft(
      _record({
        'id': 'proposal-1',
        'lead_id': id,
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
    ),
  ]);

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

  @override
  Future<Result<List<AnalysisJob>>> analysisJobs(String id) async => Ok([
    AnalysisJob(
      _record({
        'id': 'job-1',
        'lead_id': id,
        'status': 'completed',
        'model': 'deepseek-v4.1',
        'attempts': 1,
        'max_attempts': 3,
        'created_at': '2026-12-28T09:30:00Z',
        'updated_at': '2026-12-28T09:45:00Z',
      }),
    ),
  ]);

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
}

final class _FixtureDirectoryRepository extends Fake
    implements DirectoryRepository {
  DirectoryContact get _contact => DirectoryContact(
    id: 'contact-1',
    fullName: _contactName,
    accountId: 'account-1',
    accountName: _business,
    jobTitle: 'Head of Operations and Customer Success',
    notes: _longNote,
    isDecisionMaker: true,
    decisionRole: 'Final approver for website and CRM spend',
    createdAt: DateTime.utc(2026, 12, 20),
    updatedAt: DateTime.utc(2026, 12, 28),
  );

  DirectoryAccount get _account => DirectoryAccount(
    id: 'account-1',
    name: _business,
    domain: 'example-international-business-services.com',
    industry: 'Business consulting and managed services',
    city: 'Berlin',
    countryCode: 'DE',
    notes: _longNote,
    contactCount: 4,
    opportunityCount: 2,
    relationshipType: 'customer',
    createdAt: DateTime.utc(2026, 12, 20),
    updatedAt: DateTime.utc(2026, 12, 28),
  );

  @override
  Future<Result<DirectoryContact>> contact(String id) async => Ok(_contact);

  @override
  Future<Result<DirectoryAccount>> account(String id) async => Ok(_account);

  @override
  Future<Result<Page<DirectoryContact>>> contacts({
    String? search,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async =>
      Ok(Page(items: [_contact], total: 1, limit: limit, offset: offset));

  @override
  Future<Result<List<DirectoryContactPoint>>> contactPoints(
    DirectoryTarget target,
    String ownerId,
  ) async => const Ok([
    DirectoryContactPoint(
      id: 'point-phone',
      channel: 'phone',
      value: '+49 30 555 0102',
      isPrimary: true,
      isVerified: true,
      source: 'qualification_call',
    ),
    DirectoryContactPoint(
      id: 'point-email',
      channel: 'email',
      value: 'operations@example.com',
      source: 'directory_listing',
    ),
  ]);
}

final class _FixturePipelineRepository extends Fake
    implements PipelineRepository {
  @override
  Future<Result<Opportunity>> opportunity(String id) async => Ok(
    Opportunity(
      id: id,
      stageId: 'stage-proposal',
      name: 'Managed website and CRM onboarding for $_business',
      status: 'open',
      accountId: 'account-1',
      accountName: _business,
      leadId: 'lead-1',
      leadBusinessName: _business,
      amountUsd: 1200,
      probabilityPercent: 65,
      serviceCode: 'managed_website',
      expectedCloseDate: DateTime.utc(2027, 1, 15),
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 28),
    ),
  );

  @override
  Future<Result<List<PipelineStage>>> stages() async => const Ok([
    PipelineStage(id: 'stage-discovery', name: 'Discovery', position: 0),
    PipelineStage(
      id: 'stage-proposal',
      name: 'Proposal sent and awaiting decision',
      position: 1,
    ),
    PipelineStage(id: 'stage-won', name: 'Won', position: 2, isWon: true),
  ]);

  @override
  Future<Result<List<OpportunityHistoryEntry>>> opportunityHistory(
    String id,
  ) async => Ok([
    OpportunityHistoryEntry(
      id: 'history-1',
      fromStageId: 'stage-discovery',
      toStageId: 'stage-proposal',
      reason:
          'Written proposal sent after the qualification call '
          'with both owners',
      createdAt: DateTime.utc(2026, 12, 28, 11, 30),
    ),
  ]);
}

final class _FixtureGrowthRepository extends Fake implements GrowthRepository {
  @override
  Future<Result<ContactSubmission>> submission(String id) async => Ok(
    ContactSubmission(
      id: id,
      name: _contactName,
      email: 'alexandra.example-wellington@example.com',
      message:
          'Hello, we run a local services business in Berlin '
          'and still take every booking by phone. Could you '
          'show us what a managed website with online booking '
          'and a CRM would cost per month, and how long the '
          'setup usually takes for a team of our size?',
      status: 'new',
      company: _business,
      serviceInterest: 'managed_website',
      sourcePage: 'https://leadtend.tech/services/managed-website',
      consentGivenAt: DateTime.utc(2026, 12, 28, 9),
      createdAt: DateTime.utc(2026, 12, 28, 9),
      updatedAt: DateTime.utc(2026, 12, 28, 9),
    ),
  );

  @override
  Future<Result<SavedSegment>> segment(String id) async => Ok(
    SavedSegment(
      id: id,
      name: 'Qualified businesses without a website in Germany',
      definition: const SegmentDefinition(
        category: 'Business consulting and managed services',
        city: 'Berlin',
        countryCode: 'DE',
        status: 'qualified',
        segment: 'no_website',
        hasChannel: 'phone',
        minRating: 4.5,
        minReviewCount: 50,
      ),
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 28),
    ),
  );

  @override
  Future<Result<Page<SegmentLead>>> executeSegment(
    String id, {
    int limit = 50,
    int offset = 0,
  }) async => Ok(
    Page(
      total: 1,
      limit: limit,
      offset: offset,
      items: const [
        SegmentLead(
          id: 'lead-1',
          businessName: _business,
          category: 'Business consulting and managed services',
          city: 'Berlin',
          countryCode: 'DE',
          status: 'qualified',
          segment: 'no_website',
          rating: 4.8,
          reviewCount: 132,
        ),
      ],
    ),
  );
}

final class _FixtureOperationsRepository extends Fake
    implements OperationsRepository {
  @override
  Future<Result<CrmTask>> taskDetail(String id) async => Ok(
    CrmTask(
      _record({
        'id': id,
        'title':
            'Send the written proposal and book the decision '
            'call with both owners',
        'notes': _longNote,
        'due_at': '2026-12-30T09:00:00Z',
        'lead_id': 'lead-1',
        'assignee_user_id': 'user-1',
        'version': 3,
        'created_at': '2026-12-28T10:30:00Z',
        'updated_at': '2026-12-28T12:00:00Z',
      }),
    ),
  );

  @override
  Future<Result<ApprovalReview>> approvalReview(String kind, String id) async =>
      Ok(
        ApprovalReview(
          _record({
            'id': id,
            'kind': kind,
            'lead_id': 'lead-1',
            'business_name': _business,
            'status': 'draft',
            'version': 2,
            'title':
                'Managed website, online booking and CRM onboarding '
                'proposal',
            'body':
                'A managed website with online booking and a CRM '
                'pipeline replaces phone-only bookings and '
                'spreadsheet follow-up for the whole team.',
            'channel': 'email',
            'origin': 'ai_draft',
            'generation_source': 'ai_draft',
            'pricing_note':
                'Monthly fee fixed for the first twelve months, '
                'then reviewed together.',
            'sent': false,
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
                  'approved_min_usd': 900,
                  'approved_max_usd': 1400,
                },
              ],
            },
          }),
        ),
      );

  @override
  Future<Result<List<ApprovalEvent>>> approvalHistory(
    String kind,
    String id,
  ) async => Ok([
    ApprovalEvent(
      _record({
        'id': 'event-1',
        'action': 'edited',
        'note':
            'Pricing note clarified: the monthly fee is fixed '
            'for the first twelve months.',
        'actor_user_id': 'user-1',
        'created_at': '2026-12-28T12:00:00Z',
        'diff': [
          {
            'field': 'pricing_note',
            'before': 'Monthly fee as discussed',
            'after': 'Monthly fee fixed for twelve months',
          },
        ],
      }),
    ),
  ]);
}

final class _FixtureSupportChatRepository extends Fake
    implements SupportChatRepository {
  @override
  Future<Result<List<SupportChatMessage>>> staffMessages(
    String conversationId,
  ) async => Ok([
    SupportChatMessage(
      id: 'message-1',
      body:
          'Hello, could you confirm when the first draft of '
          'our website will be ready for review?',
      senderRole: 'customer',
      createdAt: DateTime.utc(2026, 12, 28, 10),
    ),
    SupportChatMessage(
      id: 'message-2',
      body: 'Thanks!',
      senderRole: 'customer',
      createdAt: DateTime.utc(2026, 12, 28, 10, 5),
    ),
    SupportChatMessage(
      id: 'message-3',
      body:
          'Hello Alexandra, the first draft is scheduled for '
          'Thursday morning and we will send the review link '
          'here as soon as it is ready.',
      senderRole: 'staff',
      createdAt: DateTime.utc(2026, 12, 28, 10, 20),
    ),
  ]);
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
  Perm.leadsUpdate,
  Perm.leadsStatus,
  Perm.leadsDelete,
  Perm.leadsConvert,
  Perm.leadsShareAnalysis,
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
  Perm.contactsView,
  Perm.contactsUpdate,
  Perm.contactsDelete,
  Perm.accountsView,
  Perm.accountsUpdate,
  Perm.accountsDelete,
  Perm.opportunitiesView,
  Perm.opportunitiesUpdate,
  Perm.opportunitiesDelete,
  Perm.pipelineStagesView,
  Perm.contactSubmissionsView,
  Perm.contactSubmissionsManage,
  Perm.segmentsView,
  Perm.segmentsManage,
  Perm.segmentsExecute,
  Perm.tasksView,
  Perm.tasksUpdate,
  Perm.tasksDelete,
  Perm.approvalsView,
  Perm.approvalsDecide,
  Perm.supportChatView,
  Perm.supportChatManage,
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
      directoryRepositoryProvider.overrideWithValue(
        _FixtureDirectoryRepository(),
      ),
      pipelineRepositoryProvider.overrideWithValue(
        _FixturePipelineRepository(),
      ),
      growthRepositoryProvider.overrideWithValue(_FixtureGrowthRepository()),
      operationsRepositoryProvider.overrideWithValue(
        _FixtureOperationsRepository(),
      ),
      supportChatRepositoryProvider.overrideWithValue(
        _FixtureSupportChatRepository(),
      ),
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

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  // Tall viewport: scrollable lists only build on-screen rows,
  // so a short viewport would leave the sections below the fold
  // unprobed at 2.0x text. The lead page stacks every staff
  // section, so it needs the tallest viewport of the probe.
  Size size = const Size(360, 12000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

/// Expands every collapsed expansion tile (lead drafts and
/// proposals) so their bodies are built and probed too.
Future<void> _expandTiles(WidgetTester tester) async {
  for (final tile in find.byType(ExpansionTile).evaluate().toList()) {
    await tester.tap(find.byWidget(tile.widget));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// Loads the segment matching-lead preview, which the page only
/// fetches on explicit tap.
Future<void> _previewSegment(WidgetTester tester) async {
  await tester.tap(find.text('Preview matching leads'));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // (page, content markers proving every section rendered,
  // including sections below the fold, optional interaction)
  final surfaces =
      <
        String,
        (Widget Function(), List<String>, Future<void> Function(WidgetTester)?)
      >{
        'lead detail': (
          () => const LeadDetailPage(leadId: 'lead-1'),
          [
            _business,
            'Move in pipeline',
            'Brief & next best action',
            'Intelligence profile',
            'Negotiation',
            'Message drafts',
            'Proposals',
            'Service matches',
            'Analysis jobs',
            'Competitors & similar businesses',
            'Tags',
            'Next best action',
            'Context export',
            'Shareable analysis',
            'Analysis coverage',
            'Contact points',
            'Media references',
            'Data provenance',
            'Lead lifecycle',
            'Custom fields',
            'Timeline',
            'Activity timeline',
          ],
          _expandTiles,
        ),
        'contact detail': (
          () => const ContactDetailPage(contactId: 'contact-1'),
          [
            _contactName,
            'Decision maker',
            'Contact points',
            'Custom fields',
            'Timeline',
          ],
          null,
        ),
        'account detail': (
          () => const AccountDetailPage(accountId: 'account-1'),
          [
            _business,
            'Relationship',
            'Contact points',
            'Contacts',
            'Custom fields',
            'Timeline',
          ],
          null,
        ),
        'opportunity detail': (
          () => const OpportunityDetailPage(opportunityId: 'opportunity-1'),
          ['Forecast', 'Stage history', 'Proposal sent and awaiting decision'],
          null,
        ),
        'submission detail': (
          () => const SubmissionDetailPage(submissionId: 'submission-1'),
          [_contactName, 'Message', 'Convert to lead'],
          null,
        ),
        'segment detail': (
          () => const SegmentDetailPage(segmentId: 'segment-1'),
          [
            'Qualified businesses without a website in Germany',
            'Filters',
            'matching leads',
            _business,
          ],
          _previewSegment,
        ),
        'task detail': (
          () => const TaskDetailPage(id: 'task-1'),
          ['Task details', 'Edit task', 'Move to trash'],
          null,
        ),
        'approval detail': (
          () => const ApprovalDetailPage(
            kind: 'proposal_draft',
            id: 'proposal-1',
          ),
          [
            _business,
            'Lead context',
            'Proposal draft',
            'Executive summary',
            'Services',
            'Decision',
            'Decision history',
          ],
          null,
        ),
        'support thread': (
          () => const SupportChatThreadPage(
            conversationId: 'conversation-1',
            subject:
                'Question about the managed website onboarding '
                'timeline',
            staff: true,
          ),
          [
            'Question about the managed website onboarding',
            'first draft of our website',
            'Thanks!',
            'review link here as soon as it is ready',
          ],
          null,
        ),
      };

  for (final entry in surfaces.entries) {
    group('${entry.key} at large text', () {
      Future<void> pumpSurface(
        WidgetTester tester, {
        required bool light,
        required double scale,
        Size size = const Size(360, 12000),
      }) async {
        await _pump(
          tester,
          _app(entry.value.$1(), light: light, scale: scale),
          size: size,
        );
        final interact = entry.value.$3;
        if (interact != null) await interact(tester);
        for (final marker in entry.value.$2) {
          expect(
            find.textContaining(marker),
            findsWidgets,
            reason: '${entry.key} section "$marker" did not render',
          );
        }
        // A section that failed to load renders an error banner
        // instead of its content; that must never pass silently.
        expect(
          find.textContaining('Could not load'),
          findsNothing,
          reason: '${entry.key} has a section that failed to load',
        );
      }

      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await pumpSurface(tester, light: light, scale: scale);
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
        await pumpSurface(
          tester,
          light: false,
          scale: 2,
          size: const Size(1280, 8000),
        );
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpSurface(tester, light: true, scale: 1.3);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
