// Large-text layout on the high-traffic staff surfaces (CRM
// dashboard, leads, pipeline, analytics, operations): each page must
// render without overflow at accessibility text sizes on a narrow
// phone and on desktop, in both themes, and pass the tap-target and
// labeled-target guidelines.
//
// Fixture rows are test-only (example.com businesses with long names
// so wrapping is exercised); no real customer data. Dependencies: the
// pages under test plus their FutureProviders, overridden here so no
// network or repository is touched. Staff modules render only under
// the granted permission keys, mirroring /permissions/me.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';
import 'package:leadtend_app/features/crm_analytics/presentation/controllers/analytics_controller.dart';
import 'package:leadtend_app/features/crm_analytics/presentation/pages/analytics_page.dart';
import 'package:leadtend_app/features/crm_dashboard/domain/entities/crm_dashboard.dart';
import 'package:leadtend_app/features/crm_dashboard/presentation/controllers/crm_dashboard_controller.dart';
import 'package:leadtend_app/features/crm_dashboard/presentation/pages/crm_dashboard_page.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/controllers/pipeline_controller.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/pipeline_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

Lead _lead() => const Lead(
  JsonRecord({
    'id': 'lead-1',
    'business_name': 'Example International Business Services Limited',
    'status': 'qualified',
    'segment': 'professional_services',
    'category': 'Business consulting and managed services',
    'city': 'Berlin',
    'country_code': 'DE',
    'email': 'hello@example.com',
    'website_status': 'no_website',
    'rating': 4.6,
    'review_count': 128,
    'proposed_price_usd': 790,
    'success_probability': 65,
    'created_at': '2026-12-01T00:00:00Z',
    'updated_at': '2026-12-01T00:00:00Z',
  }),
);

const _stage = PipelineStage(
  id: 'stage-1',
  name: 'Qualified and awaiting proposal review',
  position: 1,
);

const _opportunity = Opportunity(
  id: 'opp-1',
  stageId: 'stage-1',
  name: 'Managed website and CRM onboarding for example business',
  status: 'open',
  accountName: 'Example International Business Services Limited',
  leadBusinessName: 'Example International Business Services Limited',
  amountUsd: 790,
  probabilityPercent: 65,
);

CrmTask _task() => const CrmTask(
  JsonRecord({
    'id': 'task-1',
    'title': 'Follow up with example business about onboarding proposal',
    'notes': 'Confirm decision maker and preferred start date',
    'due_at': '2027-02-01T10:00:00Z',
    'created_at': '2026-12-01T00:00:00Z',
  }),
);

