// Wave 76: discovery budget + cost ledger (3 ops).
// Payload tests capture exact method/path/body the real
// repository emits (verified against backend discovery.rs
// handlers + discovery_governance.rs adapter payloads +
// rbac_guard discovery.view / discovery.manage + middleware
// step-up on PUT). POST /discovery/ingest is deliberately not
// wired: it is the external runner's scoped-token endpoint,
// not a session route. Widget tests prove per-key gating with
// fetch counts, uncapped / not-priced honesty, incomplete-
// payload edit refusal, and step-up retry once.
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
import 'package:leadtend_app/features/crm_insights/data/datasources/insights_remote_datasource.dart';
import 'package:leadtend_app/features/crm_insights/data/repositories/insights_repository_impl.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';
import 'package:leadtend_app/features/crm_insights/domain/repositories/insights_repository.dart';
import 'package:leadtend_app/features/crm_insights/presentation/pages/discovery_budget_sections.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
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

const _budgetJson = <String, Object?>{
  'data': {
    'providers': [
      {
        'provider': 'google_places',
        'configured': true,
        'enabled': true,
        'daily_unit_cap': 500,
        'monthly_unit_cap': null,
        'effective_daily_unit_cap': 500,
        'effective_monthly_unit_cap': null,
        'env_daily_unit_cap': null,
        'env_monthly_unit_cap': null,
        'unit_cost_micros': 17000,
        'daily_units_used': 42,
        'monthly_units_used': 900,
        'daily_units_remaining': 458,
        'monthly_units_remaining': null,
        'daily_estimated_cost_micros': 714000,
        'monthly_estimated_cost_micros': 15300000,
        'unpriced_entries_this_month': 0,
        'blocked_attempts_today': 1,
        'blocked_attempts_this_month': 3,
      },
      {
        'provider': 'geoapify',
        'configured': false,
        'enabled': true,
        'daily_unit_cap': null,
        'monthly_unit_cap': null,
        'effective_daily_unit_cap': null,
        'effective_monthly_unit_cap': null,
        'env_daily_unit_cap': null,
        'env_monthly_unit_cap': null,
        'unit_cost_micros': null,
        'daily_units_used': 0,
        'monthly_units_used': 0,
        'daily_units_remaining': null,
        'monthly_units_remaining': null,
        'daily_estimated_cost_micros': null,
        'monthly_estimated_cost_micros': null,
        'unpriced_entries_this_month': 0,
        'blocked_attempts_today': 0,
        'blocked_attempts_this_month': 0,
      },
    ],
    'basis': 'Units are provider calls reserved in the cost ledger.',
  },
};

DiscoveryBudgetOverview _overview() => const DiscoveryBudgetOverview(
  providers: [
    DiscoveryProviderBudget(
      provider: 'google_places',
      configured: true,
      enabled: true,
      dailyUnitCap: 500,
      effectiveDailyUnitCap: 500,
      unitCostMicros: 17000,
      dailyUnitsUsed: 42,
      monthlyUnitsUsed: 900,
      dailyUnitsRemaining: 458,
      dailyEstimatedCostMicros: 714000,
      monthlyEstimatedCostMicros: 15300000,
      unpricedEntriesThisMonth: 0,
      blockedAttemptsToday: 1,
      blockedAttemptsThisMonth: 3,
      budgetFieldsKnown: true,
    ),
    DiscoveryProviderBudget(
      provider: 'geoapify',
      configured: false,
      enabled: true,
      dailyUnitsUsed: 0,
      monthlyUnitsUsed: 0,
      unpricedEntriesThisMonth: 0,
      blockedAttemptsToday: 0,
      blockedAttemptsThisMonth: 0,
      budgetFieldsKnown: true,
    ),
  ],
  basis: 'Units are provider calls reserved in the cost ledger.',
);

final class _FakeInsightsRepository implements InsightsRepository {
  int budgetCalls = 0;
  int ledgerCalls = 0;
  DiscoveryBudgetOverview? budgetOverride;
  final List<(String, DiscoveryBudgetInput)> updates = [];
  bool stepUpOnce = false;
  Failure? updateFailure;
  bool failBudgetRefresh = false;
  bool failLedgerLoadMore = false;
  bool fullLedgerPage = false;

  @override
  Future<Result<DiscoveryBudgetOverview>> discoveryBudget() async {
    budgetCalls++;
    if (failBudgetRefresh && budgetCalls > 1) {
      return const Err(ServerFailure('budget refresh exploded'));
    }
    return Ok(budgetOverride ?? _overview());
  }

