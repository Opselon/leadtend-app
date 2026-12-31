// Wave 50: lead lifecycle — duplicates review, CSV import,
// convert, generate draft, generate proposal. Payload-contract
// tests capture exact method/path/body/content-type; widget tests
// prove permission gating (customer zero-fetch, fetch-on-open
// only), confirm steps, verbatim reports/errors and honesty copy.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_lifecycle.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?, String?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((
      options.method,
      options.uri.toString(),
      options.data,
      options.headers['Content-Type'] as String?,
    ));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(baseUrl: 'https://leadtend.tech', validateStatus: (_) => true),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(dio: dio, cookieStore: SecureCookieStore());
}

const _pairJson = <String, Object?>{
  'lead_id': '11111111-1111-1111-1111-111111111111',
  'duplicate_lead_id': '22222222-2222-2222-2222-222222222222',
  'match_reasons': ['same_domain', 'same_phone'],
  'score': 90,
};

const _draftJson = <String, Object?>{
  'id': 'draft-1',
  'lead_id': 'lead-1',
  'channel': 'email',
  'subject': 'Hello',
  'body': 'Draft body',
  'status': 'pending_approval',
  'generation_source': 'template',
  'origin': 'outreach',
  'created_at': '2026-12-29T00:00:00Z',
};

const _proposalJson = <String, Object?>{
  'id': 'proposal-1',
  'lead_id': 'lead-1',
  'version': 2,
  'status': 'draft',
  'title': 'Growth proposal',
  'content': {
    'executive_summary': 'Summary',
    'observed_needs': <String>[],
    'services': <Object?>[],
    'approach': <String>[],
    'next_steps': <String>[],
    'evidence_citations': <Object?>[],
    'unknowns': <String>[],
  },
  'pricing_note': 'Scoped per project',
  'generation_source': 'template',
  'print_path': '/api/v1/proposal-drafts/proposal-1/print',
  'created_at': '2026-12-29T00:00:00Z',
};

final class _FakeLeads extends Fake implements LeadsRepository {
  int totalCalls = 0;
  int duplicateCalls = 0;
  int importCalls = 0;
  int draftsCalls = 0;
  final List<int> duplicateLimits = [];
  (String?, int?, bool?)? convertArgs;
  (String?, String?, String?)? draftArgs;
  String? proposalInstructions;
  String? importedCsv;
  Failure? draftFailure;
  Failure? importFailure;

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
  Future<Result<List<MessageDraft>>> drafts(String id) async {
    draftsCalls++;
    totalCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<DuplicateCandidates>> duplicateCandidates({
    int limit = 50,
  }) async {
    duplicateCalls++;
    totalCalls++;
    duplicateLimits.add(limit);
    final items = limit >= 100
        ? [
            _pairJson,
            {
              ..._pairJson,
              'lead_id': '33333333-3333-3333-3333-333333333333',
              'score': 30,
            },
          ]
        : [_pairJson];
    return Ok(
      DuplicateCandidates({
        'items': items,
        'total': 2,
        'leads_scanned': 120,
        'leads_total': 120,
        'truncated': false,
        'basis': 'candidates for human review, never auto-merged',
      }),
    );
  }

  @override
  Future<Result<DuplicateReviewQueue>> duplicateReviews({
    String? status,
    int limit = 100,
  }) async {
    totalCalls++;
    return const Ok(
      DuplicateReviewQueue({
        'items': <Object?>[],
        'quality': {'pending': 0, 'merged': 0, 'dismissed': 0},
      }),
    );
  }

  @override
  Future<Result<CsvImportReport>> importLeadsCsv(String csv) async {
    importCalls++;
    totalCalls++;
    importedCsv = csv;
    final failure = importFailure;
    if (failure != null) return Err(failure);
    return const Ok(
      CsvImportReport({
        'created': 2,
        'skipped_duplicates': 1,
        'errors': [
          {'row': 4, 'message': 'business_name is required'},
        ],
      }),
    );
  }

  @override
  Future<Result<ConvertedLead>> convertLead(
    String id, {
    String? accountName,
    int? amountUsd,
    bool? createContact,
  }) async {
    totalCalls++;
    convertArgs = (accountName, amountUsd, createContact);
    return const Ok(
      ConvertedLead({
        'lead_id': 'lead-1',
        'account': {'id': 'account-1', 'name': 'Alpha Bakery GmbH'},
        'contact': {'id': 'contact-1', 'full_name': 'Alpha Bakery'},
        'opportunity': null,
        'lead': {'id': 'lead-1', 'business_name': 'Alpha Bakery'},
        'contact_points_copied': 3,
      }),
    );
  }

  @override
  Future<Result<MessageDraft>> generateDraft(
    String id, {
    String? channel,
    String? tone,
    String? instructions,
  }) async {
    totalCalls++;
    draftArgs = (channel, tone, instructions);
    final failure = draftFailure;
    if (failure != null) return Err(failure);
    return const Ok(MessageDraft(JsonRecord(_draftJson)));
  }

  @override
  Future<Result<ProposalDraft>> generateProposal(
    String id, {
    String? instructions,
  }) async {
    totalCalls++;
    proposalInstructions = instructions;
    return const Ok(ProposalDraft(JsonRecord(_proposalJson)));
  }
}

Capabilities _caps(List<String> keys, {String role = 'staff'}) => Capabilities(
  roleKey: role,
  roleName: role,
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _detailHarness(_FakeLeads repo, Capabilities caps) => ProviderScope(
  retry: noProviderRetry,
  overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            LeadLifecycleSections(
              leadId: 'lead-1',
              capabilities: caps,
              businessName: 'Alpha Bakery',
              proposedPriceUsd: 1200,
            ),
            // Simulates the drafts list section on the same page.
            Consumer(
              builder: (context, ref, _) {
                final drafts = ref.watch(leadDraftsProvider('lead-1'));
                return Text('drafts:${drafts.value?.length ?? -1}');
              },
            ),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  group('payload contracts', () {
    LeadsRepositoryImpl repo(_CaptureAdapter adapter) =>
        LeadsRepositoryImpl(LeadsRemoteDataSource(_api(adapter)));

    test('duplicates GET with limit, data envelope parsed', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'items': [_pairJson],
            'total': 1,
            'leads_scanned': 10,
            'leads_total': 25,
            'truncated': true,
            'basis': 'never auto-merged',
          },
        };
      final result = await repo(adapter).duplicateCandidates();
      final data = result.fold((d) => d, (f) => throw f);
      expect(data.items.single.score, 90);
      expect(data.items.single.matchReasons, ['same_domain', 'same_phone']);
      expect(data.truncated, isTrue);
      expect(data.leadsScanned, 10);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/duplicates?limit=50',
      );
    });