Widget _app(Widget page, {required bool light, required double scale}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.dashboardView, scope: 'all'),
            GrantedPermission(key: Perm.leadsView, scope: 'all'),
            GrantedPermission(key: Perm.leadsCreate, scope: 'all'),
            GrantedPermission(key: Perm.leadsBulkAssign, scope: 'all'),
            GrantedPermission(key: Perm.leadsBulkTag, scope: 'all'),
            GrantedPermission(key: Perm.leadsBulkUpdate, scope: 'all'),
            GrantedPermission(key: Perm.leadsImport, scope: 'all'),
            GrantedPermission(key: Perm.leadsDuplicatesView, scope: 'all'),
            GrantedPermission(key: Perm.opportunitiesView, scope: 'all'),
            GrantedPermission(key: Perm.opportunitiesCreate, scope: 'all'),
            GrantedPermission(key: Perm.pipelineStagesView, scope: 'all'),
            GrantedPermission(key: Perm.pipelineStagesManage, scope: 'all'),
            GrantedPermission(key: Perm.analyticsView, scope: 'all'),
            GrantedPermission(key: Perm.revenueView, scope: 'all'),
            GrantedPermission(key: Perm.tasksView, scope: 'all'),
            GrantedPermission(key: Perm.tasksCreate, scope: 'all'),
            GrantedPermission(key: Perm.tasksComplete, scope: 'all'),
            GrantedPermission(key: Perm.tasksUpdate, scope: 'all'),
            GrantedPermission(key: Perm.tasksDelete, scope: 'all'),
            GrantedPermission(key: Perm.aiEngineView, scope: 'all'),
            GrantedPermission(key: Perm.auditLogsView, scope: 'all'),
          ],
        ),
      ),
      crmSummaryProvider.overrideWith(
        (ref) async => const CrmSummary({
          'total_leads': 20600,
          'pipeline_value_usd': 125000,
          'overdue_tasks': 3,
          'upcoming_tasks': 12,
          'by_status': [
            {'status': 'qualified', 'count': 4200},
            {'status': 'follow_up', 'count': 3100},
          ],
          'by_segment': [
            {'segment': 'professional_services', 'count': 5200},
          ],
          'by_country': [
            {'country': 'Germany', 'count': 8400},
          ],
        }),
      ),
      crmPipelineProvider.overrideWith(
        (ref) async => (
          columns: const [
            PipelineColumn({
              'status': 'qualified',
              'count': 4200,
              'value_usd': 65000,
            }),
            PipelineColumn({
              'status': 'proposal',
              'count': 900,
              'value_usd': 60000,
            }),
          ],
          pipelineValueUsd: 125000,
        ),
      ),
      leadsProvider.overrideWith(
        (ref, query) async =>
            Page<Lead>(items: [_lead()], total: 1, limit: 50, offset: 0),
      ),
      opportunitiesProvider.overrideWith(
        (ref) async => const Page<Opportunity>(
          items: [_opportunity],
          total: 1,
          limit: 50,
          offset: 0,
        ),
      ),
      pipelineStagesProvider.overrideWith((ref) async => const [_stage]),
      executiveSummaryProvider.overrideWith(
        (ref) async => const ExecutiveSummary({
          'analyzed_leads': 15400,
          'enriched_leads': 12100,
          'awaiting_approval': 240,
          'do_not_contact_leads': 180,
          'lost_leads': 960,
          'close_rate_pct': 18.5,
          'leads_by_status': [
            {'key': 'qualified', 'count': 4200},
            {'key': 'follow_up', 'count': 3100},
          ],
        }),
      ),
      coverageProvider.overrideWith(
        (ref) async => const Coverage({
          'total_leads': 20600,
          'analyzed_leads': 15400,
          'analysis_coverage_pct': 74.8,
          'enriched_leads': 12100,
          'enrichment_coverage_pct': 58.7,
          'decision_maker_leads': 6900,
          'contactable_leads': 11200,
        }),
      ),
      funnelProvider.overrideWith(
        (ref, dimension) async => const [
          FunnelRow({'key': 'qualified', 'count': 4200}),
          FunnelRow({'key': 'proposal', 'count': 900}),
        ],
      ),
      revenueProvider.overrideWith(
        (ref) async => const {
          'total_revenue_usd': 48200,
          'monthly_recurring_usd': 7900,
          'paying_customers': 61,
        },
      ),
      tasksProvider.overrideWith(
        (ref) async =>
            Page<CrmTask>(items: [_task()], total: 1, limit: 50, offset: 0),
      ),
      aiEngineStatusProvider.overrideWith(
        (ref) async => const {'status': 'running', 'queued_jobs': 4},
      ),
      auditLogsProvider.overrideWith(
        (ref) async =>
            const Page<JsonRecord>(items: [], total: 0, limit: 50, offset: 0),
      ),
    ],
    child: MaterialApp(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      home: Scaffold(body: page),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  // Dashboard charts animate continuously, so settle never returns;
  // fixed pumps render the same layout deterministically.
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadGoldenFonts);

  final surfaces = <String, Widget Function()>{
    'crm dashboard': CrmDashboardPage.new,
    'leads': LeadsPage.new,
    'pipeline': PipelinePage.new,
    'analytics': AnalyticsPage.new,
    'operations': OperationsPage.new,
  };

  for (final entry in surfaces.entries) {
    group('${entry.key} at large text', () {
      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await _pump(
                tester,
                _app(entry.value(), light: light, scale: scale),
              );
              expect(
                tester.takeException(),
                isNull,
                reason: '${entry.key} overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await _pump(
          tester,
          _app(entry.value(), light: false, scale: 2),
          size: const Size(1280, 800),
        );
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, _app(entry.value(), light: true, scale: 1.3));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