  @override
  Future<Result<DiscoveryBudgetOverview>> updateDiscoveryBudget(
    String provider,
    DiscoveryBudgetInput input,
  ) async {
    updates.add((provider, input));
    if (stepUpOnce) {
      stepUpOnce = false;
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    if (updateFailure != null) return Err(updateFailure!);
    return Ok(_overview());
  }

  @override
  Future<Result<DiscoveryCostLedger>> discoveryCostLedger({
    int limit = 50,
  }) async {
    ledgerCalls++;
    if (failLedgerLoadMore && limit > 50) {
      return const Err(ServerFailure('ledger page exploded'));
    }
    if (fullLedgerPage) {
      return Ok(
        DiscoveryCostLedger(
          entries: [
            for (var i = 0; i < limit; i++)
              DiscoveryCostLedgerEntry(
                provider: 'google_places',
                operation: 'text_search',
                units: 1,
                estimatedCostMicros: 17000,
                status: 'succeeded',
                sliceLabel: 'Slice $i',
              ),
          ],
          perRun: const [],
        ),
      );
    }
    return const Ok(
      DiscoveryCostLedger(
        entries: [
          DiscoveryCostLedgerEntry(
            provider: 'google_places',
            operation: 'text_search',
            units: 1,
            estimatedCostMicros: 17000,
            status: 'succeeded',
            sliceLabel: 'Austin bakeries',
          ),
          DiscoveryCostLedgerEntry(
            provider: 'geoapify',
            operation: 'geocode',
            units: 1,
            status: 'blocked_budget',
            blockReason: 'daily_cap',
          ),
        ],
        perRun: [
          DiscoveryRunCost(
            sliceLabel: 'Austin bakeries',
            provider: 'google_places',
            units: 40,
            estimatedCostMicros: 680000,
            blockedAttempts: 0,
          ),
        ],
        basis: 'Append-only cost ledger.',
      ),
    );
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

Widget _harness(
  _FakeInsightsRepository repo,
  List<String> keys, {
  _FakeProfileRepository? profile,
  bool ledger = false,
  int epoch = 0,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      insightsRepositoryProvider.overrideWithValue(repo),
      if (profile != null) profileRepositoryProvider.overrideWithValue(profile),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(_caps(keys)),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ledger
              ? DiscoveryCostLedgerSection(epoch: epoch)
              : DiscoveryBudgetSection(epoch: epoch),
        ),
      ),
    ),
  );
}

