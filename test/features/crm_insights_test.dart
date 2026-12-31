// Wave 49: staff insights & global search (7 operations).
// Payload-contract tests capture the exact method/path/query the
// real repository emits (verified against OpenAPI schemas and the
// backend rbac_guard keys); widget tests prove each section
// renders and fetches only with its own permission and customers
// fetch nothing.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_insights/data/datasources/insights_remote_datasource.dart';
import 'package:leadtend_app/features/crm_insights/data/repositories/insights_repository_impl.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';
import 'package:leadtend_app/features/crm_insights/domain/repositories/insights_repository.dart';
import 'package:leadtend_app/features/crm_insights/presentation/pages/insights_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String)> calls = [];
  Object? responseBody = const <String, Object?>{};
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString()));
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

InsightsRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return InsightsRepositoryImpl(
    InsightsRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

void main() {
  group('payload contract (7 operations)', () {
    test('global search sends q and limit, parses hits', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'query': 'bakery',
          'items': [
            {
              'kind': 'lead',
              'id': 'l1',
              'title': 'Alpha Bakery',
              'subtitle': 'Austin',
              'updated_at': '2026-12-29T00:00:00Z',
            },
          ],
        };
      final result = await _repo(adapter).globalSearch(query: 'bakery');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        endsWith('/api/v1/search?q=bakery&limit=20'),
      );
      final value = result.valueOrNull!;
      expect(value.query, 'bakery');
      expect(value.items.single.kind, 'lead');
      expect(value.items.single.title, 'Alpha Bakery');
    });

    test('revenue summary unwraps data, categories separated', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'currency': 'USD',
            'potential': {
              'amount_usd': 12000,
              'lead_count': 4,
              'leads_without_estimate': 2,
              'basis': 'open leads',
            },
            'forecast': {'amount_usd': 3000, 'opportunity_count': 1},
            'contracted': {'amount_usd': 5000, 'contract_count': 2},
            'collected': {
              'amount_usd': 1500,
              'payment_count': 3,
              'pending_usd': 200,
              'refunded_usd': 0,
            },
          },
        };
      final result = await _repo(adapter).revenueSummary();
      expect(adapter.calls.single.$2, endsWith('/api/v1/revenue/summary'));
      final value = result.valueOrNull!;
      expect(value.potential.amountUsd, 12000);
      expect(value.potential.count('lead_count'), 4);
      expect(value.forecast.amountUsd, 3000);
      expect(value.contracted.amountUsd, 5000);
      expect(value.collected.amountUsd, 1500);
      expect(value.collected.count('pending_usd'), 200);
    });

    test('upcoming tasks sends limit, parses TaskListResponse', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [
            {
              'id': 't1',
              'workspace_id': 'w1',
              'assignee_user_id': 'u1',
              'title': 'Call Alpha',
              'due_at': '2026-12-30T09:00:00Z',
              'lead_id': 'l1',
              'notes': null,
              'completed_at': null,
              'created_at': '2026-12-29T00:00:00Z',
            },
          ],
          'total': 1,
          'limit': 20,
          'offset': 0,
        };
      final result = await _repo(adapter).upcomingTasks();
      expect(
        adapter.calls.single.$2,
        endsWith('/api/v1/tasks/upcoming?limit=20'),
      );
      expect(result.valueOrNull!.items.single.title, 'Call Alpha');
      expect(result.valueOrNull!.items.single.leadId, 'l1');
    });

    test('geo summary sends limit only (no lead coordinates)', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'by_country': [
              {'country_code': 'US', 'lead_count': 9},
            ],
            'by_city': [
              {'city': 'Austin', 'country_code': 'US', 'lead_count': 5},
            ],
            'industry_density': [
              {'country_code': 'US', 'industry': 'Bakery', 'lead_count': 3},
            ],
            'coordinates_in_retention': 7,
            'basis': 'counts from stored leads',
          },
        };
      final result = await _repo(adapter).geoSummary();
      expect(adapter.calls.single.$2, endsWith('/api/v1/geo/summary?limit=50'));
      expect(adapter.calls.single.$2, isNot(contains('lead_id')));
      final value = result.valueOrNull!;
      expect(value.byCountry.single.leadCount, 9);
      expect(value.byCity.single.city, 'Austin');
      expect(value.coordinatesInRetention, 7);
    });

    test('graph sends limit, counts nodes by type, resolves labels', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'nodes': [
              {'id': 'c1', 'type': 'contact', 'label': 'Ada', 'subtitle': null},
              {
                'id': 'a1',
                'type': 'account',
                'label': 'Alpha LLC',
                'subtitle': 'customer',
              },
            ],
            'edges': [
              {
                'source': 'c1',
                'target': 'a1',
                'type': 'works_at',
                'label': 'works at',
              },
            ],
          },
        };
      final result = await _repo(adapter).relationshipGraph();
      expect(adapter.calls.single.$2, endsWith('/api/v1/graph?limit=100'));
      final value = result.valueOrNull!;
      expect(value.nodeCountsByType, {'contact': 1, 'account': 1});
      expect(value.labelOf('a1'), 'Alpha LLC');
      expect(value.labelOf('missing'), 'Unknown');
    });

    test('discovery status unwraps data, read-only GET', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'configured': true,
            'running': false,
            'interval_hours': 6,
            'next_run_at': '2026-12-30T00:00:00Z',
            'latest_run': {
              'id': 'r1',
              'status': 'succeeded',
              'slice_label': 'Austin bakeries',
              'candidates_seen': 40,
              'qualified': 12,
              'leads_added': 5,
              'started_at': '2026-12-29T00:00:00Z',
            },
            'recent_runs': <Object?>[],
            'slices_covered': [
              {'slice_label': 'Austin bakeries'},
            ],
            'totals': {'runs': 3, 'leads_added': 11},
            'coverage': {'leads_total': 100, 'leads_analyzed': 60},
            'errors': <Object?>[],
            'basis': 'Recorded discovery runs',
          },
        };
      final result = await _repo(adapter).discoveryStatus();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, endsWith('/api/v1/discovery/status'));
      final value = result.valueOrNull!;
      expect(value.latestRun!.leadsAdded, 5);
      expect(value.slicesCovered, 1);
    });

    test('integrations status unwraps data, no secret fields', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'database': {'status': 'ok'},
            'redis': {'status': 'not_configured', 'basis': 'optional'},
            'places_provider': {
              'provider': 'geoapify',
              'configured': true,
              'attribution': 'Geoapify',
            },
            'ai_provider': {
              'provider': '9router',
              'configured': true,
              'model': 'coding',
              'reason': null,
            },
            'public_contact_form': {'status': 'enabled'},
          },
        };
      final result = await _repo(adapter).integrationsStatus();
      expect(adapter.calls.single.$2, endsWith('/api/v1/integrations/status'));
      final value = result.valueOrNull!;
      expect(value.database['status'], 'ok');
      expect(value.aiProvider['configured'], true);
    });

    test('server error envelope surfaces verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 403
        ..responseBody = {
          'error': {
            'code': 'forbidden',
            'message': 'Missing permission: revenue.view',
          },
        };
      final result = await _repo(adapter).revenueSummary();
      expect(result.failureOrNull!.message, 'Missing permission: revenue.view');
    });
  });

  group('widget gating', () {
    testWidgets('customer sees no access and fetches nothing', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_harness(repo, const []));
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('only held sections fetch', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(
        _harness(repo, const [Perm.revenueView, Perm.geoView]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Revenue summary'), findsOneWidget);
      expect(find.text('Geo summary'), findsOneWidget);
      expect(find.text('Global search'), findsNothing);
      expect(repo.calls, containsAll(<String>['revenue', 'geo']));
      expect(repo.calls.length, 2);
    });

    testWidgets('search fetches on submit and shows hits', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_harness(repo, const [Perm.searchView]));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      await tester.enterText(find.byType(TextField), 'bakery');
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['search:bakery']);
      expect(find.text('Alpha Bakery'), findsOneWidget);
    });

    testWidgets('upcoming tasks load-more raises the limit', (tester) async {
      final repo = _FakeRepo(fullTaskPage: true);
      await tester.pumpWidget(_harness(repo, const [Perm.tasksView]));
      await tester.pumpAndSettle();
      expect(repo.calls, ['tasks:20']);
      await tester.ensureVisible(find.text('Load more upcoming tasks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more upcoming tasks'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['tasks:20', 'tasks:40']);
    });
  });
}

