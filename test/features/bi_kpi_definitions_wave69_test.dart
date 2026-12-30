// Wave 69: KPI definitions list + dashboard detail (2 ops) —
// GET /kpis (kpi.view; ALL definitions incl. inactive, ordered
// by key, limit-bounded) and GET /bi/dashboards/{id} (kpi.view;
// fresh own/workspace-shared dashboard, fetched on tap only).
// Inactive KPIs leave the active-only values list, so the
// definitions section is where they stay visible and can be
// re-activated via the wave-68 PATCH. Widget tests prove
// permission gating with zero fetch, view-only sessions seeing
// no mutation controls, and honest error states.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_bi/data/datasources/bi_remote_datasource.dart';
import 'package:leadtend_app/features/crm_bi/data/repositories/bi_repository_impl.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';
import 'package:leadtend_app/features/crm_bi/domain/repositories/bi_repository.dart';
import 'package:leadtend_app/features/crm_bi/presentation/pages/bi_page.dart';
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

BiRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return BiRepositoryImpl(
    BiRemoteDataSource(ApiClient(cookieStore: SecureCookieStore(), dio: dio)),
  );
}

final class _FakeBiRepository extends Fake implements BiRepository {
  int definitionsCalls = 0;
  int dashboardCalls = 0;
  String definitionsMode = 'data'; // data | empty | error
  String dashboardMode = 'data'; // data | error
  final List<Map<String, Object?>> kpiUpdates = [];

  @override
  Future<Result<List<BiMetric>>> metrics() async => const Ok([
    BiMetric({
      'key': 'leads_created',
      'label': 'Leads created',
      'kind': 'period',
      'dimensions': ['day'],
    }),
    BiMetric({
      'key': 'leads_total',
      'label': 'Leads total',
      'kind': 'current',
      'dimensions': <String>[],
    }),
  ]);

  // Values are active-only server-side: churn_rate is absent here
  // precisely because it is inactive.
  @override
  Future<Result<List<KpiValue>>> kpiValues() async => const Ok([
    KpiValue({
      'definition': {
        'id': 'kpi-1',
        'key': 'win_rate',
        'name': 'Win rate',
        'unit': '%',
        'period_days': 30,
        'is_active': true,
        'formula': {'numerator': 'leads_created'},
      },
      'value': 20.0,
      'data_status': 'ok',
      'target_status': 'no_target',
      'sample_size': 50,
    }),
  ]);

  @override
  Future<Result<KpiDefinitionList>> kpiDefinitions() async {
    definitionsCalls++;
    return switch (definitionsMode) {
      'empty' => const Ok(KpiDefinitionList({'items': [], 'total': 0})),
      'error' => const Err(ServerFailure('definitions exploded')),
      _ => const Ok(
        KpiDefinitionList({
          'total': 2,
          'items': [
            {
              'id': 'kpi-2',
              'key': 'churn_rate',
              'name': 'Churn rate',
              'unit': '%',
              'direction': 'lower_better',
              'target_value': 5.0,
              'period_days': 30,
              'is_active': false,
              'formula': {
                'numerator': 'leads_created',
                'denominator': 'leads_total',
                'scale': 100.0,
              },
              'updated_at': '2026-12-20T00:00:00Z',
            },
            {
              'id': 'kpi-1',
              'key': 'win_rate',
              'name': 'Win rate',
              'unit': '%',
              'period_days': 30,
              'is_active': true,
              'formula': {'numerator': 'leads_created'},
            },
          ],
        }),
      ),
    };
  }

  @override
  Future<Result<List<KpiLibraryItem>>> library() async => const Ok([]);

  @override
  Future<Result<BiSeries>> series({
    required String metric,
    required int days,
  }) async => Ok(
    BiSeries({'metric': metric, 'window_days': days, 'total': 0, 'points': []}),
  );

