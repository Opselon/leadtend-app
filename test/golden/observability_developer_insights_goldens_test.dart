@Tags(['golden'])
library;

// Golden screenshots for the observability tab and the developer
// docs & usage section, honest-empty state: no alerts, no RED
// traffic, no gauges, no API keys yet — exactly what a fresh
// platform answers. Reason: visual regression + screenshot
// defect hunt for the new surfaces in light-mobile and
// dark-desktop. Dependencies: counting-free fakes below,
// golden_fonts harness. No secret or staff data in fixtures.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/observability_tab.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/developer_insights_section.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_operations_repository.dart';
import '../support/golden_fonts.dart';

final class _EmptyProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() async => const Ok(
    DeveloperDocs(
      apiVersion: 'v1',
      versionDate: '2026-01-15',
      basePath: '/api/public/v1',
      authentication: 'Send the key as a bearer token.',
      versioningPolicy: 'Path version is pinned to the contract date.',
      deprecationPolicy: 'Sunset at least 90 days out.',
      rateLimitPolicy: 'Per-key limit, default 600 per minute.',
      webhookSigning: 'HMAC-SHA256 over timestamp and raw body.',
      webhookRetryPolicy: 'Retries with backoff, then dead-letters.',
      scopes: [
        DeveloperScopeDoc(
          key: 'leads:read',
          description: 'List and read leads in the workspace',
        ),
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
      publicApiEnabled: false,
    ),
  );

  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) async =>
      Ok(DeveloperUsage(windowDays: days, items: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

const _emptySummary = ObservabilitySummary(
  sloTargetPercent: 99.9,
  windows: [
    SloWindow(window: '1h', requests: 0, errors: 0),
    SloWindow(window: '24h', requests: 0, errors: 0),
    SloWindow(window: '30d', requests: 0, errors: 0),
  ],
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
);

Capabilities _caps(String key) => Capabilities(
  roleKey: 'staff',
  roleName: 'Staff',
  permissions: [GrantedPermission(key: key, scope: 'all')],
);

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('observability honest-empty light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = LtTheme.light();
    final repo = FakeOperationsRepository()
      ..observabilityResult = const Ok(_emptySummary);
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          operationsRepositoryProvider.overrideWithValue(repo),
          capabilitiesProvider.overrideWithValue(_caps(Perm.observabilityView)),
        ],
        child: MaterialApp(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          home: const Scaffold(body: ObservabilityTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('No alerts recorded'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/observability-empty-mobile-light.png'),
    );
  });

  testWidgets('developer insights honest-empty dark desktop', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = LtTheme.dark();
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          profileRepositoryProvider.overrideWithValue(
            _EmptyProfileRepository(),
          ),
          capabilitiesProvider.overrideWithValue(_caps(Perm.developerView)),
        ],
        child: MaterialApp(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: DeveloperInsightsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('No API keys yet'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/developer-insights-empty-desktop-dark.png'),
    );
  });
}
