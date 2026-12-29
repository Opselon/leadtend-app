// Widget tests for lead subresource write actions (issue #10).
// Fake repository with OpenAPI-shaped fixtures — never the real API.
// Approval never sends: there is no send action to test, only the
// honest copy and the internal decision calls.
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

import '../support/golden_fonts.dart';

final class _FakeRepo implements LeadsRepository {
  int reads = 0;
  final List<String> writes = [];
  Failure? writeFailure;
  String draftStatus = 'awaiting_approval';
  String proposalStatus = 'awaiting_approval';

  Result<void> _write(String label) {
    writes.add(label);
    final failure = writeFailure;
    return failure == null ? const Ok(null) : Err(failure);
  }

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
    reads++;
    return Ok(
      LeadModels.brief(const {'next_best_action': <String, Object?>{}}),
    );
  }

  @override
  Future<Result<LeadIntelligence?>> intelligence(String id) async {
    reads++;
    return const Ok(null);
  }

  @override
  Future<Result<List<MessageDraft>>> drafts(String id) async {
    reads++;
    return Ok(
      LeadModels.drafts({
        'items': [
          {
            'id': 'd1',
            'channel': 'email',
            'subject': 'Hello',
            'body': 'Draft body',
            'status': draftStatus,
          },
        ],
      }),
    );
  }

  @override
  Future<Result<List<ProposalDraft>>> proposals(String id) async {
    reads++;
    return Ok(
      LeadModels.proposals({
        'items': [
          {
            'id': 'p1',
            'title': 'Proposal',
            'version': 1,
            'status': proposalStatus,
            'pricing_note': 'Fixed',
            'content': {
              'executive_summary': 'Summary',
              'observed_needs': <Object?>[],
              'services': <Object?>[],
              'approach': <Object?>[],
              'next_steps': <Object?>[],
              'evidence_citations': <Object?>[],
              'unknowns': <Object?>[],
            },
          },
        ],
      }),
    );
  }

  @override
  Future<Result<NegotiationState?>> negotiation(String id) async {
    reads++;
    return Ok(LeadModels.negotiation(const {'id': 'n1', 'stage': 'contacted'}));
  }

  @override
  Future<Result<List<NegotiationHistoryEntry>>> negotiationHistory(
    String id,
  ) async {
    reads++;
    return const Ok([]);
  }

  @override
  Future<Result<List<NegotiationEvent>>> negotiationEvents(String id) async {
    reads++;
    return const Ok([]);
  }

  @override
  Future<Result<List<LeadTag>>> tags(String id) async {
    reads++;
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
    reads++;
    return Ok(
      LeadModels.competitors({
        'items': [
          {
            'id': 'c1',
            'other_lead_id': 'l2',
            'other_business_name': 'Rival Co',
            'relation': 'competitor',
          },
        ],
      }),
    );
  }

  @override
  Future<Result<ServiceMatches>> serviceMatches(String id) async {
    reads++;
    return const Ok(ServiceMatches(matches: []));
  }

  @override
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id) async {
    reads++;
    return const Ok([]);
  }

  @override
  Future<Result<List<AnalysisJob>>> analysisJobs(String id) async {
    reads++;
    return const Ok([]);
  }

  @override
  Future<Result<void>> decideDraft(String draftId, String status) async {
    final result = _write('decideDraft:$draftId:$status');
    if (result.failureOrNull == null) draftStatus = status;
    return result;
  }

  @override
  Future<Result<void>> editDraft(
    String draftId, {
    String? subject,
    required String body,
  }) async => _write('editDraft:$draftId:$subject:$body');
  @override
  Future<Result<void>> decideProposal(
    String proposalId, {
    required bool approve,
    String? reviewNote,
  }) async {
    final result = _write('decideProposal:$proposalId:$approve:$reviewNote');
    if (result.failureOrNull == null) {
      proposalStatus = approve ? 'approved' : 'rejected';
    }
    return result;
  }

  @override
  Future<Result<void>> editProposal(
    String proposalId, {
    required String title,
    required String pricingNote,
    required JsonMap content,
  }) async => _write('editProposal:$proposalId:$title');
  @override
  Future<Result<List<LeadTag>>> allTags() async {
    reads++;
    return Ok(
      LeadModels.tags({
        'items': [
          {'id': 't1', 'name': 'hot'},
          {'id': 't2', 'name': 'vip'},
        ],
      }),
    );
  }

  @override
  Future<Result<LeadTag>> createTag(String name) async =>
      Ok(LeadTag(JsonRecord({'id': 't9', 'name': name})));
  @override
  Future<Result<void>> assignTag(String leadId, String tagId) async =>
      _write('assignTag:$leadId:$tagId');
  @override
  Future<Result<void>> unassignTag(String leadId, String tagId) async =>
      _write('unassignTag:$leadId:$tagId');
  @override
  Future<Result<List<CompetitorSuggestion>>> competitorSuggestions(
    String leadId,
  ) async {
    reads++;
    return Ok(
      LeadModels.competitorSuggestions({
        'items': [
          {
            'lead_id': 'l3',
            'business_name': 'Neighbour Co',
            'match_basis': ['same_city'],
          },
        ],
      }),
    );
  }

  @override
  Future<Result<void>> linkCompetitor(
    String leadId, {
    required String competitorLeadId,
    required String relation,
    required String evidenceNote,
  }) async =>
      _write('linkCompetitor:$competitorLeadId:$relation:$evidenceNote');
  @override
  Future<Result<void>> unlinkCompetitor(String leadId, String linkId) async =>
      _write('unlinkCompetitor:$linkId');
  @override
  Future<Result<void>> updateNegotiation(
    String leadId, {
    String? stage,
    String? nextAction,
    String? notes,
    String? reason,
  }) async => _write('updateNegotiation:$stage:$nextAction');
  @override
  Future<Result<AnalysisJob>> runAnalysis(
    String leadId, {
    required bool rerun,
  }) async {
    writes.add('runAnalysis:$rerun');
    final failure = writeFailure;
    if (failure != null) return Err(failure);
    return const Ok(AnalysisJob(JsonRecord({'id': 'j1', 'status': 'queued'})));
  }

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

