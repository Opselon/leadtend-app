//: booking host feed-token rotation (POST
// /bookings/hosts/{id}/feed-token, bookings.manage +
// platform-admin, no step-up) + B2B relationship qualify
// (POST /customer/b2b/relationships/{id}/qualify,
// customer.b2b.manage, no step-up) — endpoint contracts,
// permission gating with zero fetch without the view key
// (manage-only included), confirm-before-rotate, show-once
// credential handling (never persisted, dropped on close),
// verbatim refusals, server breakdown rendering. Fixtures
// mirror the documented DTO shapes only.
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
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/repositories/operations_repository.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/bookings_catalog_section.dart';
import 'package:material_ui/material_ui.dart' hide Page;

const _hostId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _relId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
const _feedUrl =
    'https://leadtend.tech/api/v1/public/booking/hosts/'
    'jane/calendar.ics?token=test-fixture-token';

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

final class _FakeOperations extends Fake implements OperationsRepository {
  @override
  Future<Result<ObservabilitySummary>> observabilitySummary() =>
      throw UnimplementedError();

  int rotateCalls = 0;
  String? rotatedHostId;
  Failure? rotateFailure;

  @override
  Future<Result<BookingFeedToken>> rotateBookingHostFeedToken(
    String hostId,
  ) async {
    rotateCalls++;
    rotatedHostId = hostId;
    final failure = rotateFailure;
    if (failure != null) return Err(failure);
    return const Ok(BookingFeedToken(hostId: _hostId, feedUrl: _feedUrl));
  }
}

class _Fetches {
  int stats = 0;
  int hosts = 0;
  int eventTypes = 0;
}

const _host = BookingHost(
  id: _hostId,
  slug: 'jane',
  displayName: 'Jane Host',
  timezone: 'Europe/Berlin',
  workingHours: 'mon-fri:09:00-17:00',
  enabled: true,
  sortOrder: 0,
  syncProvider: 'none',
  syncStatus: 'not_configured',
  busyBlockCount: 0,
  feedConfigured: true,
);

Widget _catalogHarness(
  _FakeOperations repo,
  List<String> keys,
  _Fetches fetches,
) => ProviderScope(
  retry: noProviderRetry,
  overrides: [
    operationsRepositoryProvider.overrideWithValue(repo),
    capabilitiesProvider.overrideWithValue(_caps(keys)),
    bookingStatsProvider.overrideWith((ref) async {
      fetches.stats++;
      return const BookingStats(
        byStatus: [],
        completed: 0,
        noShow: 0,
        waitlistWaiting: 0,
        waitlistOffered: 0,
        waitlistConverted: 0,
        remindersScheduled: 0,
        remindersSent: 0,
        remindersFailed: 0,
        hosts: 1,
        eventTypes: 0,
      );
    }),
    bookingHostsProvider.overrideWith((ref) async {
      fetches.hosts++;
      return const [_host];
    }),
    bookingEventTypesProvider.overrideWith((ref) async {
      fetches.eventTypes++;
      return const <BookingEventType>[];
    }),
  ],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: BookingCatalogSection(
          canManage: keys.contains('bookings.manage'),
        ),
      ),
    ),
  ),
);

