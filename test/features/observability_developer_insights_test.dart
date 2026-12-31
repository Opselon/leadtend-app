// Observability summary + developer docs/usage tests.
//
// Reason: prove the three newly wired reads hit the exact paths
// the backend exposes, parse the real OpenAPI payload shapes
// (null SLO figures stay null), and fetch nothing without the
// exact view key. Dependencies: profile + operations repository
// implementations over a capture HTTP adapter, Riverpod provider
// overrides with counting fakes. Fixtures mirror the backend
// handler payloads; no real secret or staff data appears.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/observability_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:leadtend_app/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/developer_insights_section.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_operations_repository.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Map<String, Object?>)> calls = [];
  final List<(int, String)> responses = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((
      options.method,
      options.path,
      options.queryParameters.cast<String, Object?>(),
    ));
    final (status, body) = responses.isEmpty
        ? (200, '{}')
        : responses.removeAt(0);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _docsJson = <String, Object?>{
  'api_version': 'v1',
  'version_date': '2026-01-15',
  'base_path': '/api/public/v1',
  'authentication': 'Send the key as a bearer token.',
  'versioning_policy': 'Path version is pinned.',
  'deprecation_policy': 'Sunset at least 90 days out.',
  'rate_limit_policy': 'Per-key limit, default 600.',
  'webhook_signing': 'HMAC-SHA256 over timestamp and body.',
  'webhook_retry_policy': 'Retries with backoff, then dead-letters.',
  'scopes': [
    {'key': 'leads:read', 'description': 'List and read leads'},
  ],
  'event_types': ['lead.created'],
  'endpoints': [
    {
      'method': 'GET',
      'path': '/api/public/v1/me',
      'scope': null,
      'description': 'Key identity and scopes',
    },
    {
      'method': 'GET',
      'path': '/api/public/v1/leads',
      'scope': 'leads:read',
      'description': 'List leads',
    },
  ],
  'webhooks_configured': false,
  'public_api_enabled': true,
};

const _usageJson = <String, Object?>{
  'window_days': 7,
  'items': [
    {
      'api_key_id': 'key-1',
      'key_prefix': 'lt_live_ab12cd34',
      'name': 'Website lead form',
      'total_requests': 12,
      'total_errors': 1,
      'days': [
        {'day': '2026-12-30', 'requests': 12, 'errors': 1},
      ],
    },
    {
      'api_key_id': 'key-2',
      'key_prefix': 'lt_live_ef56gh78',
      'name': 'Idle integration',
      'total_requests': 0,
      'total_errors': 0,
      'days': <Object?>[],
    },
  ],
};

const _summaryJson = <String, Object?>{
  'slo_target_percent': 99.9,
  'windows': [
    {
      'window': '1h',
      'requests': 0,
      'errors': 0,
      'availability_percent': null,
      'burn_rate': null,
      'avg_ms': null,
    },
    {
      'window': '30d',
      'requests': 10000,
      'errors': 5,
      'availability_percent': 99.95,
      'burn_rate': 0.5,
      'avg_ms': 42.0,
    },
  ],
  'budget_requests': 10000,
  'budget_errors': 5,
  'budget_allowed_errors': 10.0,
  'budget_consumed_percent': 50.0,
  'budget_remaining_percent': 50.0,
  'routes': [
    {
      'name': 'GET /api/v1/leads',
      'total': 500,
      'errors': 2,
      'error_percent': 0.4,
      'avg_ms': 30.0,
      'p95_ms': 90,
    },
  ],
  'workers': <Object?>[],
  'providers': <Object?>[],
  'gauges': [
    {'name': 'queue_depth', 'value': 3.0},
  ],
  'in_flight': 1,
  'rate_limited_total': 4,
  'alerts': [
    {
      'id': 'alert-1',
      'kind': 'burn_rate',
      'severity': 'warning',
      'title': 'Burn rate elevated',
      'detail': '1h burn above threshold',
      'measured': 2.5,
      'channels': <String, Object?>{},
      'status': 'firing',
      'first_seen_at': '2026-12-31T10:00:00Z',
      'last_seen_at': '2026-12-31T11:00:00Z',
      'resolved_at': null,
    },
  ],
  'alert_email_configured': false,
  'alert_webhook_configured': true,
  'smtp_configured': false,
  'evaluator_enabled': true,
};

