import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_bi/data/models/bi_models.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';
import 'package:leadtend_app/features/crm_bi/domain/repositories/bi_repository.dart';
import 'package:leadtend_app/features/crm_bi/presentation/pages/bi_page.dart';
import 'package:leadtend_app/features/crm_bi/presentation/widgets/bi_common.dart';
import 'package:material_ui/material_ui.dart' hide Page;

/// Contract fixtures shaped exactly like backend PR #126 DTOs
/// (crates/api-contracts usage_kpi.rs / bi.rs). These are test
/// doubles for parsing/rendering only — the app itself renders
/// server data or honest unavailable states, never fixtures.
final class _FakeBiRepository implements BiRepository {
  bool deployed = true;

  Result<T> _gate<T>(T value) => deployed
      ? Ok(value)
      : const Err(NotFoundFailure('Route not found', code: 'not_found'));

  @override
  Future<Result<List<BiMetric>>> metrics() async => _gate(const [
    BiMetric({
      'key': 'leads_created',
      'label': 'Leads created',
      'source': 'public.leads.created_at',
      'kind': 'period',
      'category': 'sales',
      'calculation': 'count in period',
      'dimensions': ['day'],
    }),
    BiMetric({
      'key': 'leads_total',
      'label': 'Leads total',
      'source': 'public.leads',
      'kind': 'current',
      'category': 'sales',
      'calculation': 'current count',
      'dimensions': <String>[],
    }),
  ]);

  @override
  Future<Result<List<KpiValue>>> kpiValues() async => _gate(const [
    KpiValue({
      'definition': {
        'id': 'kpi-1',
        'key': 'win_rate',
        'name': 'Win rate',
        'unit': '%',
        'target_value': 25.0,
        'period_days': 30,
        'is_active': true,
        'formula': {'numerator': 'leads_won', 'denominator': 'leads_created'},
      },
      'value': null,
      'data_status': 'missing',
      'target_status': 'missing',
      'sample_size': 0,
    }),
    KpiValue({
      'definition': {
        'id': 'kpi-2',
        'key': 'leads_30d',
        'name': 'Leads (30d)',
        'unit': '',
        'period_days': 30,
        'is_active': true,
        'formula': {'numerator': 'leads_created'},
      },
      'value': 42.0,
      'previous_value': 35.0,
      'delta_pct': 20.0,
      'data_status': 'ok',
      'target_status': 'no_target',
      'sample_size': 42,
    }),
  ]);

  @override
  Future<Result<List<KpiLibraryItem>>> library() async => _gate(const [
    KpiLibraryItem({
      'key': 'storage_growth',
      'name': 'Storage growth',
      'category': 'usage',
      'description': 'Bytes stored',
      'unit': 'bytes',
      'unavailable_reason': 'storage bytes are not tracked',
    }),
  ]);

  @override
  Future<Result<BiSeries>> series({
    required String metric,
    required int days,
  }) async => _gate(
    BiSeries({
      'metric': metric,
      'window_days': days,
      'total': 3.0,
      'points': [
        {'day': '2026-12-27', 'value': 1.0},
        {'day': '2026-12-28', 'value': 2.0},
      ],
    }),
  );

  @override
  Future<Result<BiForecast>> forecast({
    required String metric,
    required int days,
    required int horizon,
  }) async => _gate(
    BiForecast({
      'metric': metric,
      'available': false,
      'method': 'linear_regression',
      'history_days': 2,
      'points_used': 2,
      'horizon_days': horizon,
      'assumptions': <String>[],
      'forecast': <Object?>[],
    }),
  );

  @override
  Future<Result<List<BiDashboard>>> dashboards() async => _gate(const [
    BiDashboard({
      'id': 'dash-1',
      'name': 'Sales overview',
      'visibility': 'workspace',
      'layout': {
        'metric_keys': ['leads_created'],
      },
    }),
  ]);

