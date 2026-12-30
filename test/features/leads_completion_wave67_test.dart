// Wave 67: lead completion (6 ops) — manual create
// (leads.create), soft delete to trash (leads.delete),
// intelligence full-profile upsert (intelligence.update),
// analysis-point create (fields.lead.ai.update), and atomic
// bulk edit for leads + accounts (leads.bulk_update /
// accounts.bulk_update) with server dry-run preview.
// Payload-contract tests capture exact method/path/body;
// widget tests prove permission gating with zero fetch,
// view-only sessions seeing no mutation controls, the
// dry-run → apply flow, and the intelligence echo (unedited
// server fields survive the PUT).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/bulk_edit.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_directory/data/datasources/directory_remote_datasource.dart';
import 'package:leadtend_app/features/crm_directory/data/repositories/directory_repository_impl.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_page.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/lead_detail_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.path, options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      200,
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
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

Capabilities _caps(List<String> keys, {String role = 'staff'}) => Capabilities(
  roleKey: role,
  roleName: role,
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Lead _lead(String id, String name) =>
    Lead(JsonRecord({'id': id, 'business_name': name, 'status': 'new'}));

final class _FakeLeadsRepo extends Fake implements LeadsRepository {
  int listCalls = 0;
  int allTagsCalls = 0;
  int intelligenceCalls = 0;
  int analysisPointCalls = 0;
  final List<String> createdNames = [];
  final List<String> deletedIds = [];
  final List<JsonMap> intelligenceBodies = [];
  final List<({String kind, String text})> addedPoints = [];
  final List<({List<String> ids, bool dryRun, String? status})> bulkEdits = [];
  BulkEditOutcome bulkOutcome = const BulkEditOutcome({
    'applied': false,
    'dry_run': true,
    'updated': 0,
    'results': [
      {'id': 'lead-1', 'status': 'would_update', 'message': null},
      {'id': 'lead-2', 'status': 'would_update', 'message': null},
    ],
  });

  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async {
    listCalls++;
    final items = [
      _lead('lead-1', 'Alpha Bakery'),
      _lead('lead-2', 'Beta Gym'),
    ];
    return Ok(Page(items: items, total: items.length, limit: limit, offset: 0));
  }

  @override
  Future<Result<Lead>> get(String id) async => Ok(_lead(id, 'Alpha Bakery'));

  @override
  Future<Result<List<JsonRecord>>> activities(String id) async => const Ok([]);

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
    createdNames.add(businessName);
    return Ok(_lead('lead-9', businessName));
  }

  @override
  Future<Result<LeadTrashReceipt>> deleteLead(String id) async {
    deletedIds.add(id);
    return const Ok(
      LeadTrashReceipt({
        'id': 'lead-1',
        'label': 'Alpha Bakery',
        'restore_until': '2027-01-29T00:00:00Z',
      }),
    );
  }

  @override
  Future<Result<LeadIntelligence?>> intelligence(String id) async {
    intelligenceCalls++;
    return const Ok(
      LeadIntelligence(
        JsonRecord({
          'summary': 'Old summary',
          'needs': ['website'],
          'evidence_citations': [
            {'url': 'https://example.test', 'quote': 'q'},
          ],
          'revenue_potential_min_usd': 1000,
          'postal_code': '10115',
        }),
      ),
    );
  }

  @override
  Future<Result<LeadIntelligence>> upsertIntelligence(
    String id,
    JsonMap body,
  ) async {
    intelligenceBodies.add(body);
    return Ok(LeadIntelligence(JsonRecord(body)));
  }

  @override
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id) async {
    analysisPointCalls++;
    return const Ok([]);
  }

  @override
  Future<Result<AnalysisPoint>> createAnalysisPoint(
    String id, {
    required String kind,
    required String text,
    String? evidence,
    int? confidence,
  }) async {
    addedPoints.add((kind: kind, text: text));
    return Ok(
      AnalysisPoint(JsonRecord({'id': 'p1', 'kind': kind, 'text': text})),
    );
  }

  @override
  Future<Result<List<LeadTag>>> allTags() async {
    allTagsCalls++;
    return const Ok([
      LeadTag(JsonRecord({'id': 'tag-1', 'name': 'Hot'})),
    ]);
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
    bulkEdits.add((ids: leadIds, dryRun: dryRun, status: status));
    if (dryRun) return Ok(bulkOutcome);
    return const Ok(
      BulkEditOutcome({
        'applied': true,
        'dry_run': false,
        'updated': 2,
        'results': [
          {'id': 'lead-1', 'status': 'updated', 'message': null},
          {'id': 'lead-2', 'status': 'updated', 'message': null},
        ],
      }),
    );
  }
}

