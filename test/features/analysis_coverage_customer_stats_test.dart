// Analysis coverage summary + customer business stats +
// staff verification detail tests.
//
// Reason: prove the three newly wired reads hit the exact paths
// the backend exposes, parse the real OpenAPI payload shapes
// (null latency figures stay null), and fetch nothing without
// the exact view key. Dependencies: AI + content/business
// repository implementations over a capture HTTP adapter,
// Riverpod provider overrides with counting fakes. Fixtures
// mirror the backend handler payloads; no real secret or staff
// data appears.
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
import 'package:leadtend_app/features/content_business/data/content_business_datasource.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/businesses_page.dart';
import 'package:leadtend_app/features/crm_ai/data/datasources/ai_remote_datasource.dart';
import 'package:leadtend_app/features/crm_ai/data/repositories/ai_repository_impl.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/domain/repositories/ai_repository.dart';
import 'package:leadtend_app/features/crm_ai/presentation/pages/ai_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String)> calls = [];
  final List<(int, String)> responses = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.path));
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

const _summaryJson = <String, Object?>{
  'analysis_version': 'v3',
  'enabled': true,
  'ai_configured': true,
  'concurrency': 4,
  'max_attempts': 3,
  'stale_days': 30,
  'total_leads': 200,
  'complete': 120,
  'queued': 10,
  'running': 2,
  'incomplete': 8,
  'retrying': 8,
  'failed': 5,
  'missing': 55,
  'coverage_percent': 60.0,
  'by_country': [
    {
      'key': 'DE',
      'total': 100,
      'complete': 80,
      'queued': 5,
      'running': 1,
      'incomplete': 4,
      'failed': 2,
      'missing': 8,
      'coverage_percent': 80.0,
    },
  ],
  'by_segment': <Object?>[],
  'recent_failures': [
    {
      'lead_id': 'lead-1',
      'business_name': 'Example GmbH',
      'country_code': 'DE',
      'status': 'failed',
      'attempts': 3,
      'last_error': 'provider timeout',
      'last_request_id': null,
      'next_retry_at': null,
      'updated_at': '2026-12-31T10:00:00Z',
    },
  ],
  'tokens_today_coverage': 12345,
  'tokens_today_shared': 23456,
  'daily_token_cap_coverage': 100000,
  'daily_token_cap_shared': 200000,
  'attempts_last_hour': 40,
  'completes_last_hour': 38,
  'throughput_per_min_last_hour': 0.63,
  'avg_latency_ms_last_hour': null,
  'p95_latency_ms_last_hour': null,
  'rate_limit_per_min': 60,
  'rabbitmq_transport': true,
  'last_completed_at': '2026-12-31T11:00:00Z',
  'next_retry_at': null,
};

const _businessStatsJson = <String, Object?>{
  'businesses_total': 3,
  'businesses_draft': 1,
  'businesses_pending_verification': 1,
  'businesses_verified': 1,
  'businesses_rejected': 0,
  'businesses_suspended': 0,
  'onboarding_complete': 1,
  'documents_pending': 2,
  'invitations_pending': 1,
};