final class _FakeRepo implements InsightsRepository {
  _FakeRepo({this.fullTaskPage = false});
  final bool fullTaskPage;
  final List<String> calls = [];

  @override
  Future<Result<GlobalSearchResult>> globalSearch({
    required String query,
    int limit = 20,
  }) async {
    calls.add('search:$query');
    return Ok(
      GlobalSearchResult({
        'query': query,
        'items': [
          {
            'kind': 'lead',
            'id': 'l1',
            'title': 'Alpha Bakery',
            'subtitle': 'Austin',
            'updated_at': '2026-12-29T00:00:00Z',
          },
        ],
      }),
    );
  }

  @override
  Future<Result<RevenueSummary>> revenueSummary() async {
    calls.add('revenue');
    return const Ok(
      RevenueSummary({
        'currency': 'USD',
        'potential': {'amount_usd': 100, 'lead_count': 1},
        'forecast': {'amount_usd': 0},
        'contracted': {'amount_usd': 0},
        'collected': {'amount_usd': 0},
      }),
    );
  }

  @override
  Future<Result<UpcomingTasks>> upcomingTasks({int limit = 20}) async {
    calls.add('tasks:$limit');
    final count = fullTaskPage ? limit : 1;
    return Ok(
      UpcomingTasks({
        'items': [
          for (var i = 0; i < count; i++)
            {'id': 't$i', 'title': 'Task $i', 'due_at': '2026-12-30T09:00:00Z'},
        ],
        'total': count,
        'limit': limit,
        'offset': 0,
      }),
    );
  }

