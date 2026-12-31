// Business directory profile + document download + fresh
// record details: payload-contract tests capture the exact
// method/path/body the real repositories emit for PUT
// /customer/businesses/{id}/directory, GET
// /customer/businesses/{id}/documents/{document_id}/download,
// GET /customer/accounting/entries/{id}, GET
// /customer/contacts/{id}, GET /customer/inventory/items/{id}
// and GET /customer/marketing/campaigns/{id}; widget tests
// prove no key = no affordance/zero fetch, the directory form
// sends only set fields and never claims a listing for an
// unverified business, document download refusals show
// verbatim, and row taps open fresh detail (never the list
// row). Fixtures are labelled test data only.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/content_business/data/content_business_datasource.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/businesses_page.dart';
import 'package:leadtend_app/features/customer_workspace/data/datasources/workspace_remote_datasource.dart';
import 'package:leadtend_app/features/customer_workspace/data/migration_repository.dart';
import 'package:leadtend_app/features/customer_workspace/data/repositories/customer_workspace_repository_impl.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/domain/repositories/customer_workspace_repository.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/accounting_page.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/contacts_invoices_page.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/inventory_page.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/marketing_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  final Map<String, Object?> responses = {};
  List<int>? bytesResponse;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.path, options.data));
    if (bytesResponse != null) {
      return ResponseBody.fromBytes(
        bytesResponse!,
        200,
        headers: {
          Headers.contentTypeHeader: ['application/pdf'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(responses[options.uri.path] ?? const <String, Object?>{}),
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
  )..httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

Capabilities _caps(List<String> permissions) => Capabilities(
  roleKey: 'customer',
  roleName: 'Customer',
  permissions: [
    for (final key in permissions) GrantedPermission(key: key, scope: 'all'),
  ],
);

final class _BusinessRepo extends Fake implements ContentBusinessRepository {
  int directoryCalls = 0;
  int downloadCalls = 0;
  JsonMap? directoryBody;
  Failure? downloadFailure;

  @override
  Future<Result<JsonMap>> businesses({String? q, String? status}) async =>
      const Ok({
        'items': [
          {
            'id': 'biz-1',
            'name': 'Fixture Trading',
            'status': 'pending_verification',
            'onboarding_percent': 60,
            'member_count': 2,
            'document_count': 1,
            'my_role': 'owner',
          },
        ],
        'total': 1,
      });

  @override
  Future<Result<JsonMap>> myInvitations() async =>
      const Ok({'items': <Object?>[], 'total': 0});

  @override
  Future<Result<JsonMap>> businessStats() async => const Ok({});

  @override
  Future<Result<JsonMap>> businessDocuments(String id) async => const Ok({
    'items': [
      {
        'id': 'doc-1',
        'filename': 'registration.pdf',
        'kind': 'registration_certificate',
        'status': 'pending',
        'content_type': 'application/pdf',
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> updateDirectoryProfile(
    String id,
    JsonMap body,
  ) async {
    directoryCalls++;
    directoryBody = body;
    return const Ok({
      'business_id': 'biz-1',
      'is_public': true,
      'business_status': 'pending_verification',
      'headline': 'Fixture headline',
      'capabilities': ['widgets'],
      'service_areas': <String>[],
      'currency': 'USD',
    });
  }

  @override
  Future<Result<List<int>>> downloadDocument(
    String id,
    String documentId,
  ) async {
    downloadCalls++;
    if (downloadFailure != null) return Err(downloadFailure!);
    return const Ok([37, 80, 68, 70]);
  }
}

final class _WorkspaceRepo extends Fake implements CustomerWorkspaceRepository {
  int entryDetailCalls = 0;
  int itemDetailCalls = 0;
  int campaignDetailCalls = 0;
  Failure? entryFailure;

  @override
  Future<Result<List<AccountingEntry>>> accountingEntries({
    EntryKind? kind,
    String? category,
    String? query,
    String? from,
    String? to,
  }) async => const Ok([
    AccountingEntry(
      id: 'entry-1',
      kind: EntryKind.income,
      category: 'Sales',
      amountMinor: 10000,
      description: 'List row description',
      occurredOn: '2026-12-01',
    ),
  ]);

  @override
  Future<Result<AccountingEntry>> accountingEntry(String id) async {
    entryDetailCalls++;
    if (entryFailure != null) return Err(entryFailure!);
    return const Ok(
      AccountingEntry(
        id: 'entry-1',
        kind: EntryKind.income,
        category: 'Sales',
        amountMinor: 12500,
        description: 'Fresh detail description',
        occurredOn: '2026-12-02',
      ),
    );
  }

  @override
  Future<Result<List<AccountingSummary>>> accountingSummary() async =>
      const Ok([]);

  @override
  Future<Result<List<InventoryItem>>> inventoryItems({
    String? query,
    bool lowStockOnly = false,
  }) async => const Ok([
    InventoryItem(id: 'item-1', name: 'Gloves', quantity: 3, unit: 'boxes'),
  ]);

  @override
  Future<Result<InventoryItem>> inventoryItem(String id) async {
    itemDetailCalls++;
    return const Ok(
      InventoryItem(
        id: 'item-1',
        name: 'Gloves',
        quantity: 7,
        unit: 'boxes',
        reorderNote: 'Fresh reorder note',
      ),
    );
  }

  @override
  Future<Result<InventorySummary>> inventorySummary() async =>
      const Ok(InventorySummary(itemCount: 1));

  @override
  Future<Result<List<Campaign>>> campaigns({
    String? status,
    String? query,
  }) async => const Ok([Campaign(id: 'campaign-1', name: 'Spring ads')]);

  @override
  Future<Result<Campaign>> campaign(String id) async {
    campaignDetailCalls++;
    return const Ok(
      Campaign(
        id: 'campaign-1',
        name: 'Spring ads',
        status: 'active',
        notes: 'Fresh campaign note',
      ),
    );
  }

  @override
  Future<Result<MarketingSummary>> marketingSummary() async =>
      const Ok(MarketingSummary(campaignCount: 1));
}

final class _MigrationRepo extends Fake implements MigrationRepository {
  int contactListCalls = 0;
  int contactDetailCalls = 0;

  @override
  Future<Result<Object?>> contacts({String? kind, String? query}) async {
    contactListCalls++;
    return const Ok({
      'items': [
        {
          'id': 'contact-1',
          'kind': 'customer',
          'name': 'Fixture Buyer',
          'email': 'buyer@example.test',
        },
      ],
      'total': 1,
    });
  }

  @override
  Future<Result<JsonMap>> contact(String id) async {
    contactDetailCalls++;
    return const Ok({
      'id': 'contact-1',
      'kind': 'customer',
      'name': 'Fixture Buyer',
      'notes': 'Fresh contact note',
      'external_ref': 'import-42',
    });
  }
}

Widget _harness({
  required Widget home,
  required List<String> permissions,
  _BusinessRepo? businessRepo,
  _WorkspaceRepo? workspaceRepo,
  MigrationRepository? migrationRepo,
}) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    if (businessRepo != null)
      contentBusinessRepositoryProvider.overrideWithValue(businessRepo),
    if (workspaceRepo != null)
      customerWorkspaceRepositoryProvider.overrideWithValue(workspaceRepo),
    if (migrationRepo != null)
      migrationRepositoryProvider.overrideWithValue(migrationRepo),
    sessionProvider.overrideWithValue(null),
    capabilitiesProvider.overrideWithValue(_caps(permissions)),
  ],
  child: MaterialApp(home: Scaffold(body: home)),
);

Future<void> _pump(WidgetTester tester, Widget widget) =>
    tester.pumpWidget(widget);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('directory profile PUT sends only the partial body', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/customer/businesses/biz-9/directory'] = {
          'business_id': 'biz-9',
          'is_public': true,
          'business_status': 'verified',
        };
      final saved =
          (await ContentBusinessDataSource(_api(adapter))
                  .updateDirectoryProfile('biz-9', {
                    'is_public': true,
                    'headline': 'Fixture',
                  }))
              .valueOrNull!;
      expect(saved['business_status'], 'verified');
      expect(adapter.calls.single.$1, 'PUT');
      expect(
        adapter.calls.single.$2,
        '/api/v1/customer/businesses/biz-9/directory',
      );
      expect(adapter.calls.single.$3, {
        'is_public': true,
        'headline': 'Fixture',
      });
    });

    test('document download GET returns raw bytes', () async {
      final adapter = _CaptureAdapter()..bytesResponse = [37, 80, 68, 70];
      final bytes = (await ContentBusinessDataSource(
        _api(adapter),
      ).downloadDocument('biz-9', 'doc-9')).valueOrNull!;
      expect(bytes, [37, 80, 68, 70]);
      expect(adapter.calls.single, (
        'GET',
        '/api/v1/customer/businesses/biz-9/documents/doc-9/download',
        null,
      ));
    });

    test('accounting entry detail GET parses the fresh record', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/customer/accounting/entries/entry-9'] = {
          'id': 'entry-9',
          'kind': 'expense',
          'category': 'Rent',
          'amount_minor': 50000,
          'currency': 'USD',
          'occurred_on': '2026-12-03',
        };
      final repo = CustomerWorkspaceRepositoryImpl(
        WorkspaceRemoteDataSource(_api(adapter)),
      );
      final entry = (await repo.accountingEntry('entry-9')).valueOrNull!;
      expect(entry.category, 'Rent');
      expect(entry.amountMinor, 50000);
      expect(
        adapter.calls.single.$2,
        '/api/v1/customer/accounting/entries/entry-9',
      );
    });

    test('contact detail GET hits the single-record path', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/customer/contacts/contact-9'] = {
          'id': 'contact-9',
          'kind': 'supplier',
          'name': 'Fixture Supplier',
          'notes': 'Fresh note',
        };
      final contact = (await MigrationRepository(
        _api(adapter),
      ).contact('contact-9')).valueOrNull!;
      expect(contact['notes'], 'Fresh note');
      expect(adapter.calls.single.$2, '/api/v1/customer/contacts/contact-9');
    });

    test('inventory item detail GET parses quantity', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/customer/inventory/items/item-9'] = {
          'id': 'item-9',
          'name': 'Gloves',
          'quantity': 7,
          'currency': 'USD',
        };
      final repo = CustomerWorkspaceRepositoryImpl(
        WorkspaceRemoteDataSource(_api(adapter)),
      );
      final item = (await repo.inventoryItem('item-9')).valueOrNull!;
      expect(item.quantity, 7);
      expect(
        adapter.calls.single.$2,
        '/api/v1/customer/inventory/items/item-9',
      );
    });

    test('campaign detail GET parses status and notes', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/customer/marketing/campaigns/campaign-9'] = {
          'id': 'campaign-9',
          'name': 'Spring ads',
          'status': 'active',
          'currency': 'USD',
          'notes': 'Fresh note',
        };
      final repo = CustomerWorkspaceRepositoryImpl(
        WorkspaceRemoteDataSource(_api(adapter)),
      );
      final campaign = (await repo.campaign('campaign-9')).valueOrNull!;
      expect(campaign.status, 'active');
      expect(campaign.notes, 'Fresh note');
      expect(
        adapter.calls.single.$2,
        '/api/v1/customer/marketing/campaigns/campaign-9',
      );
    });
  });

  group('business directory profile + document download', () {
    testWidgets('no b2b manage key: no directory affordance', (tester) async {
      final repo = _BusinessRepo();
      await _pump(
        tester,
        _harness(
          home: const BusinessesPage(),
          permissions: const [Perm.customerBusinessesView],
          businessRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Directory profile'), findsNothing);
      expect(repo.directoryCalls, 0);
    });

    testWidgets('manage saves only set fields, unverified is not listed', (
      tester,
    ) async {
      final repo = _BusinessRepo();
      await _pump(
        tester,
        _harness(
          home: const BusinessesPage(),
          permissions: const [
            Perm.customerBusinessesView,
            Perm.customerB2bManage,
          ],
          businessRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Directory profile'));
      expect(find.textContaining('starts empty'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Headline (max 200 characters)'),
        'Fixture headline',
      );
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'Capabilities (comma-separated, max 30)',
        ),
        'widgets, widgets, gadgets',
      );
      await tester.tap(find.text('Save directory profile'));
      await tester.pumpAndSettle();
      expect(repo.directoryCalls, 1);
      expect(repo.directoryBody, {
        'headline': 'Fixture headline',
        'capabilities': ['widgets', 'gadgets'],
      });
      expect(find.textContaining('Not publicly listed'), findsOneWidget);
      expect(
        find.textContaining('Business status: pending_verification'),
        findsOneWidget,
      );
    });

    testWidgets('no businesses view key: no download affordance', (
      tester,
    ) async {
      final repo = _BusinessRepo();
      await _pump(
        tester,
        _harness(
          home: const BusinessesPage(),
          permissions: const [],
          businessRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Documents'));
      expect(find.text('registration.pdf'), findsOneWidget);
      expect(find.byTooltip('Download document'), findsNothing);
      expect(repo.downloadCalls, 0);
    });

    testWidgets('download refusal shows verbatim in dialog', (tester) async {
      final repo = _BusinessRepo()
        ..downloadFailure = const NotFoundFailure('Document not found');
      await _pump(
        tester,
        _harness(
          home: const BusinessesPage(),
          permissions: const [Perm.customerBusinessesView],
          businessRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Documents'));
      await tester.tap(find.byTooltip('Download document'));
      await tester.pumpAndSettle();
      expect(repo.downloadCalls, 1);
      expect(find.text('Document not found'), findsOneWidget);
      expect(find.text('Registration documents'), findsOneWidget);
    });
  });

  group('fresh record details', () {
    testWidgets('accounting row tap fetches fresh detail', (tester) async {
      final repo = _WorkspaceRepo();
      await _pump(
        tester,
        _harness(
          home: const AccountingPage(),
          permissions: const [Perm.customerAccountingView],
          workspaceRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      expect(repo.entryDetailCalls, 1);
      expect(find.textContaining('Fresh detail description'), findsOneWidget);
    });

    testWidgets('accounting without view key fetches no detail', (
      tester,
    ) async {
      final repo = _WorkspaceRepo();
      await _pump(
        tester,
        _harness(
          home: const AccountingPage(),
          permissions: const [Perm.customerAccountingManage],
          workspaceRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      expect(repo.entryDetailCalls, 0);
      expect(find.text('Entry details'), findsNothing);
    });

    testWidgets('accounting detail refusal shows verbatim', (tester) async {
      final repo = _WorkspaceRepo()
        ..entryFailure = const NotFoundFailure('Accounting entry not found');
      await _pump(
        tester,
        _harness(
          home: const AccountingPage(),
          permissions: const [Perm.customerAccountingView],
          workspaceRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      expect(find.text('Accounting entry not found'), findsOneWidget);
    });

    testWidgets('inventory row tap fetches fresh detail', (tester) async {
      final repo = _WorkspaceRepo();
      await _pump(
        tester,
        _harness(
          home: const InventoryPage(),
          permissions: const [Perm.customerInventoryView],
          workspaceRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Gloves'));
      expect(repo.itemDetailCalls, 1);
      expect(find.textContaining('Fresh reorder note'), findsOneWidget);
      expect(find.textContaining('Quantity: 7 boxes'), findsOneWidget);
    });

    testWidgets('inventory without view key fetches no detail', (tester) async {
      final repo = _WorkspaceRepo();
      await _pump(
        tester,
        _harness(
          home: const InventoryPage(),
          permissions: const [],
          workspaceRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Gloves'));
      expect(repo.itemDetailCalls, 0);
    });

    testWidgets('campaign row tap fetches fresh detail', (tester) async {
      final repo = _WorkspaceRepo();
      await _pump(
        tester,
        _harness(
          home: const MarketingPage(),
          permissions: const [Perm.customerMarketingView],
          workspaceRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Spring ads'));
      expect(repo.campaignDetailCalls, 1);
      expect(find.textContaining('Fresh campaign note'), findsOneWidget);
    });

    testWidgets('campaign without view key fetches no detail', (tester) async {
      final repo = _WorkspaceRepo();
      await _pump(
        tester,
        _harness(
          home: const MarketingPage(),
          permissions: const [],
          workspaceRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Spring ads'));
      expect(repo.campaignDetailCalls, 0);
    });

    testWidgets('contact row tap fetches fresh detail', (tester) async {
      final repo = _MigrationRepo();
      await _pump(
        tester,
        _harness(
          home: const ContactsInvoicesPage(),
          permissions: const [Perm.customerContactsView],
          migrationRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Fixture Buyer'));
      expect(repo.contactDetailCalls, 1);
      expect(find.textContaining('Fresh contact note'), findsOneWidget);
      expect(find.textContaining('import-42'), findsOneWidget);
    });

    testWidgets('contacts without view key fetch nothing at all', (
      tester,
    ) async {
      final repo = _MigrationRepo();
      await _pump(
        tester,
        _harness(
          home: const ContactsInvoicesPage(),
          permissions: const [Perm.customerContactsManage],
          migrationRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.contactListCalls, 0);
      expect(repo.contactDetailCalls, 0);
      expect(find.text('Fixture Buyer'), findsNothing);
    });
  });
}
