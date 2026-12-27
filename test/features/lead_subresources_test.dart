// Parsing/usecase tests for lead subresources. Fixtures are shaped
// exactly like the backend OpenAPI schemas (test data only — the app
// runtime never contains invented records).
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_leads/data/models/lead_models.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/usecases/leads_usecases.dart';

void main() {
  group('LeadModels subresource parsing', () {
    test('brief exposes next best action and counts', () {
      final brief = LeadModels.brief({
        'lead': {'id': 'l1', 'business_name': 'Fixture Co'},
        'next_best_action': {
          'lead_id': 'l1',
          'stage': 'discovery',
          'code': 'call_owner',
          'title': 'Call the owner',
          'detail': 'No contact in 7 days',
          'priority': 'high',
        },
        'awaiting_approval_drafts': 2,
        'competitors': [
          {'id': 'c1'},
        ],
        'analysis_points': [
          {'id': 'a1'},
          {'id': 'a2'},
        ],
        'open_tasks': <Object?>[],
        'recent_activities': [
          {'id': 'x1'},
        ],
        'negotiation_history': <Object?>[],
        'media': <Object?>[],
        'contact_points': <Object?>[],
        'intelligence': null,
        'negotiation': null,
        'latest_analysis_job': {'status': 'succeeded'},
      });
      expect(brief.nextBestAction.title, 'Call the owner');
      expect(brief.nextBestAction.priority, 'high');
      expect(brief.awaitingApprovalDrafts, 2);
      expect(brief.competitorCount, 1);
      expect(brief.analysisPointCount, 2);
      expect(brief.openTaskCount, 0);
      expect(brief.hasIntelligence, isFalse);
      expect(brief.hasNegotiation, isFalse);
      expect(brief.latestAnalysisStatus, 'succeeded');
    });

    test('intelligence tolerates missing optional fields', () {
      final intel = LeadModels.intelligence({
        'id': 'i1',
        'workspace_id': 'w1',
        'lead_id': 'l1',
        'skills': ['plumbing'],
        'capabilities': <String>[],
        'needs': ['website'],
        'pain_points': <String>[],
        'recommended_services': ['website-design-development'],
        'evidence_citations': <Object?>[],
        'source': 'ai_analysis',
        'summary': null,
        'overall_confidence': 72,
        'created_at': '2026-12-27T00:00:00Z',
        'updated_at': '2026-12-27T01:00:00Z',
      });
      expect(intel.summary, isNull);
      expect(intel.needs, ['website']);
      expect(intel.overallConfidence, 72);
      expect(intel.isEmpty, isFalse);
    });

    test('drafts and proposals parse nested content', () {
      final drafts = LeadModels.drafts({
        'items': [
          {
            'id': 'd1',
            'channel': 'whatsapp',
            'body': 'Hello',
            'status': 'pending_approval',
            'generation_source': 'ai',
            'origin': 'negotiation',
            'created_at': '2026-12-27T00:00:00Z',
            'updated_at': '2026-12-27T00:00:00Z',
          },
          {
            'id': 'd2',
            'channel': 'email',
            'body': 'Hi',
            'status': 'approved',
            'generation_source': 'manual',
            'origin': 'manual',
            'created_at': '2026-12-27T00:00:00Z',
            'updated_at': '2026-12-27T00:00:00Z',
          },
        ],
      });
      expect(drafts.length, 2);
      expect(awaitingApprovalCount(drafts), 1);

      final proposals = LeadModels.proposals({
        'items': [
          {
            'id': 'p1',
            'version': 3,
            'status': 'draft',
            'title': 'Growth proposal',
            'pricing_note': 'Fixed scope',
            'generation_source': 'ai',
            'content': {
              'executive_summary': 'Summary',
              'observed_needs': ['No website'],
              'services': [
                {
                  'slug': 'website-design-development',
                  'title': 'Website',
                  'rationale': 'No owned presence',
                  'evidence': 'website_status=none',
                  'pricing_text': 'From \$790',
                  'match_score': 88,
                },
              ],
              'approach': ['Discovery'],
              'next_steps': ['Call'],
              'evidence_citations': <Object?>[],
              'unknowns': ['Budget'],
            },
            'created_at': '2026-12-27T00:00:00Z',
            'updated_at': '2026-12-27T00:00:00Z',
          },
        ],
      });
      expect(proposals.single.version, 3);
      expect(proposals.single.services.single.matchScore, 88);
      expect(proposals.single.unknowns, ['Budget']);
    });

    test('service matches unwrap data envelope and pick initial offer', () {
      final result = LeadModels.serviceMatches({
        'data': {
          'lead_id': 'l1',
          'basis': 'deterministic documented rules',
          'matches': [
            {
              'service_code': 'local-seo',
              'score': 40,
              'reasons': ['Rated 4.8'],
              'initial_offer': false,
            },
            {
              'service_code': 'website-design-development',
              'score': 70,
              'reasons': ['No website yet'],
              'initial_offer': true,
            },
          ],
        },
      });
      expect(result.matches.length, 2);
      expect(result.recommended?.serviceCode, 'website-design-development');
      expect(result.basis, contains('deterministic'));
    });

    test('negotiation, tags, competitors, jobs parse', () {
      final negotiation = LeadModels.negotiation({
        'id': 'n1',
        'stage': 'proposal_sent',
        'stage_changed_at': '2026-12-26T00:00:00Z',
        'next_action': 'Follow up',
        'created_at': '2026-12-20T00:00:00Z',
        'updated_at': '2026-12-26T00:00:00Z',
      });
      expect(negotiation.stage, 'proposal_sent');
      expect(negotiation.nextAction, 'Follow up');

      final tags = LeadModels.tags({
        'items': [
          {'id': 't1', 'name': 'hot', 'lead_count': 12},
        ],
      });
      expect(tags.single.name, 'hot');
      expect(tags.single.leadCount, 12);

      final competitors = LeadModels.competitors({
        'items': [
          {
            'id': 'c1',
            'other_lead_id': 'l2',
            'other_business_name': 'Rival Co',
            'relation': 'competitor',
            'evidence_note': 'Same street',
            'source': 'manual',
            'confidence': 90,
          },
        ],
      });
      expect(competitors.single.otherBusinessName, 'Rival Co');

      final jobs = LeadModels.analysisJobs({
        'items': [
          {
            'id': 'j1',
            'status': 'running',
            'attempts': 1,
            'max_attempts': 3,
            'created_at': '2026-12-27T00:00:00Z',
            'updated_at': '2026-12-27T00:00:00Z',
          },
        ],
      });
      expect(jobs.single.isRunning, isTrue);
    });

    test('empty envelopes stay empty, never invented', () {
      expect(LeadModels.drafts({'items': <Object?>[]}), isEmpty);
      expect(
        LeadModels.serviceMatches({
          'data': {'matches': <Object?>[]},
        }).matches,
        isEmpty,
      );
      expect(LeadModels.tags(const {}), isEmpty);
    });
  });

  group('groupAnalysisPoints', () {
    test('groups by kind preserving order, kindless under other', () {
      final points = const [
        AnalysisPoint(JsonRecord({'kind': 'strength', 'text': 'A'})),
        AnalysisPoint(JsonRecord({'kind': 'weakness', 'text': 'B'})),
        AnalysisPoint(JsonRecord({'kind': 'strength', 'text': 'C'})),
        AnalysisPoint(JsonRecord({'text': 'D'})),
      ];
      final grouped = groupAnalysisPoints(points);
      expect(grouped.keys.toList(), ['strength', 'weakness', 'other']);
      expect(grouped['strength']!.length, 2);
      expect(grouped['other']!.single.text, 'D');
    });
  });
}