Capabilities _caps(List<String> keys, {String role = 'staff'}) => Capabilities(
  roleKey: role,
  roleName: role,
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

final class _CountingBusinessRepository implements ContentBusinessRepository {
  int statsCalls = 0;
  int detailCalls = 0;

  @override
  Future<Result<JsonMap>> businesses({String? q, String? status}) async =>
      const Ok({'items': <Object?>[], 'total': 0});

  @override
  Future<Result<JsonMap>> myInvitations() async =>
      const Ok({'items': <Object?>[], 'total': 0});

  @override
  Future<Result<JsonMap>> businessStats() async {
    statsCalls++;
    return const Ok(_businessStatsJson);
  }

  @override
  Future<Result<JsonMap>> verificationBusiness(String id) async {
    detailCalls++;
    return const Ok({'id': 'biz-1', 'name': 'Example GmbH'});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

final class _CountingAiRepository implements AiRepository {
  int summaryCalls = 0;

  @override
  Future<Result<AnalysisCoverageSummary>> coverageSummary() async {
    summaryCalls++;
    return const Ok(
      AnalysisCoverageSummary(
        analysisVersion: 'v3',
        enabled: true,
        aiConfigured: true,
        concurrency: 4,
        maxAttempts: 3,
        staleDays: 30,
        totalLeads: 200,
        complete: 120,
        queued: 10,
        running: 2,
        incomplete: 8,
        failed: 5,
        missing: 55,
        coveragePercent: 60,
        byCountry: [],
        bySegment: [],
        recentFailures: [],
        tokensTodayCoverage: 12345,
        tokensTodayShared: 23456,
        dailyTokenCapCoverage: 100000,
        dailyTokenCapShared: 200000,
        attemptsLastHour: 40,
        completesLastHour: 38,
        throughputPerMinLastHour: 0.63,
        rateLimitPerMin: 60,
        rabbitmqTransport: true,
      ),
    );
  }

  @override
  Future<Result<AnalysisCoverage>> analysisCoverage() async => const Ok(
    AnalysisCoverage(
      totalLeads: 200,
      analyzedLeads: 120,
      remainingLeads: 80,
      inFlightLeads: 12,
      failedLeads: 5,
      jobsQueued: 10,
      jobsRunning: 2,
      jobsSucceeded: 120,
      jobsFailed: 5,
    ),
  );

  @override
  Future<Result<Page<AnalysisBatch>>> analysisBatches({
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Future<void> _pumpBusinesses(
  WidgetTester tester,
  _CountingBusinessRepository repo,
  List<String> keys,
) async {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        contentBusinessRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys, role: 'customer')),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: const Scaffold(body: BusinessesPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts', () {
    late _CaptureAdapter adapter;
    late AiRepositoryImpl aiRepo;
    late ContentBusinessDataSource businessRepo;

    setUp(() {
      adapter = _CaptureAdapter();
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://example.invalid',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;
      final api = ApiClient(cookieStore: SecureCookieStore(), dio: dio);
      aiRepo = AiRepositoryImpl(AiRemoteDataSource(api));
      businessRepo = ContentBusinessDataSource(api);
    });

    test('coverage summary GET parses buckets and keeps nulls null', () async {
      adapter.responses.add((200, jsonEncode(_summaryJson)));
      final result = await aiRepo.coverageSummary();
      expect(adapter.calls.single, ('GET', '/api/v1/analysis-coverage'));
      final summary = result.valueOrNull!;
      expect(summary.coveragePercent, 60);
      expect(summary.complete, 120);
      expect(summary.missing, 55);
      expect(summary.byCountry.single.key, 'DE');
      expect(summary.byCountry.single.coveragePercent, 80);
      expect(summary.bySegment, isEmpty);
      expect(summary.recentFailures.single.businessName, 'Example GmbH');
      expect(summary.recentFailures.single.lastError, 'provider timeout');
      expect(summary.avgLatencyMsLastHour, isNull);
      expect(summary.p95LatencyMsLastHour, isNull);
      expect(summary.nextRetryAt, isNull);
      expect(summary.rabbitmqTransport, isTrue);
      expect(summary.tokensTodayShared, 23456);
    });

    test('business stats GET hits the exact customer path', () async {
      adapter.responses.add((200, jsonEncode(_businessStatsJson)));
      final result = await businessRepo.businessStats();
      expect(adapter.calls.single, (
        'GET',
        '/api/v1/customer/businesses/stats',
      ));
      expect(result.valueOrNull!['businesses_total'], 3);
      expect(result.valueOrNull!['documents_pending'], 2);
    });

    test('verification detail GET hits the exact staff path', () async {
      adapter.responses.add((
        200,
        jsonEncode({'id': 'biz-1', 'name': 'Example GmbH'}),
      ));
      final result = await businessRepo.verificationBusiness('biz-1');
      expect(adapter.calls.single, (
        'GET',
        '/api/v1/business-verification/businesses/biz-1',
      ));
      expect(result.valueOrNull!['name'], 'Example GmbH');
    });

    test('server refusal surfaces verbatim as a failure', () async {
      adapter.responses.add((
        403,
        jsonEncode({
          'error': {
            'code': 'forbidden',
            'message': 'Missing analysis_coverage.view permission',
          },
        }),
      ));
      final result = await aiRepo.coverageSummary();
      expect(result.valueOrNull, isNull);
      expect(
        result.failureOrNull!.message,
        contains('Missing analysis_coverage.view'),
      );
    });
  });

  group('permission gating', () {
    testWidgets('businesses page without view key fetches no stats', (
      tester,
    ) async {
      final repo = _CountingBusinessRepository();
      await _pumpBusinesses(tester, repo, const []);
      expect(repo.statsCalls, 0);
      expect(find.text('Pending verification'), findsNothing);
    });

    testWidgets('businesses page with view key fetches and renders stats', (
      tester,
    ) async {
      final repo = _CountingBusinessRepository();
      await _pumpBusinesses(tester, repo, const ['customer.businesses.view']);
      expect(repo.statsCalls, 1);
      expect(find.text('Pending verification'), findsOneWidget);
      expect(find.text('Documents pending'), findsOneWidget);
    });

    testWidgets('AI analysis tab manage-only fetches no summary', (
      tester,
    ) async {
      final repo = _CountingAiRepository();
      tester.view.physicalSize = const Size(430, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            aiRepositoryProvider.overrideWithValue(repo),
            capabilitiesProvider.overrideWithValue(
              _caps(const ['analysis_coverage.manage']),
            ),
          ],
          child: MaterialApp(
            theme: LtTheme.light(),
            home: const Scaffold(body: AiPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analysis'));
      await tester.pumpAndSettle();
      expect(repo.summaryCalls, 0);
      expect(find.text('Coverage'), findsNothing);
    });

    testWidgets('AI analysis tab with view key fetches summary once', (
      tester,
    ) async {
      final repo = _CountingAiRepository();
      tester.view.physicalSize = const Size(430, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            aiRepositoryProvider.overrideWithValue(repo),
            capabilitiesProvider.overrideWithValue(
              _caps(const ['analysis_coverage.view']),
            ),
          ],
          child: MaterialApp(
            theme: LtTheme.light(),
            home: const Scaffold(body: AiPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analysis'));
      await tester.pumpAndSettle();
      expect(repo.summaryCalls, 1);
      expect(find.text('Coverage'), findsOneWidget);
      expect(find.text('60%'), findsOneWidget);
    });
  });
}
