@Tags(['golden'])
library;

// Golden screenshots of the wave 53 decision-maker card (contact
// detail, light mobile) and forecast card (opportunity detail,
// dark desktop) with fixture data (tests only). Both show the
// honest not-reported state: the plain responses do not carry
// these values.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_detail_pages.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/repositories/pipeline_repository.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/opportunity_detail_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FakeDirectoryRepository implements DirectoryRepository {
  @override
  Future<Result<DirectoryContact>> contact(String id) async => const Ok(
    DirectoryContact(
      id: 'contact-1',
      fullName: 'Ada Lovelace',
      jobTitle: 'Operations Manager',
      accountName: 'Analytical Engines Ltd',
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakePipelineRepository implements PipelineRepository {
  @override
  Future<Result<Opportunity>> opportunity(String id) async => const Ok(
    Opportunity(
      id: 'opp-1',
      stageId: 'stage-1',
      name: 'Website rebuild',
      status: 'open',
      accountName: 'Analytical Engines Ltd',
      amountUsd: 2500,
    ),
  );

  @override
  Future<Result<List<OpportunityHistoryEntry>>> opportunityHistory(
    String id,
  ) async => const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('decision maker card light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = LtTheme.light();
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          directoryRepositoryProvider.overrideWithValue(
            _FakeDirectoryRepository(),
          ),
          capabilitiesProvider.overrideWithValue(
            const Capabilities(
              roleKey: 'staff',
              roleName: 'Staff',
              permissions: [
                GrantedPermission(key: Perm.contactsUpdate, scope: 'all'),
              ],
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const Scaffold(
                  body: ContactDetailPage(contactId: 'contact-1'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('decision-maker-edit')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Decision maker'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/decision-maker-mobile-light.png'),
    );
  });

  testWidgets('forecast card dark desktop', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = LtTheme.dark();
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          pipelineRepositoryProvider.overrideWithValue(
            _FakePipelineRepository(),
          ),
          capabilitiesProvider.overrideWithValue(
            const Capabilities(
              roleKey: 'staff',
              roleName: 'Staff',
              permissions: [
                GrantedPermission(key: Perm.opportunitiesUpdate, scope: 'all'),
              ],
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const Scaffold(
                  body: OpportunityDetailPage(opportunityId: 'opp-1'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('forecast-edit')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Forecast'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/forecast-desktop-dark.png'),
    );
  });
}