final class _FakeB2b implements B2bRepository {
  int totalCalls = 0;
  int qualifyCalls = 0;
  Failure? qualifyFailure;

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
    return Ok(_list(const []));
  }

  @override
  Future<Result<JsonMap>> directoryEntry(String businessId) async {
    totalCalls++;
    return const Ok({});
  }

  @override
  Future<Result<JsonMap>> relationships({String? status}) async {
    totalCalls++;
    return Ok(
      _list(const [
        {
          'id': _relId,
          'supplier_name': 'Acme Supply',
          'supplier_verified': true,
          'status': 'prospect',
          'note_count': 0,
          'created_at': '2026-12-01T00:00:00Z',
        },
      ]),
    );
  }

  @override
  Future<Result<JsonMap>> qualifyRelationship(String id) async {
    totalCalls++;
    qualifyCalls++;
    final failure = qualifyFailure;
    if (failure != null) return Err(failure);
    return const Ok({
      'id': _relId,
      'supplier_name': 'Acme Supply',
      'supplier_verified': true,
      'status': 'qualified',
      'qualification_score': 80,
      'qualified_at': '2026-12-31T00:00:00Z',
      'note_count': 0,
      'created_at': '2026-12-01T00:00:00Z',
      'score_breakdown': {
        'formula':
            'verified 30 + complete public profile 20 + approved '
            'document 20 + team 10 + fulfilled POs 10 each (max 20)',
        'factors': [
          {'factor': 'verified_business', 'points': 30, 'max_points': 30},
          {'factor': 'complete_public_profile', 'points': 20, 'max_points': 20},
          {
            'factor': 'approved_registration_document',
            'points': 20,
            'max_points': 20,
          },
          {'factor': 'team_of_two_or_more', 'points': 10, 'max_points': 10},
          {
            'factor': 'fulfilled_purchase_orders',
            'points': 0,
            'max_points': 20,
          },
        ],
      },
    });
  }

  @override
  Future<Result<JsonMap>> createRelationship(JsonMap body) async =>
      const Ok({});

  @override
  Future<Result<JsonMap>> updateRelationshipStatus(
    String id,
    JsonMap body,
  ) async => const Ok({});

  @override
  Future<Result<JsonMap>> relationshipNotes(
    String id, {
    int offset = 0,
  }) async => const Ok({'items': [], 'total': 0, 'limit': 50, 'offset': 0});

  @override
  Future<Result<JsonMap>> addRelationshipNote(String id, JsonMap body) async =>
      const Ok({});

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
    return Ok(_list(const []));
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

