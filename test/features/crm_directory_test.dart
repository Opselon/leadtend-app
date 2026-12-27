// Wave 15: staff directory (contacts + accounts). Payload-contract
// tests capture the exact method/path/body the real repository emits
// (verified OpenAPI schemas + backend rbac_guard keys); widget tests
// prove segments/actions render and fetch only with their permission,
// and contact-point values stay unfetched without
// `fields.lead.contact.view`.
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
import 'package:leadtend_app/features/crm_directory/data/datasources/directory_remote_datasource.dart';
import 'package:leadtend_app/features/crm_directory/data/repositories/directory_repository_impl.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_detail_pages.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_page.dart';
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
    calls.add((options.method, options.uri.toString(), options.data));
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

const _contactJson = <String, Object?>{
  'id': 'c1',
  'workspace_id': 'w1',
  'account_id': 'a1',
  'account_name': 'Acme',
  'full_name': 'Ada Lovelace',
  'job_title': 'CTO',
  'notes': null,
  'contact_points': <Object?>[],
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

const _accountJson = <String, Object?>{
  'id': 'a1',
  'workspace_id': 'w1',
  'name': 'Acme',
  'domain': 'acme.example',
  'industry': 'Software',
  'city': 'Berlin',
  'country_code': 'DE',
  'notes': null,
  'contact_count': 3,
  'opportunity_count': 1,
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

const _pointJson = <String, Object?>{
  'id': 'p1',
  'workspace_id': 'w1',
  'contact_id': 'c1',
  'account_id': null,
  'lead_id': null,
  'channel': 'email',
  'value_raw': 'ada@acme.example',
  'value_normalized': 'ada@acme.example',
  'is_primary': true,
  'is_verified': false,
  'do_not_contact': false,
  'source': 'manual',
  'provenance': <String, Object?>{},
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

final class _FakeDirectoryRepository implements DirectoryRepository {
  int contactListCalls = 0;
  int accountListCalls = 0;
  int pointListCalls = 0;

  @override
  Future<Result<Page<DirectoryContact>>> contacts({
    String? search,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    contactListCalls++;
    return const Ok(
      Page(
        items: [
          DirectoryContact(
            id: 'c1',
            fullName: 'Ada Lovelace',
            jobTitle: 'CTO',
            accountName: 'Acme',
          ),
        ],
        total: 1,
        limit: 50,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<DirectoryContact>> contact(String id) async =>
      const Ok(DirectoryContact(id: 'c1', fullName: 'Ada Lovelace'));

  @override
  Future<Result<Page<DirectoryAccount>>> accounts({
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    accountListCalls++;
    return const Ok(
      Page(
        items: [DirectoryAccount(id: 'a1', name: 'Acme')],
        total: 1,
        limit: 50,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<List<DirectoryContactPoint>>> contactPoints(
    DirectoryTarget target,
    String ownerId,
  ) async {
    pointListCalls++;
    return const Ok([
      DirectoryContactPoint(
        id: 'p1',
        channel: 'email',
        value: 'ada@acme.example',
        isPrimary: true,
      ),
    ]);
  }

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

Future<void> _pump(
  WidgetTester tester,
  _FakeDirectoryRepository repo,
  List<String> keys,
  Widget home,
) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        directoryRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts', () {
    late _CaptureAdapter adapter;
    late DirectoryRepositoryImpl repo;

    setUp(() {
      adapter = _CaptureAdapter();
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://example.invalid',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;
      repo = DirectoryRepositoryImpl(
        DirectoryRemoteDataSource(
          ApiClient(cookieStore: SecureCookieStore(), dio: dio),
        ),
      );
    });

    test('contacts list sends search + pagination, parses page', () async {
      adapter.responseBody = {
        'items': [_contactJson],
        'total': 1,
        'limit': 50,
        'offset': 0,
      };
      final result = await repo.contacts(search: 'ada');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://example.invalid/api/v1/contacts'
        '?limit=50&offset=0&search=ada',
      );
      final page = result.valueOrNull!;
      expect(page.total, 1);
      expect(page.items.single.fullName, 'Ada Lovelace');
      expect(page.items.single.accountName, 'Acme');
    });

    test('create contact posts exact CreateContactRequest fields', () async {
      adapter.responseBody = _contactJson;
      await repo.createContact(
        const ContactDraft(
          fullName: ' Ada Lovelace ',
          accountId: 'a1',
          jobTitle: 'CTO',
          notes: '  ',
        ),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://example.invalid/api/v1/contacts',
      );
      expect(adapter.calls.single.$3, {
        'full_name': 'Ada Lovelace',
        'account_id': 'a1',
        'job_title': 'CTO',
      });
    });

    test('update + delete contact hit the item routes', () async {
      adapter.responseBody = _contactJson;
      await repo.updateContact(
        'c1',
        const ContactDraft(fullName: 'Ada Lovelace'),
      );
      await repo.deleteContact('c1');
      expect(adapter.calls[0].$1, 'PATCH');
      expect(adapter.calls[0].$2, 'https://example.invalid/api/v1/contacts/c1');
      expect(adapter.calls[1].$1, 'DELETE');
      expect(adapter.calls[1].$2, 'https://example.invalid/api/v1/contacts/c1');
    });

    test('create account posts exact fields, country uppercased', () async {
      adapter.responseBody = _accountJson;
      final result = await repo.createAccount(
        const AccountDraft(name: 'Acme', countryCode: 'de', city: 'Berlin'),
      );
      expect(adapter.calls.single.$3, {
        'name': 'Acme',
        'city': 'Berlin',
        'country_code': 'DE',
      });
      expect(result.valueOrNull!.contactCount, 3);
      expect(result.valueOrNull!.opportunityCount, 1);
    });

    test('contact point create/update/delete on account target', () async {
      adapter.responseBody = _pointJson;
      await repo.createContactPoint(
        DirectoryTarget.account,
        'a1',
        const ContactPointDraft(
          channel: 'email',
          value: 'ada@acme.example',
          isPrimary: true,
        ),
      );
      await repo.updateContactPoint(
        DirectoryTarget.account,
        'a1',
        'p1',
        doNotContact: true,
      );
      await repo.deleteContactPoint(DirectoryTarget.account, 'a1', 'p1');
      expect(adapter.calls[0].$1, 'POST');
      expect(
        adapter.calls[0].$2,
        'https://example.invalid/api/v1/accounts/a1/contact-points',
      );
      expect(adapter.calls[0].$3, {
        'channel': 'email',
        'value': 'ada@acme.example',
        'is_primary': true,
        'do_not_contact': false,
      });
      expect(adapter.calls[1].$1, 'PATCH');
      expect(adapter.calls[1].$3, {'do_not_contact': true});
      expect(adapter.calls[2].$1, 'DELETE');
      expect(
        adapter.calls[2].$2,
        'https://example.invalid/api/v1/accounts/a1/contact-points/p1',
      );
    });
  });

  group('permission gating', () {
    testWidgets('customer sees no access and fetches nothing', (tester) async {
      final repo = _FakeDirectoryRepository();
      await _pump(tester, repo, const [
        Perm.customerProfileView,
      ], const DirectoryPage());
      expect(find.text('No access'), findsOneWidget);
      expect(repo.contactListCalls, 0);
      expect(repo.accountListCalls, 0);
    });

    testWidgets('contacts.view only: contacts fetched, accounts not, '
        'no create action', (tester) async {
      final repo = _FakeDirectoryRepository();
      await _pump(tester, repo, const [
        Perm.contactsView,
      ], const DirectoryPage());
      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(repo.contactListCalls, 1);
      expect(repo.accountListCalls, 0);
      expect(find.text('New contact'), findsNothing);
      expect(find.text('Accounts'), findsNothing);
    });

    testWidgets('contacts.create shows the create action', (tester) async {
      final repo = _FakeDirectoryRepository();
      await _pump(tester, repo, const [
        Perm.contactsView,
        Perm.contactsCreate,
        Perm.accountsView,
      ], const DirectoryPage());
      expect(find.text('New contact'), findsOneWidget);
      // Accounts segment exists but is not fetched until selected.
      expect(find.text('Accounts'), findsOneWidget);
      expect(repo.accountListCalls, 0);
    });

    testWidgets('contact detail without contact-field permission '
        'fetches no contact points', (tester) async {
      final repo = _FakeDirectoryRepository();
      await _pump(tester, repo, const [
        Perm.contactsView,
      ], const ContactDetailPage(contactId: 'c1'));
      expect(find.textContaining('hidden for your role'), findsOneWidget);
      expect(repo.pointListCalls, 0);
    });

    testWidgets('contact detail with contact-field permission '
        'shows real contact points', (tester) async {
      final repo = _FakeDirectoryRepository();
      await _pump(tester, repo, const [
        Perm.contactsView,
        Perm.leadContactView,
      ], const ContactDetailPage(contactId: 'c1'));
      expect(find.text('ada@acme.example'), findsOneWidget);
      expect(repo.pointListCalls, 1);
    });
  });
}
