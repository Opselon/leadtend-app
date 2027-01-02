// Large-text layout on the remaining unprobed dialog class:
// the registered-business dialogs (customer), the content-admin
// dialogs (staff, permission-gated) and the BI dashboard/report/
// KPI dialogs (staff, permission-gated). Denominator by grep for
// showDialog over lib/features/content_business and
// lib/features/crm_bi: 8 + 8 + 7 = 23 call sites, deduplicated
// to 24 surfaces — prefilled edit variants of the business,
// article, feed, dashboard, report and KPI forms are separate
// surfaces from their create variants, while the shared record-
// detail dialog (article/feed) and the shared confirmDialog
// delete confirms (already probed in earlier dialog files) are
// counted once / excluded. The explore bookmarks clear-all and
// intelligence save-view dialogs were already probed
// (public_guest_dialogs_large_text,
// auth_system_pages_large_text), as were the services sort menu
// and the shell More sheet (public_guest_dialogs_large_text).
//
// Register/edit business, invite team member, business settings,
// registration documents, directory profile, business team,
// business details; new/edit article, article record detail,
// add/edit RSS feed, feed ingestion history, verification
// detail, document review, verification decision note; create/
// edit KPI, create/edit dashboard, dashboard detail, create/edit
// report.
//
// 24 surfaces x 6 checks = 144 checks (360dp at 1.3x/2.0x light
// and dark, 1280dp at 2.0x dark, tap-target and labeled-target
// guidelines at 360dp 1.3x). Each surface is opened through its
// real production control on its real page and proven by a
// content marker inside the dialog.
//
// Fixture rows are test-only (example.com people, long business
// and record names so wrapping is exercised); no real customer
// data and no network — every repository/provider is overridden.
// Dependencies: the businesses, content-admin and BI pages plus
// their repositories.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/businesses_page.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/content_admin_page.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';
import 'package:leadtend_app/features/crm_bi/domain/repositories/bi_repository.dart';
import 'package:leadtend_app/features/crm_bi/presentation/pages/bi_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

const _longBusiness = 'Example International Business Services Limited';
const _longArticle =
    'How qualified local businesses without a website win their '
    'first online customers';
const _longFeed = 'Example industry news and managed services updates';

const _permissions = [
  Perm.customerBusinessesView,
  Perm.customerBusinessesManage,
  Perm.customerB2bView,
  Perm.customerB2bManage,
  Perm.contentArticlesView,
  Perm.contentArticlesManage,
  Perm.contentArticlesPublish,
  Perm.contentArticlesModerate,
  Perm.contentRssView,
  Perm.contentRssManage,
  Perm.businessVerificationView,
  Perm.businessVerificationManage,
  Perm.kpiView,
  Perm.kpiManage,
  Perm.usageView,
];

Capabilities _caps() => Capabilities(
  roleKey: 'customer',
  roleName: 'Customer',
  permissions: [
    for (final key in _permissions) GrantedPermission(key: key, scope: 'own'),
  ],
);

const _session = Session(
  user: AppUser(
    id: 'user-1',
    email: 'customer.with.a.long.address@example.com',
    displayName: 'Example Customer With A Long Display Name',
    emailVerified: true,
  ),
  workspace: Workspace(
    id: 'workspace-1',
    name: _longBusiness,
    slug: 'example-international-business-services',
  ),
  role: 'owner',
  roleKey: 'customer',
  roleName: 'Customer',
  capabilities: Capabilities(
    roleKey: 'customer',
    roleName: 'Customer',
    permissions: [],
  ),
);

const _business = <String, Object?>{
  'id': 'biz-1',
  'name': _longBusiness,
  'legal_name': '$_longBusiness GmbH',
  'industry': 'Professional services and business consulting',
  'category': 'Business consulting and managed services',
  'country': 'Germany',
  'city': 'Berlin',
  'address': 'Example Street 123, 10115 Berlin, Germany',
  'email': 'hello.with.a.long.address@example.com',
  'phone': '+49 30 0000000',
  'website': 'https://example.com/business-services',
  'registration_number': 'HRB-EXAMPLE-123456',
  'status': 'verified',
  'onboarding_percent': 72,
  'missing_steps': ['Add a public directory headline'],
  'member_count': 3,
  'document_count': 2,
  'my_role': 'owner',
  'verification_note':
      'Registration documents were reviewed and accepted by the '
      'verification team.',
  'description':
      'Example business description that is long enough to wrap '
      'across several lines at large text sizes.',
  'settings': {
    'timezone': 'Europe/Berlin',
    'currency': 'EUR',
    'email_notifications': true,
  },
};

