@Tags(['golden'])
library;

// Golden screenshots of the wave 44 lead intelligence & sharing
// sections with OpenAPI-shaped fixture data (tests only).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_leads/data/models/lead_models.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_intelligence_sections.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

const _leadId = '11111111-1111-4111-8111-111111111111';

final class _FakeRepo extends Fake implements LeadsRepository {
  @override
  Future<Result<NextBestAction>> nextBestAction(String id) async => Ok(
    LeadModels.nextBestAction({
      'lead_id': _leadId,
      'stage': 'ready_to_contact',
      'code': 'call_owner',
      'title': 'Call the owner',
      'detail': 'No contact in 7 days',
      'priority': 'high',
      'due_at': '2026-12-30T09:00:00Z',
    }),
  );

  @override
  Future<Result<ShareableAnalysisLink?>> shareableAnalysis(String id) async =>
      Ok(
        LeadModels.shareableAnalysis({
          'item': {
            'id': 'link-1',
            'lead_id': _leadId,
            'status': 'active',
            'url_path': null,
            'generated_at': '2026-12-29T08:00:00Z',
            'expires_at': '2027-01-28T08:00:00Z',
            'version': 2,
            'ai_status': 'generated',
            'generating': false,
            'view_count': 3,
            'last_viewed_at': '2026-12-29T08:30:00Z',
          },
        }),
      );

  @override
  Future<Result<LeadAnalysisCoverage?>> analysisCoverage(String id) async => Ok(
    LeadModels.analysisCoverage({
      'item': {
        'lead_id': _leadId,
        'status': 'complete',
        'analysis_version': 'v3',
        'priority': 5,
        'attempts': 1,
        'max_attempts': 3,
        'completeness': {
          'complete': true,
          'sections_ok': 6,
          'sections_total': 6,
        },
        'ai_status': 'generated',
        'ai_model': 'fixture-model',
        'has_report': true,
        'completed_at': '2026-12-29T08:00:00Z',
        'updated_at': '2026-12-29T08:00:00Z',
        'trace': <Object?>[],
      },
    }),
  );
}

Widget _harness({required bool light}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      leadsRepositoryProvider.overrideWithValue(_FakeRepo()),
      sessionProvider.overrideWithValue(null),
    ],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: const [
            LeadIntelligenceSections(
              leadId: _leadId,
              capabilities: Capabilities(
                roleKey: 'staff',
                roleName: 'Staff',
                permissions: [
                  GrantedPermission(key: Perm.intelligenceView, scope: 'all'),
                  GrantedPermission(key: Perm.leadsShareAnalysis, scope: 'all'),
                  GrantedPermission(key: Perm.aiAnalysisView, scope: 'all'),
                  GrantedPermission(
                    key: Perm.analysisCoverageManage,
                    scope: 'all',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
    expect(find.text('Next best action'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('lead intelligence light mobile', (tester) async {
    await shot(
      tester,
      'lead-intelligence-mobile-light',
      size: const Size(430, 1600),
      light: true,
    );
  });
  testWidgets('lead intelligence dark desktop', (tester) async {
    await shot(
      tester,
      'lead-intelligence-desktop',
      size: const Size(1280, 1400),
      light: false,
    );
  });
}