Widget _host(_FakeRepo repo, Capabilities caps, {bool dark = false}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      theme: withGoldenFont(dark ? LtTheme.dark() : LtTheme.light()),
      home: Scaffold(
        body: SingleChildScrollView(
          child: LeadSubresourceSections(leadId: 'l1', capabilities: caps),
        ),
      ),
    ),
  );
}

Future<void> _expand(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title));
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadGoldenFonts);
  testWidgets('customer sees no write actions and fetches nothing', (
    tester,
  ) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_host(repo, const Capabilities.none()));
    await tester.pumpAndSettle();
    expect(find.text('Approve draft'), findsNothing);
    expect(find.text('Assign tag'), findsNothing);
    expect(find.text('Run analysis'), findsNothing);
    expect(repo.reads, 0);
    expect(repo.writes, isEmpty);
  });

  testWidgets('read-only staff sees sections but no write actions', (
    tester,
  ) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(
      _host(
        repo,
        _caps([
          Perm.aiDraftsView,
          Perm.proposalsView,
          Perm.tagsView,
          Perm.competitorsView,
          Perm.negotiationView,
          Perm.aiAnalysisView,
        ]),
      ),
    );
    await tester.pumpAndSettle();
    await _expand(tester, 'Hello');
    expect(find.text('Approve draft'), findsNothing);
    expect(find.text('Assign tag'), findsNothing);
    expect(find.text('Link competitor'), findsNothing);
    expect(find.text('Update negotiation'), findsNothing);
    expect(find.text('Run analysis'), findsNothing);
    expect(repo.writes, isEmpty);
  });

  testWidgets('approve draft confirms never-sends, writes, refreshes', (
    tester,
  ) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(
      _host(repo, _caps([Perm.aiDraftsView, Perm.aiDraftsUpdate])),
    );
    await tester.pumpAndSettle();
    final readsBefore = repo.reads;
    await _expand(tester, 'Hello');
    await tester.tap(find.text('Approve draft'));
    await tester.pumpAndSettle();
    expect(find.textContaining('never sends'), findsWidgets);
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();
    expect(repo.writes, ['decideDraft:d1:approved']);
    expect(find.text('Draft approved. Nothing was sent.'), findsOneWidget);
    // Section refreshed from the server after success.
    expect(repo.reads, greaterThan(readsBefore));
    expect(find.text('Approve draft'), findsNothing);
  });

  testWidgets('server error is surfaced and nothing pretends success', (
    tester,
  ) async {
    final repo = _FakeRepo()
      ..writeFailure = const ValidationFailure('Draft already decided');
    await tester.pumpWidget(
      _host(repo, _caps([Perm.aiDraftsView, Perm.aiDraftsUpdate])),
    );
    await tester.pumpAndSettle();
    await _expand(tester, 'Hello');
    await tester.tap(find.text('Reject draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Draft already decided'), findsOneWidget);
    expect(find.text('Draft rejected.'), findsNothing);
    // Still awaiting: the UI did not fake the decision.
    expect(find.text('Reject draft'), findsOneWidget);
  });

  testWidgets('approve proposal with review note, never sends', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(
      _host(repo, _caps([Perm.proposalsView, Perm.proposalsApprove])),
    );
    await tester.pumpAndSettle();
    await _expand(tester, 'Proposal');
    await tester.tap(find.text('Approve proposal'));
    await tester.pumpAndSettle();
    expect(find.textContaining('never sends'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextField, 'Review note (optional)'),
      'Looks good',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();
    expect(repo.writes, ['decideProposal:p1:true:Looks good']);
    expect(find.text('Proposal approved. Nothing was sent.'), findsOneWidget);
  });

  testWidgets('assign and remove tag', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(
      _host(repo, _caps([Perm.tagsView, Perm.tagsAssign])),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assign tag'));
    await tester.pumpAndSettle();
    // Catalog fetched only now; assigned tag filtered out.
    expect(find.text('vip'), findsOneWidget);
    await tester.tap(find.text('vip'));
    await tester.pumpAndSettle();
    expect(repo.writes, ['assignTag:l1:t2']);
    // Remove the assigned chip.
    await tester.tap(find.byIcon(Icons.cancel));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove tag'));
    await tester.pumpAndSettle();
    expect(repo.writes, ['assignTag:l1:t2', 'unassignTag:l1:t1']);
  });

  testWidgets('link competitor requires evidence, unlink confirms', (
    tester,
  ) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(
      _host(repo, _caps([Perm.competitorsView, Perm.competitorsManage])),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Link competitor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neighbour Co'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Link'));
    await tester.pumpAndSettle();
    expect(repo.writes, isEmpty);
    expect(find.textContaining('Evidence is required'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Evidence note (required)'),
      'Same street, same services',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Link'));
    await tester.pumpAndSettle();
    expect(repo.writes, [
      'linkCompetitor:l3:competitor:Same street, same services',
    ]);
    await tester.tap(find.byTooltip('Unlink Rival Co'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Unlink'));
    await tester.pumpAndSettle();
    expect(repo.writes.last, 'unlinkCompetitor:c1');
  });

  testWidgets('update negotiation stage and next action', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(
      _host(repo, _caps([Perm.negotiationView, Perm.negotiationUpdate])),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Update negotiation'));
    await tester.tap(find.text('Update negotiation'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Next action'),
      'Call Tuesday',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save negotiation'));
    await tester.pumpAndSettle();
    // Stage unchanged -> omitted (null), next action sent.
    expect(repo.writes, ['updateNegotiation:null:Call Tuesday']);
    expect(find.text('Negotiation updated.'), findsOneWidget);
  });

  testWidgets('run analysis queues honestly', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(
      _host(repo, _caps([Perm.aiAnalysisView, Perm.aiAnalysisRun])),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run analysis'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Run'));
    await tester.pumpAndSettle();
    expect(repo.writes, ['runAnalysis:false']);
    expect(find.text('Analysis queued on the server.'), findsOneWidget);
  });
  testWidgets('golden: write actions light mobile', tags: ['golden'], (
    tester,
  ) async {
    final repo = _FakeRepo();
    final caps = _caps([
      Perm.aiDraftsView,
      Perm.aiDraftsUpdate,
      Perm.approvalsDecide,
      Perm.proposalsView,
      Perm.proposalsApprove,
      Perm.tagsView,
      Perm.tagsAssign,
      Perm.competitorsView,
      Perm.competitorsManage,
      Perm.negotiationView,
      Perm.negotiationUpdate,
      Perm.aiAnalysisView,
      Perm.aiAnalysisRun,
    ]);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(repo, caps));
    await tester.pumpAndSettle();
    await _expand(tester, 'Hello');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../golden/goldens/lead-actions-light-mobile.png'),
    );
  });

  testWidgets('golden: approve dialog dark desktop', tags: ['golden'], (
    tester,
  ) async {
    final repo = _FakeRepo();
    final caps = _caps([Perm.aiDraftsView, Perm.aiDraftsUpdate]);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(repo, caps, dark: true));
    await tester.pumpAndSettle();
    await _expand(tester, 'Hello');
    await tester.tap(find.text('Approve draft'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../golden/goldens/lead-actions-dark-desktop.png'),
    );
  });
}