  @override
  Future<Result<BiForecast>> forecast({
    required String metric,
    required int days,
    required int horizon,
  }) async =>
      Ok(BiForecast({'metric': metric, 'available': false, 'forecast': []}));

  @override
  Future<Result<List<BiDashboard>>> dashboards() async => const Ok([
    BiDashboard({
      'id': 'dash-1',
      'name': 'Sales overview',
      'visibility': 'workspace',
      'layout': {
        'metric_keys': ['leads_created'],
      },
      'filters': <String, Object?>{},
    }),
  ]);

  @override
  Future<Result<BiDashboard>> dashboard(String id) async {
    dashboardCalls++;
    if (dashboardMode == 'error') {
      return const Err(NotFoundFailure('dashboard not found'));
    }
    return const Ok(
      BiDashboard({
        'id': 'dash-1',
        'owner_user_id': 'user-9',
        'name': 'Sales overview',
        'visibility': 'workspace',
        'layout': {
          'metric_keys': ['leads_created', 'leads_total'],
          'columns': 2,
        },
        'filters': {'region': 'eu'},
        'created_at': '2026-12-01T09:00:00Z',
        'updated_at': '2026-12-30T09:00:00Z',
      }),
    );
  }

  @override
  Future<Result<KpiDefinition>> updateKpi(
    String id, {
    String? name,
    String? description,
    JsonMap? formula,
    String? unit,
    String? direction,
    double? targetValue,
    double? warningThreshold,
    int? periodDays,
    bool? isActive,
  }) async {
    kpiUpdates.add({'id': id, 'isActive': isActive, 'name': name});
    return Ok(KpiDefinition({'id': id, 'name': 'Churn rate'}));
  }

  @override
  Future<Result<UsageSummary>> usageSummary({required int days}) async =>
      Ok(UsageSummary({'scope': 'own', 'window_days': days}));
}