Widget _b2bHarness(_FakeB2b repo, List<String> keys) => ProviderScope(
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

void main() {
  group('endpoint contracts', () {
    test('POST feed-token hits the exact path with no body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {'host_id': _hostId, 'feed_url': _feedUrl};
      final result = await OperationsRemoteDataSource(_api(adapter))
          .rotateBookingHostFeedToken(_hostId);
      expect(result.isOk, isTrue);
      expect(adapter.calls, hasLength(1));
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/bookings/hosts/$_hostId/feed-token',
      );
    });

    test('POST qualify hits the exact path with no body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {'id': _relId, 'status': 'qualified'};
      final result = await B2bDataSource(_api(adapter))
          .qualifyRelationship(_relId);
      expect(result.isOk, isTrue);
      expect(adapter.calls, hasLength(1));
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/customer/b2b/relationships/'
        '$_relId/qualify',
      );
    });
  });

  group('booking feed token', () {
    testWidgets('manage-without-view fetches nothing and shows lock', (
      tester,
    ) async {
      final repo = _FakeOperations();
      final fetches = _Fetches();
      await tester.pumpWidget(
        _catalogHarness(repo, const ['bookings.manage'], fetches),
      );
      await tester.pumpAndSettle();
      expect(find.text('Booking catalog unavailable'), findsOneWidget);
      expect(fetches.stats + fetches.hosts + fetches.eventTypes, 0);
      expect(repo.rotateCalls, 0);
    });

    testWidgets('view-only sees the host but cannot rotate', (tester) async {
      final repo = _FakeOperations();
      await tester.pumpWidget(
        _catalogHarness(repo, const ['bookings.view'], _Fetches()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Jane Host'), findsOneWidget);
      expect(find.textContaining('Feed token: active'), findsOneWidget);
      expect(find.byKey(const Key('host-feed-token-$_hostId')), findsNothing);
      expect(repo.rotateCalls, 0);
    });

    testWidgets(
      'rotate confirms, shows URL once, copy is explicit, close drops it',
      (tester) async {
        final repo = _FakeOperations();
        String? clipboard;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboard = (call.arguments as Map)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tester.pumpWidget(
          _catalogHarness(repo, const [
            'bookings.view',
            'bookings.manage',
          ], _Fetches()),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('host-feed-token-$_hostId')),
        );
        await tester.tap(find.byKey(const Key('host-feed-token-$_hostId')));
        await tester.pumpAndSettle();
        // Confirm first: nothing rotated yet, old URL death disclosed.
        expect(repo.rotateCalls, 0);
        expect(
          find.textContaining('stops working immediately'),
          findsOneWidget,
        );
        await tester.tap(find.text('Rotate token'));
        await tester.pumpAndSettle();
        expect(repo.rotateCalls, 1);
        expect(repo.rotatedHostId, _hostId);
        // Shown once; not copied until the explicit tap.
        expect(find.byKey(const Key('feed-token-url')), findsOneWidget);
        expect(find.textContaining('test-fixture-token'), findsOneWidget);
        expect(clipboard, isNull);
        await tester.tap(find.byKey(const Key('feed-token-copy')));
        await tester.pumpAndSettle();
        expect(clipboard, _feedUrl);
        await tester.tap(find.byKey(const Key('feed-token-done')));
        await tester.pumpAndSettle();
        // Dropped: the credential is nowhere in the tree after close.
        expect(find.textContaining('test-fixture-token'), findsNothing);
        expect(find.byKey(const Key('feed-token-url')), findsNothing);
      },
    );

    testWidgets('cancel at confirm rotates nothing', (tester) async {
      final repo = _FakeOperations();
      await tester.pumpWidget(
        _catalogHarness(repo, const [
          'bookings.view',
          'bookings.manage',
        ], _Fetches()),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('host-feed-token-$_hostId')),
      );
      await tester.tap(find.byKey(const Key('host-feed-token-$_hostId')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.rotateCalls, 0);
      expect(find.byKey(const Key('feed-token-url')), findsNothing);
    });

    testWidgets('server refusal stays verbatim, no URL shown', (tester) async {
      final repo = _FakeOperations()
        ..rotateFailure = const ForbiddenFailure(
          'Platform admin access is required',
        );
      await tester.pumpWidget(
        _catalogHarness(repo, const [
          'bookings.view',
          'bookings.manage',
        ], _Fetches()),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('host-feed-token-$_hostId')),
      );
      await tester.tap(find.byKey(const Key('host-feed-token-$_hostId')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rotate token'));
      await tester.pumpAndSettle();
      expect(find.text('Platform admin access is required'), findsOneWidget);
      expect(find.byKey(const Key('feed-token-url')), findsNothing);
    });
  });

  group('b2b relationship qualify', () {
    testWidgets('manage-without-view fetches nothing and shows lock', (
      tester,
    ) async {
      final repo = _FakeB2b();
      await tester.pumpWidget(_b2bHarness(repo, const ['customer.b2b.manage']));
      await tester.pumpAndSettle();
      expect(find.text('B2B commerce unavailable'), findsOneWidget);
      expect(repo.totalCalls, 0);
    });

    testWidgets('view-only sees supplier but cannot qualify', (tester) async {
      final repo = _FakeB2b();
      await tester.pumpWidget(_b2bHarness(repo, const ['customer.b2b.view']));
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      expect(find.text('Acme Supply'), findsOneWidget);
      expect(find.byKey(const Key('b2b-qualify-$_relId')), findsNothing);
      expect(repo.qualifyCalls, 0);
    });

    testWidgets('qualify confirms, shows server breakdown, row updates', (
      tester,
    ) async {
      final repo = _FakeB2b();
      await tester.pumpWidget(
        _b2bHarness(repo, const ['customer.b2b.view', 'customer.b2b.manage']),
      );
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      await tester.tap(find.byKey(const Key('b2b-qualify-$_relId')));
      await tester.pumpAndSettle();
      expect(repo.qualifyCalls, 0);
      expect(find.textContaining('stored facts only'), findsOneWidget);
      await tester.tap(find.byKey(const Key('b2b-qualify-confirm')));
      await tester.pumpAndSettle();
      expect(repo.qualifyCalls, 1);
      expect(find.byKey(const Key('b2b-qualify-score')), findsOneWidget);
      expect(find.textContaining('Score 80/100'), findsOneWidget);
      expect(find.textContaining('Verified business: 30/30'), findsOneWidget);
      expect(
        find.textContaining('Fulfilled purchase orders: 0/20'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('b2b-qualify-done')));
      await tester.pumpAndSettle();
      // Row replaced from the server response only.
      expect(find.textContaining('Qualification 80/100'), findsOneWidget);
      expect(find.text('Re-qualify supplier'), findsOneWidget);
    });

    testWidgets('server refusal stays verbatim in the dialog', (tester) async {
      final repo = _FakeB2b()
        ..qualifyFailure = const ForbiddenFailure(
          'A write role on the buyer business is required',
        );
      await tester.pumpWidget(
        _b2bHarness(repo, const ['customer.b2b.view', 'customer.b2b.manage']),
      );
      await tester.pumpAndSettle();
      await _openSuppliers(tester);
      await tester.tap(find.byKey(const Key('b2b-qualify-$_relId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('b2b-qualify-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.text('A write role on the buyer business is required'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('b2b-qualify-score')), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Qualification 80/100'), findsNothing);
    });
  });
}
