// Wave 68: BI/KPI editing + KPI history (4 ops) —
// PATCH /bi/dashboards/{id}, PATCH /bi/reports/{id},
// PATCH /kpis/{id} (all kpi.manage, COALESCE semantics: only
// changed fields sent; report schedule clearable via empty
// string) and GET /kpis/{id}/history (kpi.view, real snapshots
// only, fetched on expand). Payload-contract tests capture exact
// method/path/body; widget tests prove permission gating with
// zero fetch, view-only sessions seeing no mutation controls,
// edit dialogs prefilled from current values, and honest
// history empty/error states.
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
  int historyCalls = 0;
  String historyMode = 'data'; // data | empty | error
  final List<Map<String, Object?>> dashboardUpdates = [];
  final List<Map<String, Object?>> reportUpdates = [];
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

  @override
  Future<Result<List<KpiValue>>> kpiValues() async => const Ok([
    KpiValue({
      'definition': {
        'id': 'kpi-1',
        'key': 'win_rate',
        'name': 'Win rate',
        'description': 'Won share',
        'unit': '%',
        'direction': 'higher_better',
        'target_value': 25.0,
        'warning_threshold': 15.0,
        'period_days': 30,
        'is_active': true,
        'formula': {
          'numerator': 'leads_created',
          'denominator': 'leads_total',
          'scale': 100.0,
        },
      },
      'value': 20.0,
      'data_status': 'ok',
      'target_status': 'warning',
      'sample_size': 50,
    }),
  ]);

  @override
  Future<Result<KpiDefinitionList>> kpiDefinitions() async => const Ok(
    KpiDefinitionList({
      'total': 1,
      'items': [
        {
          'id': 'kpi-1',
          'key': 'win_rate',
          'name': 'Win rate',
          'unit': '%',
          'period_days': 30,
          'is_active': true,
          'formula': {
            'numerator': 'leads_created',
            'denominator': 'leads_total',
            'scale': 100.0,
          },
        },
      ],
    }),
  );

  @override
  Future<Result<BiDashboard>> dashboard(String id) async => const Ok(
    BiDashboard({
      'id': 'dash-1',
      'name': 'Sales overview',
      'visibility': 'workspace',
      'layout': {
        'metric_keys': ['leads_created'],
        'columns': 2,
      },
      'filters': {'region': 'eu'},
    }),
  );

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
        'columns': 2,
      },
      'filters': {'region': 'eu'},
    }),
  ]);

  @override
  Future<Result<List<BiReport>>> reports() async => const Ok([
    BiReport({
      'id': 'rep-1',
      'name': 'Weekly leads',
      'metric_keys': ['leads_created'],
      'period_days': 7,
      'format': 'xlsx',
      'schedule_cron': '0 6 * * 1',
      'visibility': 'private',
      'is_active': true,
    }),
  ]);

  @override
  Future<Result<BiDashboard>> updateDashboard(
    String id, {
    String? name,
    String? visibility,
    JsonMap? layout,
  }) async {
    dashboardUpdates.add({
      'id': id,
      'name': name,
      'visibility': visibility,
      'layout': layout,
    });
    return const Ok(BiDashboard({'id': 'dash-1', 'name': 'Sales overview'}));
  }

  @override
  Future<Result<BiReport>> updateReport(
    String id, {
    String? name,
    List<String>? metricKeys,
    int? periodDays,
    String? format,
    String? scheduleCron,
    bool clearSchedule = false,
    String? visibility,
    bool? isActive,
  }) async {
    reportUpdates.add({
      'id': id,
      'name': name,
      'metricKeys': metricKeys,
      'periodDays': periodDays,
      'format': format,
      'scheduleCron': scheduleCron,
      'clearSchedule': clearSchedule,
      'visibility': visibility,
      'isActive': isActive,
    });
    return const Ok(BiReport({'id': 'rep-1', 'name': 'Weekly leads'}));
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
    kpiUpdates.add({
      'id': id,
      'name': name,
      'description': description,
      'formula': formula,
      'unit': unit,
      'direction': direction,
      'targetValue': targetValue,
      'warningThreshold': warningThreshold,
      'periodDays': periodDays,
      'isActive': isActive,
    });
    return const Ok(KpiDefinition({'id': 'kpi-1', 'name': 'Win rate'}));
  }

  @override
  Future<Result<KpiHistory>> kpiHistory(String id) async {
    historyCalls++;
    return switch (historyMode) {
      'empty' => const Ok(
        KpiHistory({'definition_id': 'kpi-1', 'items': [], 'total': 0}),
      ),
      'error' => const Err(ServerFailure('history exploded')),
      _ => const Ok(
        KpiHistory({
          'definition_id': 'kpi-1',
          'total': 2,
          'items': [
            {
              'id': 'snap-2',
              'period_start': '2026-12-01T00:00:00Z',
              'period_end': '2026-12-31T00:00:00Z',
              'value': 20.0,
              'sample_size': 50,
              'data_status': 'ok',
              'computed_at': '2026-12-31T01:00:00Z',
            },
            {
              'id': 'snap-1',
              'period_start': '2026-11-01T00:00:00Z',
              'period_end': '2026-11-30T00:00:00Z',
              'value': null,
              'sample_size': 0,
              'data_status': 'missing',
              'computed_at': '2026-11-30T01:00:00Z',
            },
          ],
        }),
      ),
    };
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
  tester.view.physicalSize = const Size(1280, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('payload contract (COALESCE: only changed fields)', () {
    test('dashboard PATCH sends only the changed name', () async {
      final adapter = _CaptureAdapter();
      await _repo(adapter).updateDashboard('dash-1', name: 'Renamed');
      final (method, uri, body) = adapter.calls.single;
      expect(method, 'PATCH');
      expect(uri, contains('/api/v1/bi/dashboards/dash-1'));
      expect(body, {'name': 'Renamed'});
    });

    test('report PATCH clear-schedule sends explicit empty string', () async {
      final adapter = _CaptureAdapter();
      await _repo(adapter).updateReport('rep-1', clearSchedule: true);
      expect(adapter.calls.single.$1, 'PATCH');
      expect(adapter.calls.single.$2, contains('/api/v1/bi/reports/rep-1'));
      expect(adapter.calls.single.$3, {'schedule_cron': ''});

      final adapter2 = _CaptureAdapter();
      await _repo(adapter2).updateReport('rep-1', isActive: false);
      expect(adapter2.calls.single.$3, {'is_active': false});
    });

    test('kpi PATCH formula replace can drop the denominator', () async {
      final adapter = _CaptureAdapter();
      await _repo(adapter).updateKpi(
        'kpi-1',
        formula: {'numerator': 'leads_created', 'scale': 1.0},
      );
      expect(adapter.calls.single.$1, 'PATCH');
      expect(adapter.calls.single.$2, contains('/api/v1/kpis/kpi-1'));
      final body = adapter.calls.single.$3! as Map<String, Object?>;
      expect(body.keys, ['formula']);
      final formula = body['formula']! as Map<String, Object?>;
      expect(formula.containsKey('denominator'), isFalse);
    });

    test('history GET hits the history path with a bounded limit', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'definition_id': 'kpi-1',
          'items': [
            {
              'id': 'snap-1',
              'period_start': '2026-12-01T00:00:00Z',
              'period_end': '2026-12-31T00:00:00Z',
              'value': null,
              'sample_size': 0,
              'data_status': 'missing',
              'computed_at': '2026-12-31T01:00:00Z',
            },
          ],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final result = await _repo(adapter).kpiHistory('kpi-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        contains('/api/v1/kpis/kpi-1/history?limit=50'),
      );
      final history = result.valueOrNull!;
      expect(history.total, 1);
      expect(history.items.single.value, isNull);
      expect(history.items.single.isMissing, isTrue);
    });
  });

  testWidgets('view-only: no mutation controls, history on expand only', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.kpiView]));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit KPI'), findsNothing);
    expect(find.byTooltip('Delete KPI'), findsNothing);
    expect(find.text('Create KPI'), findsNothing);
    expect(repo.historyCalls, 0);

    await tester.tap(find.byTooltip('KPI history'));
    await tester.pumpAndSettle();
    expect(repo.historyCalls, 1);
    expect(find.textContaining('Snapshot history'), findsOneWidget);
    expect(find.text('20 %'), findsWidgets);
    // Missing snapshot renders unavailable, never zero.
    expect(find.text('Unavailable'), findsWidgets);

    await tester.tap(find.text('Dashboards'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit dashboard'), findsNothing);
    expect(find.byTooltip('Delete dashboard'), findsNothing);
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit report'), findsNothing);
    expect(find.byTooltip('Delete report'), findsNothing);
    expect(repo.dashboardUpdates, isEmpty);
    expect(repo.reportUpdates, isEmpty);
    expect(repo.kpiUpdates, isEmpty);
  });

  testWidgets('without kpi.view nothing BI is fetched or shown', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.usageView]));
    await tester.pumpAndSettle();
    expect(find.text('KPIs'), findsNothing);
    expect(find.byTooltip('KPI history'), findsNothing);
    expect(repo.historyCalls, 0);
  });

  testWidgets('history empty and error states are honest', (tester) async {
    _big(tester);
    final repo = _FakeBiRepository()..historyMode = 'empty';
    await tester.pumpWidget(_harness(repo, [Perm.kpiView]));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('KPI history'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No snapshots yet'), findsOneWidget);

    final repo2 = _FakeBiRepository()..historyMode = 'error';
    await tester.pumpWidget(_harness(repo2, [Perm.kpiView]));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('KPI history'));
    await tester.pumpAndSettle();
    expect(find.textContaining('history exploded'), findsWidgets);
  });

  testWidgets('dashboard edit prefilled; layout merged, filters untouched', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.kpiView, Perm.kpiManage]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dashboards'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Edit dashboard'), findsOneWidget);
    final nameField = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Name'),
    );
    expect(nameField.controller!.text, 'Sales overview');
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Leads created'),
          )
          .value,
      isTrue,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Leads total'),
          )
          .value,
      isFalse,
    );
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Leads total'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final update = repo.dashboardUpdates.single;
    expect(update['name'], isNull);
    expect(update['visibility'], isNull);
    final layout = update['layout']! as Map<String, Object?>;
    expect(layout['columns'], 2); // unedited layout keys survive
    expect(layout['metric_keys'], ['leads_created', 'leads_total']);
    expect(layout.containsKey('filters'), isFalse);
  });

  testWidgets('report edit prefilled; clearing cron + deactivating', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.kpiView, Perm.kpiManage]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit report'));
    await tester.pumpAndSettle();
    expect(find.text('Edit report'), findsOneWidget);
    final cronField = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Schedule cron (UTC, optional)'),
    );
    expect(cronField.controller!.text, '0 6 * * 1');
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Leads created'),
          )
          .value,
      isTrue,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Schedule cron (UTC, optional)'),
      '',
    );
    await tester.tap(find.widgetWithText(SwitchListTile, 'Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final update = repo.reportUpdates.single;
    expect(update['clearSchedule'], isTrue);
    expect(update['scheduleCron'], isNull);
    expect(update['isActive'], isFalse);
    expect(update['name'], isNull);
    expect(update['metricKeys'], isNull);
    expect(update['periodDays'], isNull);
    expect(update['format'], isNull);
    expect(update['visibility'], isNull);
  });

  testWidgets('kpi edit prefilled; only changed target is sent', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.kpiView, Perm.kpiManage]));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit KPI'));
    await tester.pumpAndSettle();
    expect(find.text('Edit KPI'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Name'))
          .controller!
          .text,
      'Win rate',
    );
    expect(
      tester
          .widget<TextField>(
            find.widgetWithText(TextField, 'Target (optional)'),
          )
          .controller!
          .text,
      '25.0',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Target (optional)'),
      '30',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final update = repo.kpiUpdates.single;
    expect(update['targetValue'], 30.0);
    expect(update['name'], isNull);
    expect(update['formula'], isNull);
    expect(update['warningThreshold'], isNull);
    expect(update['periodDays'], isNull);
    expect(update['isActive'], isNull);
  });

  testWidgets('kpi target cannot be cleared once set (server COALESCE)', (
    tester,
  ) async {
    _big(tester);
    final repo = _FakeBiRepository();
    await tester.pumpWidget(_harness(repo, [Perm.kpiView, Perm.kpiManage]));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit KPI'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Target (optional)'),
      '',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.kpiUpdates, isEmpty);
    expect(find.textContaining('cannot be cleared once set'), findsWidgets);
  });
}