Widget _harness(_FakeBiRepository repo, List<String> perms) {
  final router = GoRouter(
    initialLocation: '/crm/bi',
    routes: [
      GoRoute(
        path: '/crm/bi',
        builder: (_, _) => const Scaffold(body: BiPage()),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      biRepositoryProvider.overrideWithValue(repo),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            for (final key in perms) GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void _big(WidgetTester tester) {
  tester.view.physicalSize = const Size(1280, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('payload contract', () {
    test('definitions GET is limit-bounded and keeps inactive', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'total': 2,
          'items': [
            {
              'id': 'kpi-2',
              'key': 'churn_rate',
              'name': 'Churn rate',
              'unit': '%',
              'direction': 'lower_better',
              'period_days': 30,
              'is_active': false,
              'formula': {'numerator': 'leads_created'},
              'created_at': '2026-12-01T00:00:00Z',
              'updated_at': '2026-12-20T00:00:00Z',
            },
            {
              'id': 'kpi-1',
              'key': 'win_rate',
              'name': 'Win rate',
              'unit': '%',
              'direction': 'higher_better',
              'period_days': 30,
              'is_active': true,
              'formula': {'numerator': 'leads_created'},
              'created_at': '2026-12-01T00:00:00Z',
              'updated_at': '2026-12-01T00:00:00Z',
            },
          ],
        };
      final result = await _repo(adapter).kpiDefinitions();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, contains('/api/v1/kpis?limit=200'));
      final list = result.valueOrNull!;
      expect(list.total, 2);
      expect(list.inactiveCount, 1);
      expect(list.items.first.isActive, isFalse);
    });

    test('dashboard GET hits the single-dashboard path', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'id': 'dash-1',
          'owner_user_id': 'user-9',
          'name': 'Sales overview',
          'visibility': 'workspace',
          'layout': {
            'metric_keys': ['leads_created'],
          },
          'filters': {'region': 'eu'},
          'created_at': '2026-12-01T09:00:00Z',
          'updated_at': '2026-12-30T09:00:00Z',
        };
      final result = await _repo(adapter).dashboard('dash-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, contains('/api/v1/bi/dashboards/dash-1'));
      final dash = result.valueOrNull!;
      expect(dash.ownerUserId, 'user-9');
      expect(dash.filters['region'], 'eu');
      expect(dash.createdAt, isNotNull);
    });
  });

  testWidgets('inactive KPI is visible and re-activatable (manage)', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.kpiView, Perm.kpiManage]));
    await tester.pumpAndSettle();
    expect(find.text('All KPI definitions'), findsOneWidget);
    expect(find.text('Churn rate'), findsOneWidget);
    expect(find.textContaining('Inactive · churn_rate'), findsOneWidget);
    expect(repo.definitionsCalls, 1);

    await tester.tap(find.byTooltip('Re-activate KPI'));
    await tester.pumpAndSettle();
    expect(repo.kpiUpdates.single, {
      'id': 'kpi-2',
      'isActive': true,
      'name': null,
    });
    // Refresh only after server confirmation: definitions refetched.
    expect(repo.definitionsCalls, greaterThan(1));
    expect(find.text('KPI re-activated.'), findsOneWidget);
  });

  testWidgets('view-only: inactive visible, no mutation controls', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.kpiView]));
    await tester.pumpAndSettle();
    expect(find.text('Churn rate'), findsOneWidget);
    expect(find.byTooltip('Re-activate KPI'), findsNothing);
    expect(find.byTooltip('Edit KPI definition'), findsNothing);
    expect(find.byTooltip('Delete KPI definition'), findsNothing);
    expect(repo.kpiUpdates, isEmpty);

    // Dashboard detail is a kpi.view read: allowed, fetched on tap.
    await tester.tap(find.text('Dashboards'));
    await tester.pumpAndSettle();
    expect(repo.dashboardCalls, 0);
    await tester.tap(find.byTooltip('View dashboard'));
    await tester.pumpAndSettle();
    expect(repo.dashboardCalls, 1);
    expect(find.textContaining('Owner: user-9'), findsOneWidget);
    expect(find.textContaining('Filters: region = eu'), findsOneWidget);
    expect(
      find.textContaining('Metrics: leads_created, leads_total'),
      findsOneWidget,
    );
    // No edit affordance for view-only, in dialog or list.
    expect(find.widgetWithText(FilledButton, 'Edit'), findsNothing);
    expect(find.byTooltip('Edit dashboard'), findsNothing);
  });

  testWidgets('manage: dashboard detail Edit opens prefilled editor', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.kpiView, Perm.kpiManage]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dashboards'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('View dashboard'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit dashboard'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Name'))
          .controller!
          .text,
      'Sales overview',
    );
  });

  testWidgets('without kpi.view (customer perms) nothing is fetched', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.customerKpisView]));
    await tester.pumpAndSettle();
    expect(find.text('KPIs'), findsNothing);
    expect(find.text('All KPI definitions'), findsNothing);
    expect(repo.definitionsCalls, 0);
    expect(repo.dashboardCalls, 0);
  });

  testWidgets('definitions empty/error and dashboard 404 are honest', (
    tester,
  ) async {
    _big(tester);
    final empty = _FakeBiRepository()..definitionsMode = 'empty';
    await tester.pumpWidget(_harness(empty, [Perm.kpiView]));
    await tester.pumpAndSettle();
    expect(find.text('No KPI definitions'), findsOneWidget);

    final broken = _FakeBiRepository()
      ..definitionsMode = 'error'
      ..dashboardMode = 'error';
    await tester.pumpWidget(_harness(broken, [Perm.kpiView]));
    await tester.pumpAndSettle();
    expect(find.textContaining('definitions exploded'), findsWidgets);
    await tester.tap(find.text('Dashboards'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('View dashboard'));
    await tester.pumpAndSettle();
    expect(find.textContaining('dashboard not found'), findsWidgets);
  });
}