const _document = <String, Object?>{
  'id': 'doc-1',
  'filename': 'commercial-registration-certificate-example.pdf',
  'kind': 'registration_certificate',
  'status': 'pending_review',
  'review_note': 'Awaiting staff review of the registration number',
  'content_type': 'application/pdf',
};

final class _ContentBusiness implements ContentBusinessRepository {
  @override
  Future<Result<JsonMap>> businesses({String? q, String? status}) async =>
      const Ok({
        'items': [_business],
        'total': 1,
      });

  @override
  Future<Result<JsonMap>> businessStats() async => const Ok({
    'businesses_total': 1,
    'businesses_verified': 1,
    'businesses_pending_verification': 0,
    'businesses_draft': 0,
    'businesses_rejected': 0,
    'businesses_suspended': 0,
    'onboarding_complete': 0,
    'documents_pending': 1,
    'invitations_pending': 1,
  });

  @override
  Future<Result<JsonMap>> myInvitations() async =>
      const Ok({'items': <Object?>[], 'total': 0});

  @override
  Future<Result<JsonMap>> businessMembers(String id) async => const Ok({
    'items': [
      {
        'id': 'member-1',
        'display_name': 'Example Customer With A Long Display Name',
        'email': 'customer.with.a.long.address@example.com',
        'role': 'owner',
      },
      {
        'id': 'member-2',
        'display_name': 'Example Operations Manager With A Long Name',
        'email': 'operations.manager.with.a.long.address@example.com',
        'role': 'admin',
      },
    ],
    'total': 2,
  });