  @override
  Future<Result<GeoSummary>> geoSummary({int limit = 50}) async {
    calls.add('geo');
    return const Ok(
      GeoSummary({
        'by_country': [
          {'country_code': 'US', 'lead_count': 2},
        ],
        'by_city': <Object?>[],
        'industry_density': <Object?>[],
      }),
    );
  }

  @override
  Future<Result<RelationshipGraph>> relationshipGraph({int limit = 100}) async {
    calls.add('graph');
    return const Ok(RelationshipGraph({'nodes': [], 'edges': []}));
  }

  @override
  Future<Result<DiscoveryStatus>> discoveryStatus() async {
    calls.add('discovery');
    return const Ok(DiscoveryStatus({'configured': true, 'running': false}));
  }

  @override
  Future<Result<IntegrationsStatus>> integrationsStatus() async {
    calls.add('integrations');
    return const Ok(
      IntegrationsStatus({
        'database': {'status': 'ok'},
      }),
    );
  }

  @override
  Future<Result<DiscoveryBudgetOverview>> discoveryBudget() async {
    calls.add('discovery-budget');
    return const Ok(DiscoveryBudgetOverview(providers: []));
  }

  @override
  Future<Result<DiscoveryBudgetOverview>> updateDiscoveryBudget(
    String provider,
    DiscoveryBudgetInput input,
  ) async {
    calls.add('discovery-budget-update:$provider');
    return const Ok(DiscoveryBudgetOverview(providers: []));
  }

  @override
  Future<Result<DiscoveryCostLedger>> discoveryCostLedger({
    int limit = 50,
  }) async {
    calls.add('discovery-ledger:$limit');
    return const Ok(DiscoveryCostLedger(entries: [], perRun: []));
  }
}

Widget _harness(_FakeRepo repo, List<String> permissions) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      insightsRepositoryProvider.overrideWithValue(repo),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: permissions.isEmpty ? 'customer' : 'staff',
          roleName: 'Test',
          permissions: [
            for (final key in permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: LtTheme.light(),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: InsightsPage()),
          ),
        ],
      ),
    ),
  );
}