    test('import POSTs raw CSV as text/csv, report parsed', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'created': 2,
          'skipped_duplicates': 1,
          'errors': [
            {'row': 3, 'message': 'bad rating'},
          ],
        };
      const csv = 'business_name,city\nAlpha Bakery,Berlin\n';
      final result = await repo(adapter).importLeadsCsv(csv);
      final report = result.fold((r) => r, (f) => throw f);
      expect(report.created, 2);
      expect(report.skippedDuplicates, 1);
      expect(report.errors.single.row, 3);
      expect(report.errors.single.message, 'bad rating');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/import',
      );
      expect(adapter.calls.single.$3, csv);
      expect(adapter.calls.single.$4, 'text/csv');
    });

    test('convert POST body omits unset defaults', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 201
        ..responseBody = {
          'lead_id': 'lead-1',
          'account': {'id': 'account-1', 'name': 'Alpha Bakery'},
          'contact': null,
          'opportunity': null,
          'lead': {'id': 'lead-1'},
          'contact_points_copied': 0,
        };
      final result = await repo(adapter).convertLead('lead-1');
      final converted = result.fold((c) => c, (f) => throw f);
      expect(converted.accountName, 'Alpha Bakery');
      expect(converted.leadReturned, isTrue);
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/convert',
      );
      expect(adapter.calls.single.$3, <String, Object?>{});

      final full = _CaptureAdapter()
        ..statusCode = 201
        ..responseBody = adapter.responseBody;
      await repo(full).convertLead(
        'lead-1',
        accountName: 'Alpha GmbH',
        amountUsd: 1500,
        createContact: true,
      );
      expect(full.calls.single.$3, {
        'account_name': 'Alpha GmbH',
        'amount_usd': 1500,
        'create_contact': true,
      });
    });

    test('generate draft POST body and 403 verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 201
        ..responseBody = _draftJson;
      final result = await repo(adapter).generateDraft(
        'lead-1',
        channel: 'whatsapp',
        tone: 'friendly',
        instructions: 'Mention the new menu',
      );
      final draft = result.fold((d) => d, (f) => throw f);
      expect(draft.status, 'pending_approval');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/drafts/generate',
      );
      expect(adapter.calls.single.$3, {
        'channel': 'whatsapp',
        'tone': 'friendly',
        'instructions': 'Mention the new menu',
      });

      final denied = _CaptureAdapter()
        ..statusCode = 403
        ..responseBody = {
          'error': {
            'code': 'forbidden',
            'message': 'Lead is marked do-not-contact',
          },
        };
      final failure = (await repo(denied).generateDraft('lead-1'))
          .failureOrNull;
      expect(failure?.message, 'Lead is marked do-not-contact');
    });

    test('generate proposal POST body, print path parsed', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 201
        ..responseBody = _proposalJson;
      final result = await repo(adapter)
          .generateProposal('lead-1', instructions: 'Focus on online ordering');
      final proposal = result.fold((p) => p, (f) => throw f);
      expect(proposal.version, 2);
      expect(proposal.status, 'draft');
      expect(proposal.printPath, '/api/v1/proposal-drafts/proposal-1/print');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/proposals/generate',
      );
      expect(adapter.calls.single.$3, {
        'instructions': 'Focus on online ordering',
      });

      final empty = _CaptureAdapter()
        ..statusCode = 422
        ..responseBody = {
          'error': {
            'code': 'validation',
            'message': 'No evidence-backed service for this lead',
          },
        };
      final failure = (await repo(empty).generateProposal('lead-1'))
          .failureOrNull;
      expect(failure?.message, 'No evidence-backed service for this lead');
      expect(empty.calls.single.$3, <String, Object?>{});
    });
  });

  group('permission gating', () {
    testWidgets('customer sees nothing and fetches nothing', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(
        _detailHarness(repo, _caps(const [], role: 'customer')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lead lifecycle'), findsNothing);
      expect(find.byKey(const Key('lead-convert-button')), findsNothing);
      expect(find.byKey(const Key('lead-generate-draft-button')), findsNothing);
      expect(
        find.byKey(const Key('lead-generate-proposal-button')),
        findsNothing,
      );
      // Only the simulated drafts watcher fetched (1 call); the
      // lifecycle section itself fired nothing.
      expect(repo.totalCalls, 1);
      expect(repo.draftsCalls, 1);
    });

    testWidgets('each action needs its exact key', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(_detailHarness(repo, _caps([Perm.leadsConvert])));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lead-convert-button')), findsOneWidget);
      expect(find.byKey(const Key('lead-generate-draft-button')), findsNothing);
      expect(
        find.byKey(const Key('lead-generate-proposal-button')),
        findsNothing,
      );
    });

    testWidgets('leads page: duplicates/import gated, fetch on open only', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      Widget page(Capabilities caps) => ProviderScope(
        retry: noProviderRetry,
        overrides: [
          leadsRepositoryProvider.overrideWithValue(repo),
          capabilitiesProvider.overrideWithValue(caps),
        ],
        child: MaterialApp(
          theme: LtTheme.dark(),
          home: const Scaffold(body: LeadsPage()),
        ),
      );
      await tester.pumpWidget(page(_caps(const [], role: 'customer')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('leads-duplicates-button')), findsNothing);
      expect(find.byKey(const Key('leads-import-button')), findsNothing);
      expect(repo.duplicateCalls, 0);
      expect(repo.importCalls, 0);

      await tester.pumpWidget(
        page(_caps([Perm.leadsDuplicatesView, Perm.leadsImport])),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('leads-duplicates-button')), findsOneWidget);
      expect(find.byKey(const Key('leads-import-button')), findsOneWidget);
      // Buttons alone fetch nothing; requests fire on open/submit.
      expect(repo.duplicateCalls, 0);
      expect(repo.importCalls, 0);
    });
  });

  group('flows', () {
    const allKeys = [
      Perm.leadsConvert,
      Perm.aiDraftsGenerate,
      Perm.proposalsCreate,
      Perm.aiDraftsView,
      Perm.proposalsView,
    ];

    testWidgets('convert confirms, then shows server result', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(_detailHarness(repo, _caps(allKeys)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-convert-button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('kept unchanged'), findsWidgets);
      await tester.enterText(
        find.byKey(const Key('lead-convert-account-name')),
        'Alpha Bakery GmbH',
      );
      await tester.enterText(
        find.byKey(const Key('lead-convert-amount')),
        '1500',
      );
      await tester.tap(find.byKey(const Key('lead-convert-create-contact')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-convert-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Convert this lead?'), findsOneWidget);
      expect(repo.convertArgs, isNull);
      await tester.tap(find.byKey(const Key('lead-convert-submit')));
      await tester.pumpAndSettle();
      expect(repo.convertArgs, ('Alpha Bakery GmbH', 1500, true));
      expect(find.textContaining('Alpha Bakery GmbH'), findsWidgets);
      expect(find.textContaining('3 contact point(s) copied'), findsOneWidget);
      expect(find.textContaining('lead itself is unchanged'), findsOneWidget);
    });

    testWidgets('generate draft refreshes drafts list after confirm', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(_detailHarness(repo, _caps(allKeys)));
      await tester.pumpAndSettle();
      final before = repo.draftsCalls;
      await tester.tap(find.byKey(const Key('lead-generate-draft-button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('never sent automatically'), findsWidgets);
      await tester.enterText(
        find.byKey(const Key('lead-draft-tone')),
        'friendly',
      );
      await tester.ensureVisible(
        find.byKey(const Key('lead-draft-generate-submit')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-draft-generate-submit')));
      await tester.pumpAndSettle();
      expect(repo.draftArgs, (null, 'friendly', ''));
      expect(find.textContaining('awaiting approval'), findsWidgets);
      expect(repo.draftsCalls, greaterThan(before));
    });

    testWidgets('generate draft 403 shows verbatim in dialog', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads()
        ..draftFailure = const ForbiddenFailure(
          'Lead is marked do-not-contact',
        );
      await tester.pumpWidget(_detailHarness(repo, _caps(allKeys)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-generate-draft-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('lead-draft-generate-submit')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-draft-generate-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Lead is marked do-not-contact'), findsOneWidget);
      expect(find.text('Generate message draft'), findsWidgets);
    });

    testWidgets('generate proposal shows awaiting-approval outcome', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(_detailHarness(repo, _caps(allKeys)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-generate-proposal-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('lead-proposal-instructions')),
        'Focus on online ordering',
      );
      await tester.tap(find.byKey(const Key('lead-proposal-generate-submit')));
      await tester.pumpAndSettle();
      expect(repo.proposalInstructions, 'Focus on online ordering');
      expect(find.textContaining('Growth proposal'), findsWidgets);
      expect(find.textContaining('version 2'), findsOneWidget);
      expect(find.textContaining('not sent'), findsWidgets);
    });

    testWidgets('duplicates review-only with load-more raising limit', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          child: MaterialApp(
            theme: LtTheme.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => FilledButton(
                  onPressed: () => showLeadDuplicatesDialog(
                    context,
                    repo,
                    canOpenLead: false,
                  ),
                  child: const Text('Open duplicates'),
                ),
              ),
            ),
          ),
        ),
      );
      expect(repo.duplicateCalls, 0);
      await tester.tap(find.text('Open duplicates'));
      await tester.pumpAndSettle();
      // Review queue is the default tab; candidates fetch lazily.
      expect(find.textContaining('No pending duplicate pairs'), findsOneWidget);
      expect(repo.duplicateLimits, isEmpty);
      await tester.tap(find.text('Candidates'));
      await tester.pumpAndSettle();
      expect(repo.duplicateLimits, [50]);
      expect(find.textContaining('Live candidates'), findsOneWidget);
      expect(find.textContaining('1 of 2 candidate'), findsOneWidget);
      expect(find.text('Merge…'), findsNothing);
      await tester.tap(find.byKey(const Key('lead-duplicates-load-more')));
      await tester.pumpAndSettle();
      expect(repo.duplicateLimits, [50, 100]);
      expect(find.textContaining('2 of 2 candidate'), findsOneWidget);
    });

    testWidgets('import paste, confirm, verbatim report', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      var imported = 0;
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          child: MaterialApp(
            theme: LtTheme.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => FilledButton(
                  onPressed: () => showLeadImportDialog(
                    context,
                    repo,
                    onImported: () => imported++,
                  ),
                  child: const Text('Open import'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open import'));
      await tester.pumpAndSettle();
      expect(find.textContaining('business_name (required)'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('lead-import-csv')),
        'business_name,city\nAlpha Bakery,Berlin\nBeta Cafe,Munich\n',
      );
      await tester.ensureVisible(find.byKey(const Key('lead-import-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-import-submit')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Import 2 data row(s)?'), findsOneWidget);
      expect(repo.importCalls, 0);
      await tester.ensureVisible(find.byKey(const Key('lead-import-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-import-submit')));
      await tester.pumpAndSettle();
      expect(repo.importCalls, 1);
      expect(imported, 1);
      expect(find.textContaining('Created 2 lead(s)'), findsOneWidget);
      expect(find.textContaining('skipped 1 duplicate(s)'), findsOneWidget);
      expect(
        find.textContaining('Row 4: business_name is required'),
        findsOneWidget,
      );
    });

    testWidgets('import file-level error shows verbatim', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads()
        ..importFailure = const ValidationFailure(
          'Missing required header: business_name',
        );
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          child: MaterialApp(
            theme: LtTheme.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => FilledButton(
                  onPressed: () =>
                      showLeadImportDialog(context, repo, onImported: () {}),
                  child: const Text('Open import'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open import'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('lead-import-csv')),
        'name\nAlpha\n',
      );
      await tester.ensureVisible(find.byKey(const Key('lead-import-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-import-submit')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('lead-import-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-import-submit')));
      await tester.pumpAndSettle();
      expect(
        find.text('Missing required header: business_name'),
        findsOneWidget,
      );
    });
  });
}