  @override
  Future<Result<JsonMap>> businessInvitations(String id) async => const Ok({
    'items': [
      {
        'id': 'invite-1',
        'email': 'invited.teammate.with.a.long.address@example.com',
        'role': 'member',
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> businessDocuments(String id) async => const Ok({
    'items': [_document],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> verificationEvents(String id) async => const Ok({
    'items': [
      {
        'id': 'event-1',
        'decision': 'verified',
        'note': 'Documents matched the public registration record.',
        'created_at': '2026-12-20T10:00:00Z',
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> articles({
    String? q,
    String? status,
    String? moderationStatus,
  }) async => const Ok({
    'items': [
      {
        'id': 'article-1',
        'title': _longArticle,
        'category': 'guides',
        'status': 'published',
        'moderation_status': 'pending',
        'source': 'staff',
        'view_count': 1234,
        'featured': true,
        'excerpt':
            'A practical guide for local businesses that need a '
            'website, a CRM and their first online customers.',
        'body':
            'Example article body that is long enough to wrap '
            'across several lines inside the record detail dialog '
            'at accessibility text sizes on a narrow phone.',
        'tags': ['websites', 'crm', 'local-business'],
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> article(String id) async => const Ok({
    'id': 'article-1',
    'title': _longArticle,
    'status': 'published',
    'moderation_status': 'pending',
    'moderation_note': 'Waiting for a moderator to review the claims.',
    'category': 'guides',
    'slug': 'qualified-local-businesses-without-a-website',
    'source': 'staff',
    'author_name': 'Example Editorial Team Member',
    'featured': true,
    'view_count': 1234,
    'reading_minutes': 6,
    'tags': ['websites', 'crm', 'local-business'],
    'excerpt':
        'A practical guide for local businesses that need a '
        'website, a CRM and their first online customers.',
    'body':
        'Example article body that is long enough to wrap across '
        'several lines inside the record detail dialog at '
        'accessibility text sizes on a narrow phone.',
    'seo_title': '$_longArticle | LeadTend guides',
    'seo_description':
        'How a qualified local business without a website can '
        'win its first online customers with a managed website.',
    'created_at': '2026-12-20T10:00:00Z',
    'updated_at': '2026-12-21T10:00:00Z',
  });

  @override
  Future<Result<JsonMap>> rssFeeds() async => const Ok({
    'items': [
      {
        'id': 'feed-1',
        'name': _longFeed,
        'url': 'https://example.com/industry-news/feed.xml',
        'category': 'industry-news',
        'health_status': 'healthy',
        'article_count': 42,
        'consecutive_failures': 0,
        'poll_interval_minutes': 60,
        'enabled': true,
        'auto_publish': false,
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> feedRuns(String id) async => const Ok({
    'items': [
      {
        'id': 'run-1',
        'started_at': '2026-12-28T10:00:00Z',
        'trigger': 'scheduled',
        'status': 'completed',
        'items_inserted': 3,
        'items_updated': 1,
        'items_skipped': 12,
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> contentStats() async => const Ok({
    'articles_total': 175,
    'articles_published': 160,
    'articles_draft': 10,
    'articles_pending_moderation': 5,
    'total_views': 98765,
    'feeds_total': 3,
    'feeds_failing': 0,
    'items_ingested_7d': 21,
  });

  @override
  Future<Result<JsonMap>> verificationQueue({String? status}) async =>
      const Ok({
        'items': [_business],
        'total': 1,
      });

  @override
  Future<Result<JsonMap>> verificationBusiness(String id) async =>
      const Ok(_business);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _Bi implements BiRepository {
  @override
  Future<Result<List<BiMetric>>> metrics() async => const Ok([
    BiMetric({
      'key': 'leads_created',
      'label': 'Leads created in the selected period',
      'source': 'public.leads.created_at',
      'kind': 'period',
      'category': 'sales',
      'calculation': 'count in period',
      'dimensions': ['day'],
    }),
    BiMetric({
      'key': 'leads_won',
      'label': 'Leads won in the selected period',
      'source': 'public.leads.won_at',
      'kind': 'period',
      'category': 'sales',
      'calculation': 'count in period',
      'dimensions': ['day'],
    }),
  ]);

  @override
  Future<Result<List<KpiValue>>> kpiValues() async => const Ok([
    KpiValue({
      'definition': {
        'id': 'kpi-1',
        'key': 'qualified_lead_conversion_rate',
        'name': 'Qualified lead conversion rate (30 days)',
        'description':
            'Share of qualified leads that became paying customers '
            'inside the selected period.',
        'unit': '%',
        'target_value': 25.0,
        'warning_threshold': 15.0,
        'period_days': 30,
        'is_active': true,
        'direction': 'higher_better',
        'formula': {
          'numerator': 'leads_won',
          'denominator': 'leads_created',
          'scale': 100.0,
        },
      },
      'value': 18.5,
      'previous_value': 15.0,
      'delta_pct': 23.3,
      'data_status': 'ok',
      'target_status': 'below_target',
      'sample_size': 1200,
    }),
  ]);

  @override
  Future<Result<KpiDefinitionList>> kpiDefinitions() async => const Ok(
    KpiDefinitionList({
      'total': 1,
      'items': [
        {
          'id': 'kpi-1',
          'key': 'qualified_lead_conversion_rate',
          'name': 'Qualified lead conversion rate (30 days)',
          'description':
              'Share of qualified leads that became paying '
              'customers inside the selected period.',
          'unit': '%',
          'target_value': 25.0,
          'warning_threshold': 15.0,
          'period_days': 30,
          'is_active': true,
          'direction': 'higher_better',
          'formula': {
            'numerator': 'leads_won',
            'denominator': 'leads_created',
            'scale': 100.0,
          },
        },
      ],
    }),
  );

  @override
  Future<Result<List<KpiLibraryItem>>> library() async => const Ok([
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
  Future<Result<List<BiDashboard>>> dashboards() async => const Ok([
    BiDashboard({
      'id': 'dash-1',
      'name': 'Sales overview for qualified leads without a website',
      'visibility': 'workspace',
      'layout': {
        'metric_keys': ['leads_created', 'leads_won'],
      },
      'filters': {'status': 'qualified'},
      'owner_user_id': 'user-1',
      'created_at': '2026-12-20T10:00:00Z',
      'updated_at': '2026-12-21T10:00:00Z',
    }),
  ]);

  @override
  Future<Result<BiDashboard>> dashboard(String id) async => const Ok(
    BiDashboard({
      'id': 'dash-1',
      'name': 'Sales overview for qualified leads without a website',
      'visibility': 'workspace',
      'layout': {
        'metric_keys': ['leads_created', 'leads_won'],
      },
      'filters': {'status': 'qualified'},
      'owner_user_id': 'user-1',
      'created_at': '2026-12-20T10:00:00Z',
      'updated_at': '2026-12-21T10:00:00Z',
    }),
  );

  @override
  Future<Result<List<BiReport>>> reports() async => const Ok([
    BiReport({
      'id': 'rep-1',
      'name': 'Weekly qualified leads and conversion summary',
      'metric_keys': ['leads_created', 'leads_won'],
      'period_days': 7,
      'format': 'xlsx',
      'schedule_cron': '0 6 * * 1',
      'visibility': 'private',
      'is_active': true,
    }),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _app(Widget page, {required bool light, required double scale}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(_session),
      capabilitiesProvider.overrideWithValue(_caps()),
      contentBusinessRepositoryProvider.overrideWithValue(_ContentBusiness()),
      biRepositoryProvider.overrideWithValue(_Bi()),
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

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 250)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(360, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Rows below a summary section are built lazily by the page
  // sliver list; scroll until the control exists.
  for (var i = 0; i < 8 && finder.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 400));
  }
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder.first, warnIfMissed: false);
  await _settle(tester);
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

Future<void> _tapContaining(WidgetTester tester, String text) =>
    _tap(tester, find.textContaining(text));

Future<void> _tapTooltip(WidgetTester tester, String tooltip) =>
    _tap(tester, find.byTooltip(tooltip));

typedef _Surface = ({
  Widget Function() page,
  Future<void> Function(WidgetTester tester) open,
  String marker,
});

void main() {
  setUpAll(loadGoldenFonts);

  final surfaces = <String, _Surface>{
    'register business dialog': (
      page: BusinessesPage.new,
      open: (t) => _tapText(t, 'Register'),
      marker: 'Register business',
    ),
    'edit business dialog': (
      page: BusinessesPage.new,
      open: (t) => _tapText(t, 'Edit'),
      marker: 'Edit business',
    ),
    'invite team member dialog': (
      page: BusinessesPage.new,
      open: (t) => _tapText(t, 'Invite team'),
      marker: 'Invite team member',
    ),
    'business settings dialog': (
      page: BusinessesPage.new,
      open: (t) => _tapText(t, 'Settings'),
      marker: 'Save settings',
    ),
    'registration documents dialog': (
      page: BusinessesPage.new,
      open: (t) => _tapText(t, 'Documents'),
      marker: 'Registration documents',
    ),
    'directory profile dialog': (
      page: BusinessesPage.new,
      open: (t) => _tapText(t, 'Directory profile'),
      marker: 'Leave unchanged',
    ),
    'business team dialog': (
      page: BusinessesPage.new,
      open: (t) => _tapText(t, 'Team'),
      marker: 'Business team',
    ),
    'business details dialog': (
      page: BusinessesPage.new,
      open: (t) => _tapText(t, 'Details'),
      marker: 'Members',
    ),
    'new article dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapText(t, 'New article'),
      marker: 'Featured articles lead the public list.',
    ),
    'edit article dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapTooltip(t, 'Edit'),
      marker: 'Edit article',
    ),
    'article record detail dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapContaining(t, 'How qualified local businesses'),
      marker: 'Moderation: pending',
    ),
    'add rss feed dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapText(t, 'Add feed'),
      marker: 'Add RSS feed',
    ),
    'edit rss feed dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapTooltip(t, 'Edit feed'),
      marker: 'Edit RSS feed',
    ),
    'feed ingestion history dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapTooltip(t, 'Ingestion history'),
      marker: '— history',
    ),
    'verification detail dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapTooltip(t, 'View detail'),
      marker: 'Legal name:',
    ),
    'document review dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapTooltip(t, 'Review documents'),
      marker: 'commercial-registration-certificate-example.pdf',
    ),
    'verification decision dialog': (
      page: ContentAdminPage.new,
      open: (t) => _tapTooltip(t, 'Verify'),
      marker: 'Decision: verified',
    ),
    'create kpi dialog': (
      page: BiPage.new,
      open: (t) => _tapText(t, 'Create KPI'),
      marker: 'Key (lowercase, underscores)',
    ),
    'edit kpi dialog': (
      page: BiPage.new,
      open: (t) => _tapTooltip(t, 'Edit KPI'),
      marker: 'Description (optional)',
    ),
    'create dashboard dialog': (
      page: BiPage.new,
      open: (t) async {
        await _tapText(t, 'Dashboards');
        await _tapText(t, 'Create');
      },
      marker: 'Create dashboard',
    ),
    'edit dashboard dialog': (
      page: BiPage.new,
      open: (t) async {
        await _tapText(t, 'Dashboards');
        await _tapTooltip(t, 'Edit dashboard');
      },
      marker: 'Edit dashboard',
    ),
    'dashboard detail dialog': (
      page: BiPage.new,
      open: (t) async {
        await _tapText(t, 'Dashboards');
        await _tapTooltip(t, 'View dashboard');
      },
      marker: 'Visibility: Workspace (shared)',
    ),
    'create report dialog': (
      page: BiPage.new,
      open: (t) async {
        await _tapText(t, 'Reports');
        await _tapText(t, 'Create');
      },
      marker: 'Create report',
    ),
    'edit report dialog': (
      page: BiPage.new,
      open: (t) async {
        await _tapText(t, 'Reports');
        await _tapTooltip(t, 'Edit report');
      },
      marker: 'Edit report',
    ),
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
                _app(entry.value.page(), light: light, scale: scale),
              );
              await entry.value.open(tester);
              expect(
                find.textContaining(entry.value.marker),
                findsWidgets,
                reason: '${entry.key} marker not rendered',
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
          _app(entry.value.page(), light: false, scale: 2),
          size: const Size(1280, 1000),
        );
        await entry.value.open(tester);
        expect(find.textContaining(entry.value.marker), findsWidgets);
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, _app(entry.value.page(), light: true, scale: 1.3));
        await entry.value.open(tester);
        expect(find.textContaining(entry.value.marker), findsWidgets);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
