@Tags(['golden'])
library;

// Golden screenshots of the staff pipeline in its honest empty state.
// Pipeline rows are authenticated staff data, so screenshots must never
// invent them; the fake repository returns real empty pages.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/repositories/pipeline_repository.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/pipeline_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyPipelineRepository implements PipelineRepository {
  @override
  Future<Result<Page<Opportunity>>> opportunities({
    String? search,
    String? stageId,
    String? status,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<List<PipelineStage>>> stages() async => const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/pipeline',
    routes: [
      GoRoute(
        path: '/crm/pipeline',
        builder: (_, _) => const Scaffold(body: PipelinePage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      pipelineRepositoryProvider.overrideWithValue(_EmptyPipelineRepository()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.opportunitiesView, scope: 'all'),
            GrantedPermission(key: Perm.opportunitiesCreate, scope: 'all'),
            GrantedPermission(key: Perm.pipelineStagesView, scope: 'all'),
            GrantedPermission(key: Perm.pipelineStagesManage, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      routerConfig: router,
    ),
  );
}

void main() {
  setUpAll(loadGoldenFonts);

  Future<void> shot(
    WidgetTester tester,
    String name, {
    required Size size,
    required bool light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(light: light));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('No opportunities'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('pipeline empty light mobile', (tester) async {
    await shot(
      tester,
      'pipeline-empty-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('pipeline empty dark desktop', (tester) async {
    await shot(
      tester,
      'pipeline-empty-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
}