DeveloperDocs _docs() => const DeveloperDocs(
  apiVersion: 'v1',
  versionDate: '2026-01-15',
  basePath: '/api/public/v1',
  authentication: 'Send the key as a bearer token.',
  versioningPolicy: 'Path version is pinned.',
  deprecationPolicy: 'Sunset at least 90 days out.',
  rateLimitPolicy: 'Per-key limit, default 600.',
  webhookSigning: 'HMAC-SHA256 over timestamp and body.',
  webhookRetryPolicy: 'Retries with backoff, then dead-letters.',
  scopes: [
    DeveloperScopeDoc(key: 'leads:read', description: 'List and read leads'),
  ],
  eventTypes: ['lead.created'],
  endpoints: [
    DeveloperEndpointDoc(
      method: 'GET',
      path: '/api/public/v1/me',
      description: 'Key identity and scopes',
    ),
  ],
  webhooksConfigured: false,
  publicApiEnabled: true,
);

DeveloperUsage _usage(int days) => DeveloperUsage(
  windowDays: days,
  items: const [
    ApiKeyUsage(
      apiKeyId: 'key-1',
      keyPrefix: 'lt_live_ab12cd34',
      name: 'Website lead form',
      totalRequests: 12,
      totalErrors: 1,
      days: [ApiKeyUsageDay(day: '2026-12-30', requests: 12, errors: 1)],
    ),
    ApiKeyUsage(
      apiKeyId: 'key-2',
      keyPrefix: 'lt_live_ef56gh78',
      name: 'Idle integration',
      totalRequests: 0,
      totalErrors: 0,
      days: [],
    ),
  ],
);

ObservabilitySummary _summary() => const ObservabilitySummary(
  sloTargetPercent: 99.9,
  windows: [
    SloWindow(window: '1h', requests: 0, errors: 0),
    SloWindow(
      window: '30d',
      requests: 10000,
      errors: 5,
      availabilityPercent: 99.5,
      burnRate: 0.5,
      avgMs: 42,
    ),
  ],
  budgetRequests: 10000,
  budgetErrors: 5,
  budgetAllowedErrors: 10,
  budgetConsumedPercent: 50,
  budgetRemainingPercent: 50,
  routes: [
    RedMetricRow(
      name: 'GET /api/v1/leads',
      total: 500,
      errors: 2,
      errorPercent: 0.4,
      avgMs: 30,
      p95Ms: 90,
    ),
  ],
  workers: [],
  providers: [],
  gauges: [MetricGauge(name: 'queue_depth', value: 3)],
  inFlight: 1,
  rateLimitedTotal: 4,
  alerts: [],
  alertEmailConfigured: false,
  alertWebhookConfigured: true,
  smtpConfigured: false,
  evaluatorEnabled: true,
);

final class _CountingProfileRepository implements ProfileRepository {
  int docsCalls = 0;
  final List<int> usageCalls = [];
  Result<DeveloperDocs> docsResult = Ok(_docs());
  Result<DeveloperUsage> Function(int days) usageResult = (days) =>
      Ok(_usage(days));

