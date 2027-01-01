//: B2B relationship lifecycle depth — POST
// /customer/b2b/relationships, POST .../{id}/status,
// GET+POST .../{id}/notes (create/status/notes-post
// customer.b2b.manage, notes-get customer.b2b.view, no
// step-up; DTOs deny_unknown_fields; any of the five
// statuses may follow any other; notes append-only, max
// 4000 chars). Endpoint contracts, payload builders,
// permission gating with zero fetch without the view key
// (manage-only included), confirm dialogs naming the
// record, verbatim refusals, refresh only after server
// confirmation, failed refresh = stale + manage paused.
// Fixtures mirror the documented DTO shapes only.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/b2b_commerce/data/b2b_datasource.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:leadtend_app/features/b2b_commerce/presentation/pages/b2b_page.dart';
import 'package:material_ui/material_ui.dart';

const _buyerId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _supplierId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
const _relId = 'cccccccc-cccc-cccc-cccc-cccccccccccc';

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

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(baseUrl: 'https://leadtend.tech', validateStatus: (_) => true),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(dio: dio, cookieStore: SecureCookieStore());
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'staff',
  permissions: <GrantedPermission>[
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

final class _FakeB2b implements B2bRepository {
  int totalCalls = 0;
  int createCalls = 0;
  int statusCalls = 0;
  int notesGetCalls = 0;
  int notePostCalls = 0;
  Failure? createFailure;
  Failure? refreshFailure;
  bool failNextRefresh = false;

  List<JsonMap> rels = [
    {
      'id': _relId,
      'buyer_business_id': _buyerId,
      'supplier_business_id': _supplierId,
      'supplier_name': 'Acme Supply',
      'supplier_verified': true,
      'status': 'prospect',
      'note_count': 1,
      'created_at': '2026-12-01T00:00:00Z',
    },
  ];
  List<JsonMap> notes = [
    {
      'id': 'dddddddd-dddd-dddd-dddd-dddddddddddd',
      'relationship_id': _relId,
      'body': 'Called about lead times.',
      'created_at': '2026-12-02T00:00:00Z',
    },
  ];

  JsonMap _list(List<JsonMap> items) => {
    'items': items,
    'total': items.length,
    'limit': 100,
    'offset': 0,
  };

  @override
  Future<Result<JsonMap>> stats() async {
    totalCalls++;
    return const Ok({
      'directory_public_businesses': 1,
      'relationships': 1,
      'rfqs_open_as_buyer': 0,
      'rfq_invites_pending_as_supplier': 0,
      'quotations_submitted_as_supplier': 0,
      'contracts_active': 0,
      'purchase_orders_open_as_buyer': 0,
      'purchase_orders_open_as_supplier': 0,
    });
  }

  @override
  Future<Result<JsonMap>> directory({String? q, String? category}) async {
    totalCalls++;
    return Ok(
      _list(const [
        {'business_id': _supplierId, 'name': 'Acme Supply', 'verified': true},
        {
          'business_id': 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee',
          'name': 'Unverified Co',
          'verified': false,
        },
      ]),
    );
  }

  @override
  Future<Result<JsonMap>> directoryEntry(String businessId) async {
    totalCalls++;
    return const Ok({});
  }

  @override
  Future<Result<JsonMap>> relationships({String? status}) async {
    totalCalls++;
    if (failNextRefresh) {
      failNextRefresh = false;
      return Err(refreshFailure ?? const NetworkFailure('offline'));
    }
    return Ok(_list(rels));
  }

  @override
  Future<Result<JsonMap>> qualifyRelationship(String id) async {
    totalCalls++;
    return const Ok({});
  }

  @override
  Future<Result<JsonMap>> createRelationship(JsonMap body) async {
    totalCalls++;
    createCalls++;
    final failure = createFailure;
    if (failure != null) return Err(failure);
    final created = <String, Object?>{
      'id': 'ffffffff-ffff-ffff-ffff-ffffffffffff',
      'buyer_business_id': body['buyer_business_id'],
      'supplier_business_id': body['supplier_business_id'],
      'supplier_name': 'Acme Supply',
      'supplier_verified': true,
      'status': body['status'] ?? 'prospect',
      'note_count': 0,
      'created_at': '2026-12-31T00:00:00Z',
    };
    rels = [created, ...rels];
    return Ok(created);
  }

  @override
  Future<Result<JsonMap>> updateRelationshipStatus(
    String id,
    JsonMap body,
  ) async {
    totalCalls++;
    statusCalls++;
    rels = [
      for (final row in rels)
        if (row['id'] == id) {...row, 'status': body['status']} else row,
    ];
    return Ok(rels.firstWhere((row) => row['id'] == id));
  }

  @override
  Future<Result<JsonMap>> relationshipNotes(String id, {int offset = 0}) async {
    totalCalls++;
    notesGetCalls++;
    return Ok({
      'items': notes.skip(offset).toList(),
      'total': notes.length,
      'limit': 50,
      'offset': offset,
    });
  }

  @override
  Future<Result<JsonMap>> addRelationshipNote(String id, JsonMap body) async {
    totalCalls++;
    notePostCalls++;
    final note = <String, Object?>{
      'id': '99999999-9999-9999-9999-999999999999',
      'relationship_id': id,
      'body': body['body'],
      'created_at': '2026-12-31T00:00:00Z',
    };
    notes = [note, ...notes];
    rels = [
      for (final row in rels)
        if (row['id'] == id)
          {...row, 'note_count': (row['note_count'] as int) + 1}
        else
          row,
    ];
    return Ok(note);
  }

  @override
  Future<Result<JsonMap>> rfqs({String? status, String? side}) async {
    totalCalls++;
    return Ok(_list(const []));
  }

  @override
  Future<Result<JsonMap>> createRfq(JsonMap body) async {
    totalCalls++;
    return const Ok({});
  }

  @override
  Future<Result<JsonMap>> rfq(String id) async {
    totalCalls++;
    return const Ok({});
  }

  @override
  Future<Result<JsonMap>> rfqInvites(String id) async {
    totalCalls++;
    return Ok(_list(const []));
  }

  @override
  Future<Result<JsonMap>> inviteSupplier(String rfqId, JsonMap body) async {
    totalCalls++;
    return const Ok({});
  }

  @override
  Future<Result<JsonMap>> submitQuotation(String rfqId, JsonMap body) async {
    totalCalls++;
    return const Ok({});
  }

  @override
  Future<Result<JsonMap>> ownBusinesses() async {
    totalCalls++;
    return Ok(
      _list(const [
        {'id': _buyerId, 'name': 'My Business'},
      ]),
    );
  }

  @override
  Future<Result<JsonMap>> quotations({String? status, String? side}) async {
    totalCalls++;
    return Ok(_list(const []));
  }

  @override
  Future<Result<JsonMap>> contracts({String? status, String? side}) async {
    totalCalls++;
    return Ok(_list(const []));
  }

  @override
  Future<Result<JsonMap>> purchaseOrders({String? status, String? side}) async {
    totalCalls++;
    return Ok(_list(const []));
  }

  @override
  Future<Result<JsonMap>> createPurchaseOrder(JsonMap body) async =>
      const Ok({});

  @override
  Future<Result<JsonMap>> events() async {
    totalCalls++;
    return Ok(_list(const []));
  }

  @override
  Future<Result<JsonMap>> action(String path) async {
    totalCalls++;
    return const Ok({});
  }
}

Widget _harness(_FakeB2b repo, List<String> keys) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    b2bRepositoryProvider.overrideWithValue(repo),
    capabilitiesProvider.overrideWithValue(_caps(keys)),
  ],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: const Scaffold(body: B2bPage()),
  ),
);

