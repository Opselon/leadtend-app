// Large-text layout on the staff email templates, communication
// templates, email domain checks, CRM records, sender profiles,
// support inbox and content admin surfaces: each surface must
// render without overflow at accessibility text sizes on a narrow
// phone and on desktop, in both themes, and pass the tap-target
// and labeled-target guidelines. This completes the staff list
// surface probe; staff detail pages remain.
//
// Fixture rows are test-only (example.com businesses with long
// names so wrapping is exercised); no real customer data.
// Dependencies: the pages under test plus their repositories,
// overridden here so no network is touched. Staff modules render
// only under the granted permission keys, mirroring
// /permissions/me.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/content_admin_page.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/repositories/communication_templates_repository.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/pages/communication_templates_page.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/repositories/crm_completeness_repository.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/pages/crm_completeness_page.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/repositories/email_domain_checks_repository.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/pages/email_domain_checks_page.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/repositories/email_templates_repository.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/pages/email_templates_page.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/repositories/sender_profiles_repository.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/pages/sender_profiles_page.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_chat_repository.dart';
import 'package:leadtend_app/features/support/presentation/pages/chat_pages.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/golden_fonts.dart';
import '../support/phone_height_reveal.dart';

const _business = 'Example International Business Services Limited';

final class _FixtureEmailTemplatesRepository
    implements EmailTemplatesRepository {
  @override
  Future<Result<List<EmailTemplate>>> list() async => Ok([
    EmailTemplate(
      id: 'tpl-1',
      workspaceId: 'ws-1',
      name: 'Welcome and managed website onboarding for new customers',
      subject: 'Welcome to LeadTend, {{first_name}} — your next steps',
      body:
          'Hi {{first_name}}, welcome aboard. Here is how your '
          'managed website and CRM onboarding will proceed.',
      variables: const ['first_name'],
      isActive: true,
      updatedAt: DateTime.utc(2026, 12, 28),
    ),
    EmailTemplate(
      id: 'tpl-2',
      workspaceId: 'ws-1',
      name: 'Quarterly review invitation for long-standing accounts',
      body: 'Hello, it is time for your quarterly review.',
      isActive: false,
      updatedAt: DateTime.utc(2026, 12, 20),
    ),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureCommunicationTemplatesRepository
    implements CommunicationTemplatesRepository {
  @override
  Future<Result<CommunicationTemplatePage>> list({
    String? channel,
    int limit = 50,
    int offset = 0,
  }) async => Ok(
    CommunicationTemplatePage(
      total: 1,
      templates: [
        CommunicationTemplate(
          id: 'ctpl-1',
          workspaceId: 'ws-1',
          name: 'WhatsApp introduction for businesses without a website',
          channel: 'whatsapp',
          body:
              'Hello, we noticed your business does not have a '
              'website yet and would like to show you an example.',
          isActive: true,
          updatedAt: DateTime.utc(2026, 12, 28),
        ),
      ],
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureEmailDomainChecksRepository
    implements EmailDomainChecksRepository {
  @override
  Future<Result<EmailDomainCheckList>> list() async => Ok(
    EmailDomainCheckList(
      checklist: const [
        'Publish an SPF record authorizing the sending service',
        'Publish the DKIM public key for the sending selector',
        'Publish a DMARC policy and review aggregate reports',
      ],
      checks: [
        EmailDomainCheck(
          id: 'edc-1',
          workspaceId: 'ws-1',
          domain: 'mail.example-international-business-services.com',
          spfStatus: 'configured',
          dkimStatus: 'missing',
          dmarcStatus: 'unknown',
          notes: 'DKIM selector still to be published by the operator',
          checkedAt: DateTime.utc(2026, 12, 28),
          configuredCount: 1,
          updatedAt: DateTime.utc(2026, 12, 28),
        ),
      ],
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureSenderProfilesRepository
    implements SenderProfilesRepository {
  @override
  Future<Result<List<SenderProfile>>> list({String? channel}) async => Ok([
    SenderProfile(
      id: 'sp-1',
      workspaceId: 'ws-1',
      channel: 'whatsapp',
      displayName: 'LeadTend Customer Success and Onboarding Team',
      handleOrAddress: '+1 555 010 2030',
      profileUrl: 'https://example.com/team',
      signature: 'LeadTend Customer Success — Berlin office',
      isDefault: true,
      isActive: true,
      updatedAt: DateTime.utc(2026, 12, 28),
    ),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureCompletenessRepository
    implements CrmCompletenessRepository {
  @override
  Future<Result<List<CustomFieldDefinition>>> listDefinitions({
    String? entityType,
    bool includeArchived = false,
  }) async => const Ok([
    CustomFieldDefinition(
      id: 'cf-1',
      workspaceId: 'ws-1',
      entityType: 'lead',
      key: 'managed_website_budget_range',
      label: 'Managed website and CRM budget range (monthly)',
      fieldType: 'select',
      options: ['under_100', '100_to_300', 'over_300'],
      required: true,
      helpText: 'Confirmed during the qualification call',
      position: 0,
    ),
  ]);

  @override
  Future<Result<List<SavedView>>> listViews({String? entityType}) async =>
      const Ok([
        SavedView(
          id: 'view-1',
          workspaceId: 'ws-1',
          ownerUserId: 'user-1',
          entityType: 'lead',
          name: 'Qualified businesses without a website in Germany',
          visibility: 'shared',
          isDefault: true,
          filters: {'status': 'qualified'},
          columns: ['business_name', 'city'],
          sort: {'field': 'priority_rank', 'direction': 'desc'},
        ),
      ]);

  @override
  Future<Result<Page<CrmExportRecord>>> exports({
    int limit = 50,
    int offset = 0,
  }) async => Ok(
    Page(
      total: 1,
      limit: limit,
      offset: offset,
      items: [
        CrmExportRecord(
          id: 'export-1',
          userId: 'user-1',
          entityType: 'lead',
          format: 'csv',
          fieldGroups: const ['contact', 'qualification'],
          rowCount: 5700,
          byteCount: 1234567,
          truncated: false,
          sha256: 'a' * 64,
          createdAt: DateTime.utc(2026, 12, 28),
        ),
      ],
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureSupportChatRepository implements SupportChatRepository {
  @override
  Future<Result<List<SupportConversation>>> staffConversations({
    String? status,
  }) async => Ok([
    SupportConversation(
      id: 'conv-1',
      subject: 'Question about the managed website onboarding timeline',
      status: 'open',
      lastMessageAt: DateTime.utc(2026, 12, 28, 10),
      unreadCount: 3,
      lastMessagePreview:
          'Could you confirm when the first draft of our website '
          'will be ready for review?',
      customerName: _business,
      customerEmail: 'operations@example.com',
      createdAt: DateTime.utc(2026, 12, 27),
    ),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureContentBusinessRepository
    implements ContentBusinessRepository {
  @override
  Future<Result<JsonMap>> articles({
    String? q,
    String? status,
    String? moderationStatus,
  }) async => const Ok({
    'items': [
      {
        'id': 'article-1',
        'title':
            'How qualified local businesses without a website '
            'win their first online customers',
        'category': 'guides',
        'status': 'published',
        'moderation_status': 'pending',
        'source': 'staff',
        'view_count': 1234,
        'featured': true,
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> rssFeeds() async => const Ok({
    'items': [
      {
        'id': 'feed-1',
        'name': 'Example industry news and managed services updates',
        'health_status': 'healthy',
        'article_count': 42,
        'consecutive_failures': 0,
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
        'items': [
          {
            'id': 'biz-1',
            'name': _business,
            'industry': 'Business consulting and managed services',
            'country': 'DE',
            'document_count': 4,
          },
        ],
        'total': 1,
      });

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

const _permissions = <String>[
  Perm.templatesView,
  Perm.templatesManage,
  Perm.emailDomainChecksView,
  Perm.emailDomainChecksManage,
  Perm.senderProfilesView,
  Perm.senderProfilesManage,
  Perm.crmCustomFieldsView,
  Perm.crmCustomFieldsManage,
  Perm.crmViewsView,
  Perm.crmViewsManage,
  Perm.crmExport,
  Perm.leadsView,
  Perm.supportChatView,
  Perm.supportChatManage,
  Perm.contentArticlesView,
  Perm.contentArticlesManage,
  Perm.contentArticlesModerate,
  Perm.contentRssView,
  Perm.contentRssManage,
  Perm.businessVerificationView,
  Perm.businessVerificationManage,
];

Widget _app(Widget page, {required bool light, required double scale}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            for (final key in _permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
      emailTemplatesRepositoryProvider.overrideWithValue(
        _FixtureEmailTemplatesRepository(),
      ),
      communicationTemplatesRepositoryProvider.overrideWithValue(
        _FixtureCommunicationTemplatesRepository(),
      ),
      emailDomainChecksRepositoryProvider.overrideWithValue(
        _FixtureEmailDomainChecksRepository(),
      ),
      senderProfilesRepositoryProvider.overrideWithValue(
        _FixtureSenderProfilesRepository(),
      ),
      crmCompletenessRepositoryProvider.overrideWithValue(
        _FixtureCompletenessRepository(),
      ),
      supportChatRepositoryProvider.overrideWithValue(
        _FixtureSupportChatRepository(),
      ),
      contentBusinessRepositoryProvider.overrideWithValue(
        _FixtureContentBusinessRepository(),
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
  // Realistic phone height: below-fold openers are scrolled
  // to (see phone_height_reveal.dart), never viewport-inflated.
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // (page, content markers proving every section rendered,
  // including sections below the fold)
  final surfaces = <String, (Widget Function(), List<String>)>{
    'email templates': (
      EmailTemplatesPage.new,
      ['Welcome and managed website onboarding'],
    ),
    'communication templates': (
      CommunicationTemplatesPage.new,
      ['WhatsApp introduction for businesses'],
    ),
    'email domain checks': (
      EmailDomainChecksPage.new,
      ['mail.example-international-business-services.com'],
    ),
    'crm records': (
      CrmCompletenessPage.new,
      [
        'Managed website and CRM budget range',
        'Qualified businesses without a website in Germany',
        'Export history',
      ],
    ),
    'sender profiles': (
      SenderProfilesPage.new,
      ['LeadTend Customer Success and Onboarding Team'],
    ),
    'support inbox': (SupportInboxPage.new, [_business]),
    'content admin': (
      ContentAdminPage.new,
      [
        'How qualified local businesses without a website',
        'Example industry news and managed services updates',
        _business,
      ],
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
                _app(entry.value.$1(), light: light, scale: scale),
              );
              for (final marker in entry.value.$2) {
                await scrollUntilBuiltAtPhoneHeight(
                  tester,
                  find.textContaining(marker),
                );
                expect(
                  find.textContaining(marker),
                  findsWidgets,
                  reason: '${entry.key} section "$marker" did not render',
                );
              }
              await expectNoOverflowScrollingThroughPage(
                tester,
                reason: '${entry.key} overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await _pump(
          tester,
          _app(entry.value.$1(), light: false, scale: 2),
          size: const Size(1280, 800),
        );
        for (final marker in entry.value.$2) {
          await scrollUntilBuiltAtPhoneHeight(
            tester,
            find.textContaining(marker),
          );
          expect(
            find.textContaining(marker),
            findsWidgets,
            reason: '${entry.key} section "$marker" did not render',
          );
        }
        await expectNoOverflowScrollingThroughPage(
          tester,
          reason: '${entry.key} overflow at desktop 2.0x',
        );
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, _app(entry.value.$1(), light: true, scale: 1.3));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