  @override
  Future<Result<DeveloperDocs>> developerDocs() async {
    docsCalls++;
    return docsResult;
  }

  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) async {
    usageCalls.add(days);
    return usageResult(days);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Capabilities _caps(List<String> keys, {String role = 'staff'}) => Capabilities(
  roleKey: role,
  roleName: role,
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Future<void> _pumpDeveloper(
  WidgetTester tester,
  _CountingProfileRepository repo,
  List<String> keys,
) async {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        profileRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(child: DeveloperInsightsSection()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts', () {
    late _CaptureAdapter adapter;
    late ProfileRepositoryImpl profileRepo;
    late OperationsRepositoryImpl operationsRepo;

    setUp(() {
      adapter = _CaptureAdapter();
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://example.invalid',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;
      final api = ApiClient(cookieStore: SecureCookieStore(), dio: dio);
      profileRepo = ProfileRepositoryImpl(ProfileRemoteDataSource(api));
      operationsRepo = OperationsRepositoryImpl(
        OperationsRemoteDataSource(api),
      );
    });

    test('developer docs GET parses the server payload verbatim', () async {
      adapter.responses.add((200, jsonEncode(_docsJson)));
      final result = await profileRepo.developerDocs();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/developer/docs');
      final docs = result.valueOrNull!;
      expect(docs.apiVersion, 'v1');
      expect(docs.basePath, '/api/public/v1');
      expect(docs.scopes.single.key, 'leads:read');
      expect(docs.eventTypes, ['lead.created']);
      expect(docs.endpoints.first.scope, isNull);
      expect(docs.endpoints.last.scope, 'leads:read');
      expect(docs.webhooksConfigured, isFalse);
      expect(docs.publicApiEnabled, isTrue);
    });

    test('developer usage GET sends days and parses per-key totals', () async {
      adapter.responses.add((200, jsonEncode(_usageJson)));
      final result = await profileRepo.developerUsage(days: 7);
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/developer/usage');
      expect(adapter.calls.single.$3, {'days': 7});
      final usage = result.valueOrNull!;
      expect(usage.windowDays, 7);
      expect(usage.items, hasLength(2));
      expect(usage.totalRequests, 12);
      expect(usage.totalErrors, 1);
      expect(usage.items.last.days, isEmpty);
      expect(usage.items.first.days.single.day, '2026-12-30');
    });

    test('observability summary GET keeps null window figures null', () async {
      adapter.responses.add((200, jsonEncode(_summaryJson)));
      final result = await operationsRepo.observabilitySummary();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/observability/summary');
      final summary = result.valueOrNull!;
      expect(summary.sloTargetPercent, 99.9);
      expect(summary.windows.first.availabilityPercent, isNull);
      expect(summary.windows.first.burnRate, isNull);
      expect(summary.windows.last.availabilityPercent, 99.95);
      expect(summary.budgetRemainingPercent, 50);
      expect(summary.routes.single.p95Ms, 90);
      expect(summary.gauges.single.name, 'queue_depth');
      expect(summary.alerts.single.isResolved, isFalse);
      expect(summary.firingAlerts, 1);
      expect(summary.alertEmailConfigured, isFalse);
      expect(summary.evaluatorEnabled, isTrue);
    });

    test('server refusal surfaces verbatim as a failure', () async {
      adapter.responses.add((
        403,
        jsonEncode({
          'error': {
            'code': 'forbidden',
            'message': 'Missing observability.view or not platform workspace',
          },
        }),
      ));
      final result = await operationsRepo.observabilitySummary();
      expect(result.valueOrNull, isNull);
      expect(
        result.failureOrNull!.message,
        contains('Missing observability.view'),
      );
    });
  });

  group('developer insights gating', () {
    testWidgets('no view key (manage-only) fetches nothing', (tester) async {
      final repo = _CountingProfileRepository();
      await _pumpDeveloper(tester, repo, [Perm.developerManage]);
      expect(repo.docsCalls, 0);
      expect(repo.usageCalls, isEmpty);
      expect(find.textContaining('developer view permission'), findsOneWidget);
    });

    testWidgets('customer with no developer keys fetches nothing', (
      tester,
    ) async {
      final repo = _CountingProfileRepository();
      await _pumpDeveloper(tester, repo, const []);
      expect(repo.docsCalls, 0);
      expect(repo.usageCalls, isEmpty);
    });

    testWidgets('view key fetches docs + 30d usage and renders verbatim', (
      tester,
    ) async {
      final repo = _CountingProfileRepository();
      await _pumpDeveloper(tester, repo, [Perm.developerView]);
      expect(repo.docsCalls, 1);
      expect(repo.usageCalls, [30]);
      expect(find.textContaining('Send the key as a bearer'), findsOneWidget);
      expect(find.text('leads:read'), findsOneWidget);
      expect(find.textContaining('lead.created'), findsOneWidget);
      expect(find.textContaining('12 requests'), findsWidgets);
      expect(find.textContaining('no traffic in window'), findsOneWidget);
    });

    testWidgets('window selector refetches usage with the chosen days', (
      tester,
    ) async {
      final repo = _CountingProfileRepository();
      await _pumpDeveloper(tester, repo, [Perm.developerView]);
      await tester.tap(find.text('7d'));
      await tester.pumpAndSettle();
      expect(repo.usageCalls, [30, 7]);
      expect(find.textContaining('Last 7 days'), findsOneWidget);
    });

    testWidgets('usage failure shows the server message verbatim', (
      tester,
    ) async {
      final repo = _CountingProfileRepository()
        ..usageResult = (_) =>
            const Err(ValidationFailure('days must be between 1 and 90'));
      await _pumpDeveloper(tester, repo, [Perm.developerView]);
      expect(
        find.textContaining('days must be between 1 and 90'),
        findsOneWidget,
      );
    });
  });

  group('observability tab gating', () {
    Future<void> pumpOps(
      WidgetTester tester,
      FakeOperationsRepository repo,
      List<String> keys,
    ) async {
      tester.view.physicalSize = const Size(430, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            operationsRepositoryProvider.overrideWithValue(repo),
            capabilitiesProvider.overrideWithValue(_caps(keys)),
          ],
          child: MaterialApp(
            theme: LtTheme.light(),
            home: const Scaffold(body: OperationsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('without observability.view there is no tab and no fetch', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..observabilityResult = Ok(_summary());
      await pumpOps(tester, repo, [Perm.tasksView]);
      expect(find.text('Observability'), findsNothing);
      expect(repo.observabilityCalls, 0);
    });

    testWidgets('view key shows the tab and fetches once', (tester) async {
      final repo = FakeOperationsRepository()
        ..observabilityResult = Ok(_summary());
      await pumpOps(tester, repo, [Perm.observabilityView]);
      expect(find.text('Observability'), findsOneWidget);
      expect(repo.observabilityCalls, 1);
      expect(find.textContaining('No data in this window'), findsOneWidget);
      expect(find.textContaining('99.5%'), findsOneWidget);
      expect(find.text('No alerts recorded'), findsOneWidget);
      expect(find.textContaining('Not configured'), findsWidgets);
    });

    testWidgets('tab alone renders honest empty sections', (tester) async {
      final repo = FakeOperationsRepository()
        ..observabilityResult = const Ok(
          ObservabilitySummary(
            sloTargetPercent: 99.9,
            windows: [],
            budgetRequests: 0,
            budgetErrors: 0,
            budgetAllowedErrors: 0,
            budgetConsumedPercent: 0,
            budgetRemainingPercent: 100,
            routes: [],
            workers: [],
            providers: [],
            gauges: [],
            inFlight: 0,
            rateLimitedTotal: 0,
            alerts: [],
            alertEmailConfigured: false,
            alertWebhookConfigured: false,
            smtpConfigured: false,
            evaluatorEnabled: false,
          ),
        );
      tester.view.physicalSize = const Size(430, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            operationsRepositoryProvider.overrideWithValue(repo),
            capabilitiesProvider.overrideWithValue(
              _caps([Perm.observabilityView]),
            ),
          ],
          child: MaterialApp(
            theme: LtTheme.light(),
            home: const Scaffold(body: ObservabilityTab()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No alerts recorded'), findsOneWidget);
      expect(find.textContaining('no gauges'), findsOneWidget);
      expect(find.textContaining('No Routes traffic'), findsOneWidget);
    });
  });
}
