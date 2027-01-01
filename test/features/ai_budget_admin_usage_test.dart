//: AI budget + platform usage (3 ops).
// Payload tests capture exact method/path/body the real
// repositories emit (verified against backend ai_guardrails.rs
// + usage_kpi.rs platform_usage + rbac_guard ai.usage.view /
// ai.budgets.manage / usage.view + middleware step-up on PUT).
// Widget tests prove per-key gating with fetch counts, uncapped
// / not-reported honesty, step-up retry, and that unmeasured
// platform dimensions never render as zero.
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
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_ai/data/datasources/ai_remote_datasource.dart';
import 'package:leadtend_app/features/crm_ai/data/repositories/ai_repository_impl.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/domain/repositories/ai_repository.dart';
import 'package:leadtend_app/features/crm_ai/presentation/pages/ai_budget_tab.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/platform_admin_tab.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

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

ApiClient _client(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

const _budgetJson = <String, Object?>{
  'data': {
    'configured': true,
    'enabled': true,
    'daily_token_cap': 100000,
    'monthly_token_cap': null,
    'daily_cost_cap_micros': null,
    'monthly_cost_cap_micros': 5000000,
    'effective_daily_token_cap': 100000,
    'effective_monthly_token_cap': null,
    'env_daily_token_cap': null,
    'env_monthly_token_cap': null,
    'fallback_models': ['model-b'],
    'max_fallback_attempts': 1,
    'daily_tokens_used': 1234,
    'monthly_tokens_used': 45678,
    'daily_tokens_remaining': 98766,
    'monthly_tokens_remaining': null,
    'daily_cost_micros': null,
    'monthly_cost_micros': 250000,
    'blocked_attempts_today': 2,
    'blocked_attempts_this_month': 5,
    'injection_flagged_today': 1,
    'pii_redactions_today': 3,
    'output_rejected_today': 0,
    'fallback_used_today': 1,
    'by_operation_this_month': [
      {
        'operation': 'lead_analysis',
        'calls': 10,
        'tokens': 40000,
        'blocked': 2,
      },
    ],
    'recent_decisions': [
      {
        'id': 'd1',
        'lead_id': null,
        'operation': 'lead_analysis',
        'decision': 'budget_updated',
        'signals': <String>[],
        'model': null,
        'prompt_version': null,
        'detail': 'enabled=true',
        'created_at': '2026-12-31T00:00:00Z',
      },
    ],
  },
};

AiBudget _budget() => const AiBudget(
  configured: true,
  enabled: true,
  dailyTokenCap: 100000,
  fallbackModels: ['model-b'],
  maxFallbackAttempts: 1,
  dailyTokensUsed: 1234,
  byOperationThisMonth: [],
  recentDecisions: [],
);

final class _FakeAiRepository implements AiRepository {
  int budgetCalls = 0;
  AiBudget? budgetOverride;
  final List<AiBudgetInput> updates = [];
  bool stepUpOnce = false;
  Failure? updateFailure;

  @override
  Future<Result<AiBudget>> budget() async {
    budgetCalls++;
    return Ok(budgetOverride ?? _budget());
  }

  @override
  Future<Result<AiBudget>> updateBudget(AiBudgetInput input) async {
    updates.add(input);
    if (stepUpOnce) {
      stepUpOnce = false;
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (updateFailure != null) return Err(updateFailure!);
    return Ok(_budget());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() => throw UnimplementedError();
  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) =>
      throw UnimplementedError();

  int stepUpCalls = 0;

  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    stepUpCalls++;
    return const Ok(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: keys.isEmpty ? 'customer' : 'staff',
  roleName: 'Test',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _budgetHarness(
  _FakeAiRepository repo,
  List<String> keys, {
  _FakeProfileRepository? profile,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      aiRepositoryProvider.overrideWithValue(repo),
      if (profile != null) profileRepositoryProvider.overrideWithValue(profile),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      // AiBudgetTab is a sliver (AiPage places tabs in SliverPadding).
      home: const Scaffold(body: CustomScrollView(slivers: [AiBudgetTab()])),
    ),
  );
}

void main() {
  group('payload contract', () {
    test('GET/PUT /ai/budget exact paths, body and parse', () async {
      final adapter = _CaptureAdapter()..responseBody = _budgetJson;
      final repo = AiRepositoryImpl(AiRemoteDataSource(_client(adapter)));
      final got = await repo.budget();
      expect(got.valueOrNull!.dailyTokenCap, 100000);
      expect(got.valueOrNull!.monthlyTokenCap, isNull);
      expect(got.valueOrNull!.dailyCostMicros, isNull);
      expect(got.valueOrNull!.byOperationThisMonth.single.calls, 10);
      expect(
        got.valueOrNull!.recentDecisions.single.decision,
        'budget_updated',
      );
      final put = await repo.updateBudget(
        const AiBudgetInput(
          enabled: false,
          dailyTokenCap: 5000,
          fallbackModels: ['model-b'],
          maxFallbackAttempts: 1,
        ),
      );
      expect(put.isOk, isTrue);
      expect(adapter.calls[0].$1, 'GET');
      expect(adapter.calls[0].$2, endsWith('/api/v1/ai/budget'));
      expect(adapter.calls[1].$1, 'PUT');
      expect(adapter.calls[1].$2, endsWith('/api/v1/ai/budget'));
      expect(adapter.calls[1].$3, {
        'enabled': false,
        'daily_token_cap': 5000,
        'monthly_token_cap': null,
        'daily_cost_cap_micros': null,
        'monthly_cost_cap_micros': null,
        'fallback_models': ['model-b'],
        'max_fallback_attempts': 1,
      });
    });

    test('GET /admin/usage exact path, days query and parse', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = const {
          'window_days': 7,
          'since': '2026-12-24T00:00:00Z',
          'workspaces': 4,
          'users': 9,
          'active_users': 7,
          'usage_events': 120,
          'ai_events': 30,
          'ai_tokens': 45000,
          'provider_units': 12,
          'orders': 5,
          'orders_paid': 3,
          'leads_created': 80,
          'media_assets': 6,
          'storage_bytes': null,
          'missing_dimensions': ['storage_bytes: not tracked'],
        };
      final repo = OperationsRepositoryImpl(
        OperationsRemoteDataSource(_client(adapter)),
      );
      final usage = await repo.platformUsage(days: 7);
      expect(usage.valueOrNull!.workspaces, 4);
      expect(usage.valueOrNull!.storageBytes, isNull);
      expect(usage.valueOrNull!.missingDimensions, hasLength(1));
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, contains('/api/v1/admin/usage?days=7'));
    });
  });

  group('budget tab gating', () {
    testWidgets('manage-only fetches nothing, never edits blind', (
      tester,
    ) async {
      final repo = _FakeAiRepository();
      await tester.pumpWidget(_budgetHarness(repo, ['ai.budgets.manage']));
      await tester.pumpAndSettle();
      expect(repo.budgetCalls, 0);
      expect(find.text('Budget not visible'), findsOneWidget);
      expect(find.byKey(const Key('ai-budget-edit')), findsNothing);
    });

    testWidgets('view-only loads, uncapped/not-reported honest, no edit', (
      tester,
    ) async {
      final repo = _FakeAiRepository();
      await tester.pumpWidget(_budgetHarness(repo, ['ai.usage.view']));
      await tester.pumpAndSettle();
      expect(repo.budgetCalls, 1);
      expect(find.text('Uncapped'), findsWidgets);
      expect(find.text('Not reported'), findsWidgets);
      expect(find.byKey(const Key('ai-budget-edit')), findsNothing);
    });

    testWidgets('edit saves with step-up retry exactly once', (tester) async {
      final repo = _FakeAiRepository()..stepUpOnce = true;
      final profile = _FakeProfileRepository();
      await tester.pumpWidget(
        _budgetHarness(repo, [
          'ai.usage.view',
          'ai.budgets.manage',
        ], profile: profile),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai-budget-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('ai-budget-daily-tokens')),
        '5000',
      );
      await tester.tap(find.byKey(const Key('ai-budget-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('stepup-password')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('stepup-password')),
        'correct horse',
      );
      await tester.tap(find.byKey(const Key('stepup-confirm')));
      await tester.pumpAndSettle();
      expect(profile.stepUpCalls, 1);
      expect(repo.updates, hasLength(2));
      expect(repo.updates.last.dailyTokenCap, 5000);
      expect(find.text('AI budget updated.'), findsOneWidget);
    });

    testWidgets('unknown fallback attempts never save as silent 0', (
      tester,
    ) async {
      final repo = _FakeAiRepository()
        ..budgetOverride = const AiBudget(
          configured: true,
          enabled: true,
          fallbackModels: [],
          byOperationThisMonth: [],
          recentDecisions: [],
        );
      await tester.pumpWidget(
        _budgetHarness(repo, ['ai.usage.view', 'ai.budgets.manage']),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai-budget-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai-budget-save')));
      await tester.pumpAndSettle();
      expect(repo.updates, isEmpty);
      expect(find.textContaining('choose a value explicitly'), findsOneWidget);
    });
  });

  group('platform usage section', () {
    Widget harness(FakeOperationsRepository fake, List<String> keys) {
      return ProviderScope(
        retry: noProviderRetry,
        overrides: [
          operationsRepositoryProvider.overrideWithValue(fake),
          sessionProvider.overrideWithValue(null),
          capabilitiesProvider.overrideWithValue(_caps(keys)),
        ],
        child: MaterialApp(
          theme: LtTheme.light(),
          home: const Scaffold(body: PlatformAdminTab()),
        ),
      );
    }

    testWidgets('usage.view loads totals, unmeasured never zero, days chip', (
      tester,
    ) async {
      final fake = FakeOperationsRepository();
      await tester.pumpWidget(harness(fake, ['usage.view']));
      await tester.pumpAndSettle();
      expect(fake.platformUsageCalls, 1);
      expect(fake.platformUsageDays, [30]);
      expect(find.text('Platform usage'), findsOneWidget);
      expect(find.text('Not measured'), findsOneWidget);
      await tester.tap(find.byKey(const Key('platform-usage-days-7')));
      await tester.pumpAndSettle();
      expect(fake.platformUsageDays, [30, 7]);
    });

    testWidgets('no keys fetches nothing', (tester) async {
      final fake = FakeOperationsRepository();
      await tester.pumpWidget(harness(fake, const []));
      await tester.pumpAndSettle();
      expect(fake.platformUsageCalls, 0);
      expect(fake.deadLetterCalls, 0);
      expect(find.text('No platform-admin access'), findsOneWidget);
    });
  });
}