void main() {
  group('payload contract (3 operations)', () {
    test('GET budget unwraps providers, nulls stay null', () async {
      final adapter = _CaptureAdapter()..responseBody = _budgetJson;
      final result = await _repo(adapter).discoveryBudget();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, endsWith('/api/v1/discovery/budget'));
      final providers = result.valueOrNull!.providers;
      expect(providers, hasLength(2));
      expect(providers.first.provider, 'google_places');
      expect(providers.first.dailyUnitCap, 500);
      expect(providers.first.monthlyUnitCap, isNull);
      expect(providers.first.canEdit, isTrue);
      expect(providers.last.configured, isFalse);
      expect(providers.last.unitCostMicros, isNull);
      expect(providers.last.dailyEstimatedCostMicros, isNull);
    });

    test('missing budget keys mark the payload uneditable', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'providers': [
              {'provider': 'google_places', 'enabled': true},
            ],
          },
        };
      final result = await _repo(adapter).discoveryBudget();
      final provider = result.valueOrNull!.providers.single;
      expect(provider.budgetFieldsKnown, isFalse);
      expect(provider.canEdit, isFalse);
    });

    test('malformed budget values mark the payload uneditable', () async {
      for (final provider in [
        {
          'provider': 'google_places',
          'enabled': true,
          'daily_unit_cap': 'five hundred',
          'monthly_unit_cap': null,
          'unit_cost_micros': null,
        },
        {
          'provider': 'google_places',
          'enabled': 'yes',
          'daily_unit_cap': 500,
          'monthly_unit_cap': null,
          'unit_cost_micros': null,
        },
        {
          'provider': 'google_places',
          'enabled': true,
          'daily_unit_cap': 0,
          'monthly_unit_cap': null,
          'unit_cost_micros': -1,
        },
      ]) {
        final adapter = _CaptureAdapter()
          ..responseBody = {
            'data': {
              'providers': [provider],
            },
          };
        final result = await _repo(adapter).discoveryBudget();
        final parsed = result.valueOrNull!.providers.single;
        expect(parsed.budgetFieldsKnown, isFalse, reason: '$provider');
        expect(parsed.canEdit, isFalse, reason: '$provider');
      }
    });

    test('PUT budget sends full replacement with explicit nulls', () async {
      final adapter = _CaptureAdapter()..responseBody = _budgetJson;
      final result = await _repo(adapter).updateDiscoveryBudget(
        'geoapify',
        const DiscoveryBudgetInput(enabled: false, dailyUnitCap: 100),
      );
      expect(adapter.calls.single.$1, 'PUT');
      expect(
        adapter.calls.single.$2,
        endsWith('/api/v1/discovery/budget/geoapify'),
      );
      expect(adapter.calls.single.$3, {
        'enabled': false,
        'daily_unit_cap': 100,
        'monthly_unit_cap': null,
        'unit_cost_micros': null,
      });
      expect(result.valueOrNull!.providers, hasLength(2));
    });

    test('GET cost ledger sends limit, parses entries and per-run', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'entries': [
              {
                'id': 'e1',
                'provider': 'google_places',
                'operation': 'text_search',
                'source': 'prospecting',
                'units': 1,
                'unit_cost_micros': 17000,
                'estimated_cost_micros': 17000,
                'status': 'succeeded',
                'block_reason': null,
                'actor_user_id': 'u1',
                'discovery_run_id': 'r1',
                'slice_label': 'Austin bakeries',
                'created_at': '2026-12-31T00:00:00Z',
                'settled_at': '2026-12-31T00:00:01Z',
              },
            ],
            'per_run': [
              {
                'discovery_run_id': 'r1',
                'slice_label': 'Austin bakeries',
                'provider': 'google_places',
                'units': 40,
                'estimated_cost_micros': null,
                'blocked_attempts': 2,
                'last_entry_at': '2026-12-31T00:00:00Z',
              },
            ],
            'basis': 'Append-only cost ledger.',
          },
        };
      final result = await _repo(adapter).discoveryCostLedger(limit: 100);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        endsWith('/api/v1/discovery/cost-ledger?limit=100'),
      );
      final ledger = result.valueOrNull!;
      expect(ledger.entries.single.status, 'succeeded');
      expect(ledger.entries.single.estimatedCostMicros, 17000);
      expect(ledger.perRun.single.blockedAttempts, 2);
      expect(ledger.perRun.single.estimatedCostMicros, isNull);
    });
  });

  group('widget gating and honesty', () {
    testWidgets('manage-only fetches nothing and cannot edit', (tester) async {
      final repo = _FakeInsightsRepository();
      await tester.pumpWidget(_harness(repo, const [Perm.discoveryManage]));
      await tester.pumpAndSettle();
      expect(repo.budgetCalls, 0);
      expect(repo.ledgerCalls, 0);
      expect(find.textContaining('discovery.view'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('customer fetches nothing', (tester) async {
      final repo = _FakeInsightsRepository();
      await tester.pumpWidget(_harness(repo, const []));
      await tester.pumpAndSettle();
      expect(repo.budgetCalls, 0);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('view shows uncapped and not-priced, never zero cost', (
      tester,
    ) async {
      final repo = _FakeInsightsRepository();
      await tester.pumpWidget(_harness(repo, const [Perm.discoveryView]));
      await tester.pumpAndSettle();
      expect(repo.budgetCalls, 1);
      expect(find.text('Google Places'), findsOneWidget);
      expect(find.text('Geoapify'), findsOneWidget);
      expect(find.text('Uncapped'), findsWidgets);
      expect(find.text('Not priced'), findsWidgets);
      expect(find.text(r'$0.00'), findsNothing);
      expect(find.text(r'$0.0000'), findsNothing);
      // View-only: no edit affordance.
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('incomplete payload disables edit with notice', (tester) async {
      final repo = _FakeInsightsRepository()
        ..budgetOverride = const DiscoveryBudgetOverview(
          providers: [
            DiscoveryProviderBudget(
              provider: 'google_places',
              enabled: true,
              budgetFieldsKnown: false,
            ),
          ],
        );
      await tester.pumpWidget(
        _harness(repo, const [Perm.discoveryView, Perm.discoveryManage]),
      );
      await tester.pumpAndSettle();
      final button = tester.widget<TextButton>(
        find.byKey(const Key('discovery-budget-edit-google_places')),
      );
      expect(button.onPressed, isNull);
      expect(find.textContaining('incomplete'), findsOneWidget);
    });

    testWidgets('edit saves full replacement after step-up retry once', (
      tester,
    ) async {
      final repo = _FakeInsightsRepository()..stepUpOnce = true;
      final profile = _FakeProfileRepository();
      await tester.pumpWidget(
        _harness(repo, const [
          Perm.discoveryView,
          Perm.discoveryManage,
        ], profile: profile),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('discovery-budget-edit-google_places')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('discovery-budget-daily-cap')),
        '750',
      );
      await tester.tap(find.byKey(const Key('discovery-budget-save')));
      await tester.pumpAndSettle();
      // Step-up prompt appears; confirm with a password.
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('stepup-password')),
        'correct horse',
      );
      await tester.tap(find.byKey(const Key('stepup-confirm')));
      await tester.pumpAndSettle();
      expect(profile.stepUpCalls, 1);
      expect(repo.updates, hasLength(2));
      expect(repo.updates.first.$1, 'google_places');
      expect(repo.updates.last.$2.dailyUnitCap, 750);
      expect(repo.updates.last.$2.monthlyUnitCap, isNull);
      expect(repo.updates.last.$2.unitCostMicros, 17000);
      expect(find.textContaining('budget updated'), findsOneWidget);
    });

    testWidgets('server refusal is shown verbatim, no refresh', (tester) async {
      final repo = _FakeInsightsRepository()
        ..updateFailure = const ValidationFailure(
          'daily_unit_cap must be between 1 and 10000000',
        );
      await tester.pumpWidget(
        _harness(repo, const [Perm.discoveryView, Perm.discoveryManage]),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('discovery-budget-edit-google_places')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discovery-budget-save')));
      await tester.pumpAndSettle();
      expect(
        find.text('daily_unit_cap must be between 1 and 10000000'),
        findsOneWidget,
      );
      expect(repo.budgetCalls, 1);
    });

    testWidgets('ambiguous save failure reloads and stays stale on failure', (
      tester,
    ) async {
      final repo = _FakeInsightsRepository()
        ..failBudgetRefresh = true
        ..updateFailure = const NetworkFailure('connection lost');
      await tester.pumpWidget(
        _harness(repo, const [Perm.discoveryView, Perm.discoveryManage]),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('discovery-budget-edit-google_places')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discovery-budget-save')));
      await tester.pumpAndSettle();
      // Reload was attempted after the ambiguous failure...
      expect(repo.budgetCalls, 2);
      // ...and because it failed, data is stale and edit is off.
      expect(find.textContaining('Refresh failed'), findsOneWidget);
      final button = tester.widget<TextButton>(
        find.byKey(const Key('discovery-budget-edit-google_places')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('failed budget refresh marks data stale, edit disabled', (
      tester,
    ) async {
      final repo = _FakeInsightsRepository()..failBudgetRefresh = true;
      const keys = [Perm.discoveryView, Perm.discoveryManage];
      await tester.pumpWidget(_harness(repo, keys));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_harness(repo, keys, epoch: 1));
      await tester.pumpAndSettle();
      expect(repo.budgetCalls, 2);
      expect(find.textContaining('Refresh failed'), findsOneWidget);
      expect(find.textContaining('budget refresh exploded'), findsOneWidget);
      final button = tester.widget<TextButton>(
        find.byKey(const Key('discovery-budget-edit-google_places')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('failed ledger load-more keeps retry affordance', (
      tester,
    ) async {
      final repo = _FakeInsightsRepository()
        ..fullLedgerPage = true
        ..failLedgerLoadMore = true;
      await tester.pumpWidget(
        _harness(repo, const [Perm.discoveryView], ledger: true),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await tester.ensureVisible(find.textContaining('Show more'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Show more'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(
        find.byKey(const Key('discovery-ledger-load-more')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discovery-ledger-load-more')));
      await tester.pumpAndSettle();
      expect(find.textContaining('ledger page exploded'), findsOneWidget);
      // Retry path survives: limit did not advance on failure.
      expect(
        find.byKey(const Key('discovery-ledger-load-more')),
        findsOneWidget,
      );
    });

    testWidgets('tiny positive unit price never renders as zero', (
      tester,
    ) async {
      final repo = _FakeInsightsRepository()
        ..budgetOverride = const DiscoveryBudgetOverview(
          providers: [
            DiscoveryProviderBudget(
              provider: 'geoapify',
              configured: true,
              enabled: true,
              unitCostMicros: 30,
              dailyEstimatedCostMicros: 30,
              budgetFieldsKnown: true,
            ),
          ],
        );
      await tester.pumpWidget(_harness(repo, const [Perm.discoveryView]));
      await tester.pumpAndSettle();
      expect(find.text(r'$0.00003 / unit'), findsOneWidget);
      expect(find.text(r'$0.0000'), findsNothing);
    });

    testWidgets('ledger shows blocked reason and not-priced cost', (
      tester,
    ) async {
      final repo = _FakeInsightsRepository();
      await tester.pumpWidget(
        _harness(repo, const [Perm.discoveryView], ledger: true),
      );
      await tester.pumpAndSettle();
      expect(repo.ledgerCalls, 1);
      expect(find.textContaining('Blocked budget'), findsOneWidget);
      expect(find.textContaining('Daily cap'), findsOneWidget);
      expect(find.textContaining('Not priced'), findsOneWidget);
      expect(find.textContaining('Austin bakeries'), findsWidgets);
    });
  });
}