Future<void> _openSuppliers(WidgetTester tester) async {
  final tab = find.text('Suppliers');
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

const _both = ['customer.b2b.view', 'customer.b2b.manage'];

void main() {
  group('endpoint contracts', () {
    test('POST create hits exact path with exact body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {'id': _relId, 'status': 'prospect'};
      final body = buildRelationshipPayload(
        buyerBusinessId: _buyerId,
        supplierBusinessId: _supplierId,
      ).body!;
      final result = await B2bDataSource(_api(adapter))
          .createRelationship(body);
      expect(result.isOk, isTrue);
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/customer/b2b/relationships',
      );
      expect(adapter.calls.single.$3, {
        'buyer_business_id': _buyerId,
        'supplier_business_id': _supplierId,
      });
    });

    test('POST status hits exact path with exact body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {'id': _relId, 'status': 'active'};
      await B2bDataSource(_api(adapter)).updateRelationshipStatus(
        _relId,
        buildRelationshipStatusPayload('active').body!,
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/customer/b2b/relationships/'
        '$_relId/status',
      );
      expect(adapter.calls.single.$3, {'status': 'active'});
    });

    test('GET notes hits exact path with limit/offset', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {'items': <Object?>[], 'total': 0};
      await B2bDataSource(_api(adapter)).relationshipNotes(_relId, offset: 50);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/customer/b2b/relationships/'
        '$_relId/notes?limit=50&offset=50',
      );
    });

    test('POST note hits exact path with exact body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {'id': _relId, 'body': 'hi'};
      await B2bDataSource(_api(adapter)).addRelationshipNote(
        _relId,
        buildRelationshipNotePayload('  hi  ').body!,
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/customer/b2b/relationships/'
        '$_relId/notes',
      );
      expect(adapter.calls.single.$3, {'body': 'hi'});
    });
  });

  group('payload builders mirror backend validation', () {
    test('create requires both businesses, distinct, known status', () {
      expect(
        buildRelationshipPayload(
          buyerBusinessId: null,
          supplierBusinessId: _supplierId,
        ).error,
        isNotNull,
      );
      expect(
        buildRelationshipPayload(
          buyerBusinessId: _buyerId,
          supplierBusinessId: _buyerId,
        ).error,
        'buyer and supplier must be different businesses',
      );
      expect(
        buildRelationshipPayload(
          buyerBusinessId: _buyerId,
          supplierBusinessId: _supplierId,
          status: 'bogus',
        ).error,
        isNotNull,
      );
      // Status omitted when null: server defaults to prospect.
      expect(
        buildRelationshipPayload(
          buyerBusinessId: _buyerId,
          supplierBusinessId: _supplierId,
        ).body,
        {'buyer_business_id': _buyerId, 'supplier_business_id': _supplierId},
      );
    });

    test('status builder accepts exactly the five statuses', () {
      for (final status in relationshipStatuses) {
        expect(buildRelationshipStatusPayload(status).body, {'status': status});
      }
      expect(buildRelationshipStatusPayload('bogus').error, isNotNull);
      expect(buildRelationshipStatusPayload(null).error, isNotNull);
    });

    test('note builder requires text, trims, caps at 4000', () {
      expect(buildRelationshipNotePayload('   ').error, 'body is required');
      expect(buildRelationshipNotePayload('x' * 4001).error, isNotNull);
      expect(buildRelationshipNotePayload('x' * 4000).body, {
        'body': 'x' * 4000,
      });
    });
  });

  group('permission gating', () {
    testWidgets('manage-without-view fetches nothing, shows lock', (
      tester,
    ) async {
      final repo = _FakeB2b();
      await tester.pumpWidget(_harness(repo, const ['customer.b2b.manage']));
      await tester.pumpAndSettle();
      expect(find.text('B2B commerce unavailable'), findsOneWidget);
      expect(repo.totalCalls, 0);
    });

    testWidgets('view-only reads notes but cannot mutate', (tester) async {
      final repo = _FakeB2b();
      await tester.pumpWidget(_harness(repo, const ['customer.b2b.view']));
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      expect(find.text('Acme Supply'), findsOneWidget);
      expect(find.byKey(const Key('b2b-rel-add')), findsNothing);
      expect(find.byKey(const Key('b2b-rel-status-$_relId')), findsNothing);
      await tester.tap(find.byKey(const Key('b2b-notes-$_relId')));
      await tester.pumpAndSettle();
      expect(repo.notesGetCalls, 1);
      expect(find.text('Called about lead times.'), findsOneWidget);
      expect(find.byKey(const Key('b2b-note-draft')), findsNothing);
      expect(find.byKey(const Key('b2b-note-add')), findsNothing);
      expect(repo.createCalls + repo.statusCalls + repo.notePostCalls, 0);
    });
  });

  group('lifecycle flows', () {
    testWidgets('create confirms naming both businesses, then refreshes', (
      tester,
    ) async {
      final repo = _FakeB2b()..rels = [];
      await tester.pumpWidget(_harness(repo, _both));
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      await tester.tap(find.byKey(const Key('b2b-rel-add')));
      await tester.pumpAndSettle();
      // Only verified suppliers are offered.
      await tester.tap(find.byKey(const Key('b2b-rel-supplier')));
      await tester.pumpAndSettle();
      expect(find.text('Unverified Co'), findsNothing);
      await tester.tap(find.text('Acme Supply').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-rel-create')));
      await tester.pumpAndSettle();
      expect(repo.createCalls, 0);
      expect(find.textContaining('"Acme Supply"'), findsWidgets);
      expect(find.textContaining('"My Business"'), findsOneWidget);
      await tester.tap(find.byKey(const Key('b2b-rel-create-confirm')));
      await tester.pumpAndSettle();
      expect(repo.createCalls, 1);
      expect(find.text('Acme Supply'), findsOneWidget);
      expect(find.textContaining('added'), findsOneWidget);
    });

    testWidgets('duplicate refusal stays verbatim in the dialog', (
      tester,
    ) async {
      final repo = _FakeB2b()
        ..createFailure = const ValidationFailure(
          'this supplier relationship already exists',
        );
      await tester.pumpWidget(_harness(repo, _both));
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      await tester.tap(find.byKey(const Key('b2b-rel-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-rel-supplier')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Acme Supply').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-rel-create')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-rel-create-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.text('this supplier relationship already exists'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('b2b-rel-create')), findsOneWidget);
    });

    testWidgets('status change confirms from/to and row updates', (
      tester,
    ) async {
      final repo = _FakeB2b();
      await tester.pumpWidget(_harness(repo, _both));
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      await tester.tap(find.byKey(const Key('b2b-rel-status-$_relId')));
      await tester.pumpAndSettle();
      expect(find.text('Current status: Prospect'), findsOneWidget);
      // Save disabled while unchanged.
      final save = tester.widget<FilledButton>(
        find.byKey(const Key('b2b-rel-status-save')),
      );
      expect(save.onPressed, isNull);
      await tester.tap(find.byKey(const Key('b2b-rel-new-status')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Active').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-rel-status-save')));
      await tester.pumpAndSettle();
      expect(repo.statusCalls, 0);
      expect(find.textContaining('from Prospect to Active'), findsOneWidget);
      await tester.tap(find.byKey(const Key('b2b-rel-status-confirm')));
      await tester.pumpAndSettle();
      expect(repo.statusCalls, 1);
      expect(find.textContaining('is now Active'), findsOneWidget);
    });

    testWidgets('note add confirms, prepends server note, count refreshes', (
      tester,
    ) async {
      final repo = _FakeB2b();
      await tester.pumpWidget(_harness(repo, _both));
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      await tester.tap(find.byKey(const Key('b2b-notes-$_relId')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('b2b-note-draft')),
        '  Prefers email orders.  ',
      );
      await tester.tap(find.byKey(const Key('b2b-note-add')));
      await tester.pumpAndSettle();
      expect(repo.notePostCalls, 0);
      expect(find.textContaining('"Acme Supply"'), findsOneWidget);
      await tester.tap(find.byKey(const Key('b2b-note-confirm')));
      await tester.pumpAndSettle();
      expect(repo.notePostCalls, 1);
      expect(find.text('Prefers email orders.'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Notes (2)'), findsOneWidget);
    });

    testWidgets('failed refresh after status change = stale + paused', (
      tester,
    ) async {
      final repo = _FakeB2b();
      await tester.pumpWidget(_harness(repo, _both));
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      repo.failNextRefresh = true;
      await tester.tap(find.byKey(const Key('b2b-rel-status-$_relId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-rel-new-status')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blocked').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-rel-status-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-rel-status-confirm')));
      await tester.pumpAndSettle();
      expect(repo.statusCalls, 1);
      expect(find.textContaining('may be stale'), findsOneWidget);
      final add = tester.widget<FilledButton>(
        find.byKey(const Key('b2b-rel-add')),
      );
      expect(add.onPressed, isNull);
      final status = tester.widget<OutlinedButton>(
        find.byKey(const Key('b2b-rel-status-$_relId')),
      );
      expect(status.onPressed, isNull);
      // Retry refresh recovers and unpauses.
      await tester.tap(find.byKey(const Key('b2b-rel-retry-refresh')));
      await tester.pumpAndSettle();
      expect(find.textContaining('may be stale'), findsNothing);
      final addAfter = tester.widget<FilledButton>(
        find.byKey(const Key('b2b-rel-add')),
      );
      expect(addAfter.onPressed, isNotNull);
    });
  });
}