  @override
  Future<Result<List<BiReport>>> reports() async => _gate(const [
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
  Future<Result<List<BiReportRun>>> reportRuns(String id) async => _gate(const [
    BiReportRun({
      'id': 'run-1',
      'definition_id': 'rep-1',
      'status': 'failed',
      'error': 'source unavailable',
      'started_at': '2026-12-28T06:00:00Z',
    }),
  ]);

  @override
  Future<Result<KpiDefinitionList>> kpiDefinitions() async => _gate(
    const KpiDefinitionList({
      'total': 2,
      'items': [
        {
          'id': 'kpi-1',
          'key': 'win_rate',
          'name': 'Win rate',
          'unit': '%',
          'period_days': 30,
          'is_active': true,
          'formula': {'numerator': 'leads_won', 'denominator': 'leads_created'},
        },
        {
          'id': 'kpi-2',
          'key': 'leads_30d',
          'name': 'Leads (30d)',
          'unit': '',
          'period_days': 30,
          'is_active': true,
          'formula': {'numerator': 'leads_created'},
        },
      ],
    }),
  );

  @override
  Future<Result<BiDashboard>> dashboard(String id) async => _gate(
    const BiDashboard({
      'id': 'dash-1',
      'name': 'Sales overview',
      'visibility': 'workspace',
      'layout': {
        'metric_keys': ['leads_created'],
      },
      'filters': <String, Object?>{},
    }),
  );

  @override
  Future<Result<UsageSummary>> usageSummary({required int days}) async => _gate(
    UsageSummary({
      'scope': 'own',
      'window_days': days,
      'active_users': 1,
      'total_events': 5,
      'by_event_type': [
        {'key': 'feature_used', 'events': 5, 'quantity': 5},
      ],
      'by_feature': [
        {'key': 'bi', 'events': 5, 'quantity': 5},
      ],
      'leads_created': 3,
      'activities_created': 2,
      'orders': 0,
      'orders_paid': 0,
      'ai_events': 0,
      'ai_tokens': 0,
      'provider_units': 0,
      'media_assets': 4,
      'storage_bytes': null,
      'missing_dimensions': ['storage_bytes'],
    }),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness(_FakeBiRepository repo, {bool manage = false}) {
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
            const GrantedPermission(key: Perm.kpiView, scope: 'all'),
            const GrantedPermission(key: Perm.usageView, scope: 'own'),
            if (manage)
              const GrantedPermission(key: Perm.kpiManage, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  group('BI contract parsing', () {
    test('missing KPI value stays null, never zero', () {
      final values = BiModels.kpiValues({
        'items': [
          {
            'definition': {'id': '1', 'key': 'k', 'name': 'K', 'unit': '%'},
            'value': null,
            'data_status': 'missing',
            'target_status': 'missing',
          },
        ],
      });
      expect(values.single.value, isNull);
      expect(values.single.isMissing, isTrue);
      expect(formatKpiValue(values.single.value, '%'), 'Unavailable');
    });

    test('forecast unavailable and usage missing dimensions parse', () {
      const forecast = BiForecast({'available': false, 'forecast': []});
      expect(forecast.available, isFalse);
      const usage = UsageSummary({
        'storage_bytes': null,
        'missing_dimensions': ['storage_bytes'],
      });
      expect(usage.storageBytes, isNull);
      expect(usage.missingDimensions, ['storage_bytes']);
    });

    test('capabilities gate BI by kpi.view / usage.view only', () {
      const kpiOnly = Capabilities(
        roleKey: 'staff',
        roleName: 'Staff',
        permissions: [GrantedPermission(key: Perm.kpiView, scope: 'all')],
      );
      expect(kpiOnly.hasBiAccess, isTrue);
      expect(kpiOnly.hasCrmAccess, isTrue);
      expect(const Capabilities.none().hasBiAccess, isFalse);
    });
  });

  testWidgets('KPI tab renders missing as unavailable, forecast honest', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(_FakeBiRepository()));
    await tester.pumpAndSettle();
    // Once in KPI values, once in All KPI definitions (wave 69).
    expect(find.text('Win rate'), findsNWidgets(2));
    expect(find.text('Unavailable'), findsWidgets);
    expect(find.textContaining('source data missing'), findsOneWidget);
    expect(find.textContaining('Forecast unavailable'), findsOneWidget);
    expect(
      find.textContaining('storage bytes are not tracked'),
      findsOneWidget,
    );
    // The real value renders; no fabricated zero for the missing KPI.
    expect(find.text('42'), findsWidgets);
  });

  testWidgets('dashboards, reports and usage tabs render real rows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(_FakeBiRepository(), manage: true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dashboards'));
    await tester.pumpAndSettle();
    expect(find.text('Sales overview'), findsOneWidget);
    expect(find.textContaining('Workspace'), findsWidgets);

    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly leads'), findsOneWidget);
    expect(find.textContaining('cron 0 6 * * 1'), findsOneWidget);

    await tester.tap(find.text('Usage'));
    await tester.pumpAndSettle();
    expect(find.text('Usage summary'), findsOneWidget);
    expect(find.textContaining('Your account only'), findsOneWidget);
    expect(find.text('Unavailable'), findsWidgets);
    expect(find.textContaining('storage_bytes'), findsOneWidget);
  });

  testWidgets('not-yet-deployed backend renders honest unavailable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeBiRepository()..deployed = false;
    await tester.pumpWidget(_harness(repo));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('not deployed on this server yet'),
      findsWidgets,
    );
  });
}
