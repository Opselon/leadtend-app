// Widget tests for permission-gated lead subresource sections.
// Fake repository with OpenAPI-shaped fixtures — never the real API.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/crm_leads/data/models/lead_models.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_subresource_sections.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _FakeLeadsRepository implements LeadsRepository {
  int subresourceCalls = 0;
  bool failBrief = false;

  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<Lead>> get(String id) async =>
      const Err(NotFoundFailure('not used'));

  @override
  Future<Result<Lead>> updateStatus(String id, String status) async =>
      const Err(NotFoundFailure('not used'));

  @override
  Future<Result<List<JsonRecord>>> activities(String id) async => const Ok([]);

  @override
  Future<Result<void>> addActivity(String id, String kind, String body) async =>
      const Ok(null);

  @override
  Future<Result<LeadBrief>> brief(String id) async {
    subresourceCalls++;
    if (failBrief) return const Err(ServerFailure('Brief unavailable'));
    return Ok(
      LeadModels.brief({
        'next_best_action': {
          'stage': 'discovery',
          'title': 'Call the owner',
          'detail': 'No contact in 7 days',
          'priority': 'high',
        },
        'awaiting_approval_drafts': 1,
        'competitors': <Object?>[],
        'analysis_points': <Object?>[],
        'open_tasks': <Object?>[],
        'recent_activities': <Object?>[],
      }),
    );
  }

  @override
  Future<Result<LeadIntelligence?>> intelligence(String id) async {
    subresourceCalls++;
    return const Ok(null);
  }

  @override
  Future<Result<List<MessageDraft>>> drafts(String id) async {
    subresourceCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<List<ProposalDraft>>> proposals(String id) async {
    subresourceCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<NegotiationState?>> negotiation(String id) async {
    subresourceCalls++;
    return const Ok(null);
  }

  @override
  Future<Result<List<NegotiationHistoryEntry>>> negotiationHistory(
    String id,
  ) async {
    subresourceCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<List<NegotiationEvent>>> negotiationEvents(String id) async {
    subresourceCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<List<LeadTag>>> tags(String id) async {
    subresourceCalls++;
    return Ok(
      LeadModels.tags({
        'items': [
          {'id': 't1', 'name': 'hot'},
        ],
      }),
    );
  }

  @override
  Future<Result<List<CompetitorLink>>> competitors(String id) async {
    subresourceCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<ServiceMatches>> serviceMatches(String id) async {
    subresourceCalls++;
    return const Ok(ServiceMatches(matches: []));
  }

  @override
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id) async {
    subresourceCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<List<AnalysisJob>>> analysisJobs(String id) async {
    subresourceCalls++;
    return const Ok([]);
  }

  // Write actions (issue #10) — not exercised by the read-view tests.
  @override
  Future<Result<void>> decideDraft(String draftId, String status) async =>
      const Ok(null);
  @override
  Future<Result<void>> editDraft(
    String draftId, {
    String? subject,
    required String body,
  }) async => const Ok(null);
  @override
  Future<Result<void>> decideProposal(
    String proposalId, {
    required bool approve,
    String? reviewNote,
  }) async => const Ok(null);
  @override
  Future<Result<void>> editProposal(
    String proposalId, {
    required String title,
    required String pricingNote,
    required JsonMap content,
  }) async => const Ok(null);
  @override
  Future<Result<List<LeadTag>>> allTags() async => const Ok([]);
  @override
  Future<Result<LeadTag>> createTag(String name) async =>
      const Err(NotFoundFailure('not used'));
  @override
  Future<Result<void>> assignTag(String leadId, String tagId) async =>
      const Ok(null);
  @override
  Future<Result<void>> unassignTag(String leadId, String tagId) async =>
      const Ok(null);
  @override
  Future<Result<List<CompetitorSuggestion>>> competitorSuggestions(
    String leadId,
  ) async => const Ok([]);
  @override
  Future<Result<void>> linkCompetitor(
    String leadId, {
    required String competitorLeadId,
    required String relation,
    required String evidenceNote,
  }) async => const Ok(null);
  @override
  Future<Result<void>> unlinkCompetitor(String leadId, String linkId) async =>
      const Ok(null);
  @override
  Future<Result<void>> updateNegotiation(
    String leadId, {
    String? stage,
    String? nextAction,
    String? notes,
    String? reason,
  }) async => const Ok(null);
  @override
  Future<Result<AnalysisJob>> runAnalysis(
    String leadId, {
    required bool rerun,
  }) async => const Err(NotFoundFailure('not used'));

  // Wave 44 intelligence & sharing — not exercised here.
  @override
  Future<Result<NextBestAction>> nextBestAction(String id) async =>
      const Err(NotFoundFailure('not used'));
  @override
  Future<Result<LeadContextExport>> contextExport(String id) async =>
      const Err(NotFoundFailure('not used'));
  @override
  Future<Result<ShareableAnalysisLink?>> shareableAnalysis(String id) async =>
      const Ok(null);
  @override
  Future<Result<ShareableAnalysisLink?>> createShareableAnalysis(
    String id, {
    int? expiresInDays,
  }) async => const Ok(null);
  @override
  Future<Result<ShareableAnalysisLink?>> regenerateShareableAnalysis(
    String id,
  ) async => const Ok(null);
  @override
  Future<Result<ShareableAnalysisLink?>> revokeShareableAnalysis(
    String id,
  ) async => const Ok(null);
  @override
  Future<Result<LeadAnalysisCoverage?>> analysisCoverage(String id) async =>
      const Ok(null);
  @override
  Future<Result<LeadAnalysisCoverage?>> requeueAnalysisCoverage(
    String id,
  ) async => const Ok(null);
  @override
  Future<Result<int>> bulkAssign(
    List<String> leadIds,
    String? assignedTo,
  ) async => const Ok(0);

  @override
  Future<Result<int>> bulkTag(
    List<String> leadIds,
    List<String> tagIds,
  ) async => const Ok(0);

  @override
  Future<Result<int>> purgeExpiredCoordinates() async => const Ok(0);

  @override
  Future<Result<NegotiationSession?>> negotiationSession(String id) async =>
      const Ok(null);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'Staff',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _host(_FakeLeadsRepository repo, Capabilities caps) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: LeadSubresourceSections(leadId: 'l1', capabilities: caps),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('customer with no CRM permissions sees and fetches nothing', (
    tester,
  ) async {
    final repo = _FakeLeadsRepository();
    await tester.pumpWidget(_host(repo, const Capabilities.none()));
    await tester.pumpAndSettle();
    expect(find.text('Brief & next best action'), findsNothing);
    expect(find.text('Tags'), findsNothing);
    expect(repo.subresourceCalls, 0);
  });

  testWidgets('only permitted sections render and fetch', (tester) async {
    final repo = _FakeLeadsRepository();
    await tester.pumpWidget(
      _host(repo, _caps([Perm.intelligenceView, Perm.tagsView])),
    );
    await tester.pumpAndSettle();
    expect(find.text('Brief & next best action'), findsOneWidget);
    expect(find.text('Call the owner'), findsOneWidget);
    expect(find.text('Intelligence profile'), findsOneWidget);
    expect(
      find.text('No intelligence profile for this lead yet.'),
      findsOneWidget,
    );
    expect(find.text('Tags'), findsOneWidget);
    expect(find.text('hot'), findsOneWidget);
    // Not permitted: never rendered.
    expect(find.text('Message drafts'), findsNothing);
    expect(find.text('Proposals'), findsNothing);
    expect(find.text('Negotiation'), findsNothing);
    // brief + intelligence + tags only.
    expect(repo.subresourceCalls, 3);
  });

  testWidgets('honest empty states for permitted empty sections', (
    tester,
  ) async {
    final repo = _FakeLeadsRepository();
    await tester.pumpWidget(
      _host(
        repo,
        _caps([
          Perm.negotiationView,
          Perm.aiDraftsView,
          Perm.proposalsView,
          Perm.serviceMatchesView,
          Perm.leadAiFieldsView,
          Perm.aiAnalysisView,
          Perm.competitorsView,
        ]),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Negotiation has not started for this lead.'),
      findsOneWidget,
    );
    expect(find.text('No message drafts for this lead yet.'), findsOneWidget);
    expect(find.text('No proposal drafts for this lead yet.'), findsOneWidget);
    expect(find.text('No service matches computed yet.'), findsOneWidget);
    expect(find.text('No analysis points for this lead yet.'), findsOneWidget);
    expect(
      find.text('No analysis jobs have run for this lead.'),
      findsOneWidget,
    );
    expect(
      find.text('No competitor or similar-business links recorded.'),
      findsOneWidget,
    );
  });

  testWidgets('error state shows failure with retry', (tester) async {
    final repo = _FakeLeadsRepository()..failBrief = true;
    await tester.pumpWidget(_host(repo, _caps([Perm.intelligenceView])));
    await tester.pumpAndSettle();
    expect(find.text('Brief unavailable'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