final class _FakeDirectoryRepo extends Fake implements DirectoryRepository {
  int accountListCalls = 0;
  final List<({List<String> ids, bool dryRun, String? city})> bulkEdits = [];

  @override
  Future<Result<Page<DirectoryAccount>>> accounts({
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    accountListCalls++;
    return const Ok(
      Page(
        items: [
          DirectoryAccount(id: 'a1', name: 'Acme'),
          DirectoryAccount(id: 'a2', name: 'Globex'),
        ],
        total: 2,
        limit: 50,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<BulkEditOutcome>> bulkUpdateAccounts(
    List<String> accountIds, {
    String? city,
    String? countryCode,
    String? industry,
    bool dryRun = false,
  }) async {
    bulkEdits.add((ids: accountIds, dryRun: dryRun, city: city));
    return Ok(
      BulkEditOutcome({
        'applied': !dryRun,
        'dry_run': dryRun,
        'updated': dryRun ? 0 : accountIds.length,
        'results': [
          for (final id in accountIds)
            {
              'id': id,
              'status': dryRun ? 'would_update' : 'updated',
              'message': null,
            },
        ],
      }),
    );
  }
}

void main() {
  group('payload contract', () {
    test('lead ops hit exact method/path/body', () async {
      final adapter = _CaptureAdapter();
      final repo = LeadsRepositoryImpl(LeadsRemoteDataSource(_api(adapter)));

      adapter.responseBody = {
        'id': 'lead-9',
        'business_name': 'Gamma Cafe',
        'status': 'new',
      };
      final created = await repo.createLead(
        businessName: ' Gamma Cafe ',
        segment: 'no_website',
        city: 'Urmia',
        email: '  ',
      );
      expect(created.valueOrNull?.businessName, 'Gamma Cafe');

      adapter.responseBody = {
        'id': 'lead-9',
        'label': 'Gamma Cafe',
        'restore_until': '2027-01-29T00:00:00Z',
      };
      final receipt = await repo.deleteLead('lead-9');
      expect(receipt.valueOrNull?.label, 'Gamma Cafe');
      expect(receipt.valueOrNull?.restoreUntil, isNotNull);

      adapter.responseBody = {'summary': 'S', 'needs': <String>[]};
      await repo.upsertIntelligence('lead-9', {
        'summary': 'S',
        'needs': <String>[],
        'evidence_citations': <Object?>[],
      });

      adapter.responseBody = {
        'id': 'p1',
        'kind': 'strength',
        'text': 'Busy location',
      };
      final point = await repo.createAnalysisPoint(
        'lead-9',
        kind: 'strength',
        text: ' Busy location ',
        confidence: 80,
      );
      expect(point.valueOrNull?.kind, 'strength');

      adapter.responseBody = {
        'applied': false,
        'dry_run': true,
        'updated': 0,
        'results': [
          {'id': 'lead-1', 'status': 'error', 'message': 'bad transition'},
        ],
      };
      final outcome = await repo.bulkUpdateLeads(
        ['lead-1'],
        status: 'won',
        dryRun: true,
      );
      expect(outcome.valueOrNull?.applied, isFalse);
      expect(outcome.valueOrNull?.errors.single.message, 'bad transition');

      expect(adapter.calls.map((c) => '${c.$1} ${c.$2} ${jsonEncode(c.$3)}'), [
        'POST /api/v1/leads '
            '{"business_name":"Gamma Cafe","segment":"no_website",'
            '"city":"Urmia"}',
        'DELETE /api/v1/leads/lead-9 null',
        'PUT /api/v1/leads/lead-9/intelligence '
            '{"summary":"S","needs":[],"evidence_citations":[]}',
        'POST /api/v1/leads/lead-9/analysis-points '
            '{"kind":"strength","text":"Busy location","confidence":80}',
        'POST /api/v1/leads/bulk-update '
            '{"lead_ids":["lead-1"],"status":"won","add_tag_ids":[],'
            '"remove_tag_ids":[],"dry_run":true}',
      ]);
    });

    test('accounts bulk edit hits exact method/path/body', () async {
      final adapter = _CaptureAdapter();
      final repo = DirectoryRepositoryImpl(
        DirectoryRemoteDataSource(_api(adapter)),
      );
      adapter.responseBody = {
        'applied': true,
        'dry_run': false,
        'updated': 2,
        'results': <Object?>[],
      };
      final outcome = await repo.bulkUpdateAccounts(
        ['a1', 'a2'],
        city: ' Berlin ',
        industry: '',
      );
      expect(outcome.valueOrNull?.updated, 2);
      expect(adapter.calls.map((c) => '${c.$1} ${c.$2} ${jsonEncode(c.$3)}'), [
        'POST /api/v1/accounts/bulk-update '
            '{"account_ids":["a1","a2"],"city":"Berlin","dry_run":false}',
      ]);
    });
  });

  group('leads page gating and flows', () {
    Future<void> pumpLeads(
      WidgetTester tester,
      _FakeLeadsRepo leads,
      Capabilities caps,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            leadsRepositoryProvider.overrideWithValue(leads),
            capabilitiesProvider.overrideWithValue(caps),
          ],
          child: MaterialApp.router(
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => const Scaffold(body: LeadsPage()),
                ),
                GoRoute(
                  path: '/crm/leads/:id',
                  builder: (_, _) => const Scaffold(body: Text('Lead detail')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('view-only session sees no create or bulk controls', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo();
      await pumpLeads(tester, leads, _caps([Perm.leadsView]));
      expect(find.byKey(const Key('leads-create-button')), findsNothing);
      expect(find.byKey(const Key('leads-select-toggle')), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      await tester.longPress(find.byKey(const Key('lead-lead-1')));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNothing);
      expect(leads.allTagsCalls, 0);
    });

    testWidgets('create lead flow submits the draft', (tester) async {
      final leads = _FakeLeadsRepo();
      await pumpLeads(tester, leads, _caps([Perm.leadsView, Perm.leadsCreate]));
      await tester.tap(find.byKey(const Key('leads-create-button')));
      await tester.pumpAndSettle();
      // Confirm stays disabled until a business name exists.
      final confirm = tester.widget<FilledButton>(
        find.byKey(const Key('create-lead-confirm')),
      );
      expect(confirm.onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('create-lead-business-name')),
        'Gamma Cafe',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('create-lead-confirm')));
      await tester.pumpAndSettle();
      expect(leads.createdNames, ['Gamma Cafe']);
      expect(find.text('Lead "Gamma Cafe" created.'), findsOneWidget);
    });

    testWidgets('bulk edit dry-runs, previews, then applies', (tester) async {
      final leads = _FakeLeadsRepo();
      await pumpLeads(
        tester,
        leads,
        _caps([Perm.leadsView, Perm.leadsBulkUpdate]),
      );
      await tester.tap(find.byKey(const Key('leads-select-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-select-lead-1')));
      await tester.tap(find.byKey(const Key('lead-select-lead-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-edit-button')));
      await tester.pumpAndSettle();
      // No tags.view: catalog never fetched, honest notice shown.
      expect(leads.allTagsCalls, 0);
      expect(
        find.textContaining('Tags cannot be listed without'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('bulk-edit-status')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Qualified').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-edit-preview')));
      await tester.pumpAndSettle();
      expect(leads.bulkEdits.length, 1);
      expect(leads.bulkEdits.single.dryRun, isTrue);
      expect(leads.bulkEdits.single.status, 'qualified');
      expect(find.textContaining('Preview only'), findsOneWidget);
      await tester.tap(find.byKey(const Key('bulk-edit-apply')));
      await tester.pumpAndSettle();
      expect(leads.bulkEdits.length, 2);
      expect(leads.bulkEdits.last.dryRun, isFalse);
      expect(find.text('Bulk edit applied to 2 leads.'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
    });

    testWidgets('bulk tag controls need tags.assign, not just tags.view', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo();
      await pumpLeads(
        tester,
        leads,
        _caps([Perm.leadsView, Perm.leadsBulkUpdate, Perm.tagsView]),
      );
      await tester.tap(find.byKey(const Key('leads-select-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-select-lead-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-edit-button')));
      await tester.pumpAndSettle();
      // Catalog not fetched, no tag checkboxes, honest notice.
      expect(leads.allTagsCalls, 0);
      expect(find.byKey(const Key('bulk-edit-add-tag-tag-1')), findsNothing);
      expect(
        find.textContaining('Tag changes need the tags.assign'),
        findsOneWidget,
      );
    });

    testWidgets('bulk edit preview with errors offers no apply', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo()
        ..bulkOutcome = const BulkEditOutcome({
          'applied': false,
          'dry_run': true,
          'updated': 0,
          'results': [
            {
              'id': 'lead-1',
              'status': 'error',
              'message': 'status transition new -> won is not allowed',
            },
            {'id': 'lead-2', 'status': 'would_update', 'message': null},
          ],
        });
      await pumpLeads(
        tester,
        leads,
        _caps([Perm.leadsView, Perm.leadsBulkUpdate]),
      );
      await tester.tap(find.byKey(const Key('leads-select-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-select-lead-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-edit-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-edit-do-not-contact')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bulk-edit-preview')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('status transition new -> won'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('bulk-edit-apply')), findsNothing);
      expect(leads.bulkEdits.length, 1);
    });
  });

  group('lead detail gating and flows', () {
    Future<void> pumpDetail(
      WidgetTester tester,
      _FakeLeadsRepo leads,
      Capabilities caps,
    ) async {
      tester.view.physicalSize = const Size(1280, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            leadsRepositoryProvider.overrideWithValue(leads),
            capabilitiesProvider.overrideWithValue(caps),
          ],
          child: MaterialApp.router(
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => const Scaffold(body: Text('Leads list')),
                ),
                GoRoute(
                  path: '/crm/leads',
                  builder: (_, _) => const Scaffold(body: Text('Leads list')),
                ),
                GoRoute(
                  path: '/detail',
                  builder: (_, _) => const LeadDetailPage(leadId: 'lead-1'),
                ),
              ],
              initialLocation: '/detail',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('view-only detail: no delete/edit/add controls, '
        'intelligence fetched only with view', (tester) async {
      final leads = _FakeLeadsRepo();
      await pumpDetail(tester, leads, _caps([Perm.leadsView]));
      expect(find.byKey(const Key('lead-delete-button')), findsNothing);
      expect(find.byKey(const Key('intelligence-edit-button')), findsNothing);
      expect(find.byKey(const Key('analysis-point-add-button')), findsNothing);
      // Sections without their view permission never fetch.
      expect(leads.intelligenceCalls, 0);
      expect(leads.analysisPointCalls, 0);
    });

    testWidgets('delete moves to trash and pops with deadline', (tester) async {
      final leads = _FakeLeadsRepo();
      await pumpDetail(
        tester,
        leads,
        _caps([Perm.leadsView, Perm.leadsDelete]),
      );
      await tester.tap(find.byKey(const Key('lead-delete-button')));
      await tester.pumpAndSettle();
      expect(find.text('Delete this lead?'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(leads.deletedIds, ['lead-1']);
      expect(
        find.textContaining('Lead moved to trash. Restorable until'),
        findsOneWidget,
      );
    });

    testWidgets('intelligence edit echoes unedited server fields', (
      tester,
    ) async {
      final leads = _FakeLeadsRepo();
      await pumpDetail(
        tester,
        leads,
        _caps([Perm.leadsView, Perm.intelligenceView, Perm.intelligenceUpdate]),
      );
      expect(leads.intelligenceCalls, greaterThan(0));
      final editButton = find.byKey(const Key('intelligence-edit-button'));
      await tester.ensureVisible(editButton);
      await tester.pumpAndSettle();
      await tester.tap(editButton);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('intel-summary')),
        'New summary',
      );
      await tester.tap(find.byKey(const Key('intel-save')));
      await tester.pumpAndSettle();
      expect(leads.intelligenceBodies.length, 1);
      final body = leads.intelligenceBodies.single;
      expect(body['summary'], 'New summary');
      expect(body['needs'], ['website']);
      // Echoed verbatim, not wiped by the full-profile PUT.
      expect(body['evidence_citations'], [
        {'url': 'https://example.test', 'quote': 'q'},
      ]);
      expect(body['revenue_potential_min_usd'], 1000);
      expect(body['postal_code'], '10115');
    });

    testWidgets('analysis point add flow', (tester) async {
      final leads = _FakeLeadsRepo();
      await pumpDetail(
        tester,
        leads,
        _caps([Perm.leadsView, Perm.leadAiFieldsView, Perm.leadAiFieldsUpdate]),
      );
      final addButton = find.byKey(const Key('analysis-point-add-button'));
      await tester.ensureVisible(addButton);
      await tester.pumpAndSettle();
      await tester.tap(addButton);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('analysis-point-text')),
        'Busy location',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('analysis-point-confirm')));
      await tester.pumpAndSettle();
      expect(leads.addedPoints, [(kind: 'strength', text: 'Busy location')]);
    });
  });

  group('directory accounts bulk edit', () {
    Future<void> pumpDirectory(
      WidgetTester tester,
      _FakeDirectoryRepo repo,
      Capabilities caps,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            directoryRepositoryProvider.overrideWithValue(repo),
            capabilitiesProvider.overrideWithValue(caps),
          ],
          child: MaterialApp.router(
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => const Scaffold(body: DirectoryPage()),
                ),
                GoRoute(
                  path: '/crm/directory/accounts/:id',
                  builder: (_, _) =>
                      const Scaffold(body: Text('Account detail')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('view-only accounts: no selection UI', (tester) async {
      final repo = _FakeDirectoryRepo();
      await pumpDirectory(tester, repo, _caps([Perm.accountsView]));
      expect(find.byKey(const Key('accounts-select-toggle')), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      await tester.longPress(find.byKey(const Key('account-a1')));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNothing);
      expect(repo.bulkEdits, isEmpty);
    });

    testWidgets('accounts bulk edit dry-runs then applies', (tester) async {
      final repo = _FakeDirectoryRepo();
      await pumpDirectory(
        tester,
        repo,
        _caps([Perm.accountsView, Perm.accountsBulkUpdate]),
      );
      await tester.tap(find.byKey(const Key('accounts-select-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('account-select-a1')));
      await tester.tap(find.byKey(const Key('account-select-a2')));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.byKey(const Key('accounts-bulk-edit-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('accounts-bulk-city')),
        'Berlin',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('accounts-bulk-preview')));
      await tester.pumpAndSettle();
      expect(repo.bulkEdits.length, 1);
      expect(repo.bulkEdits.single.dryRun, isTrue);
      expect(repo.bulkEdits.single.city, 'Berlin');
      await tester.tap(find.byKey(const Key('bulk-edit-apply')));
      await tester.pumpAndSettle();
      expect(repo.bulkEdits.length, 2);
      expect(repo.bulkEdits.last.dryRun, isFalse);
      expect(find.text('Bulk edit applied to 2 accounts.'), findsOneWidget);
    });
  });
}
