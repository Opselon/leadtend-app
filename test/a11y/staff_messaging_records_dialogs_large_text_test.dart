// Large-text layout on the staff messaging and records
// dialogs — sender profile detail/delete, email template
// details/editor/delete, email domain check record/delete,
// communication template details/create, CRM completeness
// saved-view detail, custom-field definition create/edit,
// saved-view create/edit, record custom-field values and its
// step-up proof, library tag detail/edit/delete-confirm and
// media asset creation, and the discovery budget editor and
// its step-up proof. Denominator by grep for showDialog /
// showModalBottomSheet / PopupMenuButton / showMenu /
// showDatePicker / showTimePicker over lib/: 225 opener call
// sites. Target class opener sites: crm_sender_profiles 3,
// crm_email_templates 3, crm_email_domain_checks 2,
// crm_communication_templates 2, crm_completeness 7,
// crm_library 3, crm_insights discovery budget 2 (22 sites),
// deduplicated and expanded to distinct new/edit variants
// below (24 surfaces).
//
// Exclusions with evidence: the sender profile editor
// (new/edit) and its actions menu were probed in
// test/a11y/staff_acquisition_dialogs_large_text_test.dart,
// so only its detail and delete dialogs are probed here.
// The shared confirmDialog surface was probed in
// test/a11y/business_content_bi_dialogs_large_text_test.dart
// (and with the staff acquisition class), so the
// completeness archive/delete saved-view confirm instances
// of that same shared surface are not repeated; the library
// tag delete confirm is kept because it is reached through
// the tag detail dialog probed here. Generic step-up proof
// prompts were probed in
// test/a11y/customer_profile_auth_dialogs_large_text_test.dart,
// but the completeness and discovery-budget step-up dialogs
// are separate private implementations with their own copy,
// so both are probed here rather than excluded.
//
// 24 surfaces x 6 checks = 144 checks (360dp at 1.3x/2.0x
// light and dark, 1280dp at 2.0x dark, tap-target and
// labeled-target guidelines at 360dp 1.3x). Each surface is
// opened through its real production control on its real
// page (the record values dialog through the production
// CustomFieldValuesSection widget) and proven by a content
// marker inside the dialog.
//
// Fixture rows are test-only (example.com people, long
// business, template, tag and record names so wrapping is
// exercised); no real customer data and no network — every
// repository is overridden with a fixture. Staff surfaces
// render only under the granted permission keys, mirroring
// /permissions/me. Dependencies: the sender profiles, email
// templates, email domain checks, communication templates,
// CRM completeness, library and insights pages plus their
// repositories/controllers.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/repositories/communication_templates_repository.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/pages/communication_templates_page.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/repositories/crm_completeness_repository.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/pages/crm_completeness_page.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/widgets/record_sections.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/repositories/email_domain_checks_repository.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/pages/email_domain_checks_page.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/repositories/email_templates_repository.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/pages/email_templates_page.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';
import 'package:leadtend_app/features/crm_insights/domain/repositories/insights_repository.dart';
import 'package:leadtend_app/features/crm_insights/presentation/pages/insights_page.dart';
import 'package:leadtend_app/features/crm_library/domain/entities/library.dart';
import 'package:leadtend_app/features/crm_library/domain/repositories/library_repository.dart';
import 'package:leadtend_app/features/crm_library/presentation/pages/library_page.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/repositories/sender_profiles_repository.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/pages/sender_profiles_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/golden_fonts.dart';

const _stepUpFailure = ForbiddenFailure(
  'Confirm it is you to continue.',
  code: 'step_up_required',
);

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
          subject: 'A managed website example for your business',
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
      profileUrl: 'https://example.com/team/customer-success',
      signature: 'LeadTend Customer Success — Berlin office',
      isDefault: true,
      isActive: true,
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 28),
    ),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

const _definition = CustomFieldDefinition(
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
);

const _savedView = SavedView(
  id: 'view-1',
  workspaceId: 'ws-1',
  ownerUserId: 'user-1',
  entityType: 'lead',
  name: 'Qualified businesses without a website in Germany',
  visibility: 'shared',
  isDefault: true,
  filters: {'status': 'qualified', 'city': 'Berlin'},
  columns: ['business_name', 'city'],
  sort: {'field': 'priority_rank', 'direction': 'desc'},
);

final class _FixtureCompletenessRepository
    implements CrmCompletenessRepository {
  @override
  Future<Result<List<CustomFieldDefinition>>> listDefinitions({
    String? entityType,
    bool includeArchived = false,
  }) async => const Ok([_definition]);

  @override
  Future<Result<CustomFieldDefinition>> createDefinition(
    CreateCustomFieldInput input,
  ) async => const Err(_stepUpFailure);

  @override
  Future<Result<List<SavedView>>> listViews({String? entityType}) async =>
      const Ok([_savedView]);

  @override
  Future<Result<SavedView>> getView(String id) async => const Ok(_savedView);

  @override
  Future<Result<CustomFieldValues>> values(
    String entityType,
    String entityId,
  ) async => const Ok(
    CustomFieldValues(
      entityType: 'lead',
      entityId: 'lead-1',
      values: {
        'managed_website_budget_range': '100_to_300',
        'preferred_contact_channels': ['whatsapp', 'email'],
        'decision_maker_confirmed': true,
        'qualification_notes': 'Owner confirmed during the qualification call',
      },
      definitions: [
        _definition,
        CustomFieldDefinition(
          id: 'cf-2',
          workspaceId: 'ws-1',
          entityType: 'lead',
          key: 'preferred_contact_channels',
          label: 'Preferred contact channels for follow-up messages',
          fieldType: 'multi_select',
          options: ['whatsapp', 'email', 'phone_call'],
          required: false,
          helpText: 'Channels the owner agreed to be contacted on',
          position: 1,
        ),
        CustomFieldDefinition(
          id: 'cf-3',
          workspaceId: 'ws-1',
          entityType: 'lead',
          key: 'decision_maker_confirmed',
          label: 'Decision maker confirmed during qualification',
          fieldType: 'boolean',
          options: [],
          required: false,
          position: 2,
        ),
        CustomFieldDefinition(
          id: 'cf-4',
          workspaceId: 'ws-1',
          entityType: 'lead',
          key: 'qualification_notes',
          label: 'Qualification notes from the discovery call',
          fieldType: 'text',
          options: [],
          required: false,
          helpText: 'Anything the next operator must know',
          position: 3,
        ),
      ],
    ),
  );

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

const _tagJson = <String, Object?>{
  'id': 'tag-1',
  'workspace_id': 'ws-1',
  'name': 'Qualified professional services without a website',
  'color': '#2563EB',
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T01:00:00Z',
  'lead_count': 5700,
};

const _mediaJson = <String, Object?>{
  'id': 'media-1',
  'workspace_id': 'ws-1',
  'lead_id': 'lead-1',
  'account_id': null,
  'media_kind': 'photo',
  'url': 'https://example.com/storefront.jpg',
  'title': 'Storefront entrance of the Berlin office building',
  'caption': 'Front entrance photographed from the street',
  'source': 'public_website',
  'source_url': 'https://example.com/about',
  'license_status': 'unknown',
  'license_notes': null,
  'provenance': <String, Object?>{},
  'captured_at': null,
  'created_by': 'user-1',
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T00:00:00Z',
};

final class _FixtureLibraryRepository implements LibraryRepository {
  @override
  Future<Result<TagPage>> listTags({int limit = 50, int offset = 0}) async =>
      const Ok(
        TagPage({
          'items': [_tagJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        }),
      );

  @override
  Future<Result<WorkspaceTag>> getTag(String id) async =>
      const Ok(WorkspaceTag(_tagJson));

  @override
  Future<Result<MediaPage>> listMedia({
    int limit = 50,
    int offset = 0,
    String? status,
    String? leadId,
    String? accountId,
  }) async => Ok(
    MediaPage(
      {
        'items': [_mediaJson],
        'total': 1,
      },
      limit: limit,
      offset: offset,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FixtureInsightsRepository implements InsightsRepository {
  @override
  Future<Result<DiscoveryStatus>> discoveryStatus() async =>
      const Ok(DiscoveryStatus({'configured': true, 'running': false}));

  @override
  Future<Result<DiscoveryBudgetOverview>> discoveryBudget() async => const Ok(
    DiscoveryBudgetOverview(
      providers: [
        DiscoveryProviderBudget(
          provider: 'google_places',
          configured: true,
          enabled: true,
          dailyUnitCap: 500,
          monthlyUnitCap: 10000,
          effectiveDailyUnitCap: 500,
          effectiveMonthlyUnitCap: 10000,
          unitCostMicros: 17000,
          dailyUnitsUsed: 120,
          monthlyUnitsUsed: 2400,
          dailyUnitsRemaining: 380,
          monthlyUnitsRemaining: 7600,
          dailyEstimatedCostMicros: 2040000,
          monthlyEstimatedCostMicros: 40800000,
          unpricedEntriesThisMonth: 0,
          blockedAttemptsToday: 0,
          blockedAttemptsThisMonth: 3,
          budgetFieldsKnown: true,
        ),
      ],
      basis: 'Usage is counted in UTC days and calendar months.',
    ),
  );

  @override
  Future<Result<DiscoveryBudgetOverview>> updateDiscoveryBudget(
    String provider,
    DiscoveryBudgetInput input,
  ) async => const Err(_stepUpFailure);

  @override
  Future<Result<DiscoveryCostLedger>> discoveryCostLedger({
    int limit = 50,
  }) async => const Ok(DiscoveryCostLedger(entries: [], perRun: []));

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
  Perm.leadsUpdate,
  Perm.discoveryView,
  Perm.discoveryManage,
  Perm.tagsView,
  Perm.tagsManage,
  Perm.mediaView,
  Perm.mediaManage,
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
      libraryRepositoryProvider.overrideWithValue(_FixtureLibraryRepository()),
      insightsRepositoryProvider.overrideWithValue(
        _FixtureInsightsRepository(),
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
  Size size = const Size(360, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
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

Future<void> _tapKey(WidgetTester tester, String key) =>
    _tap(tester, find.byKey(Key(key)));

Future<void> _tapTooltip(WidgetTester tester, String tooltip) =>
    _tap(tester, find.byTooltip(tooltip));

typedef _Surface = ({
  Widget Function() page,
  Future<void> Function(WidgetTester tester) open,
  String marker,
});

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final surfaces = <String, _Surface>{
    'sender profile detail dialog': (
      page: SenderProfilesPage.new,
      open: (t) => _tapText(t, 'Details'),
      marker: 'Handle or address',
    ),
    'sender profile delete dialog': (
      page: SenderProfilesPage.new,
      open: (t) => _tapText(t, 'Delete'),
      marker: 'Delete sender profile?',
    ),
    'email template details dialog': (
      page: EmailTemplatesPage.new,
      open: (t) => _tapText(t, 'View'),
      marker: 'Variables (extracted by the server)',
    ),
    'new email template dialog': (
      page: EmailTemplatesPage.new,
      open: (t) => _tapText(t, 'New template'),
      marker: 'New email template',
    ),
    'edit email template dialog': (
      page: EmailTemplatesPage.new,
      open: (t) => _tapText(t, 'Edit'),
      marker: 'Edit email template',
    ),
    'delete email template dialog': (
      page: EmailTemplatesPage.new,
      open: (t) => _tapText(t, 'Delete'),
      marker: 'Delete email template?',
    ),
    'record email domain check dialog': (
      page: EmailDomainChecksPage.new,
      open: (t) => _tapText(t, 'Record domain check'),
      marker: 'SPF status',
    ),
    'edit email domain check dialog': (
      page: EmailDomainChecksPage.new,
      open: (t) => _tapText(t, 'Edit'),
      marker: 'DKIM status',
    ),
    'delete email domain check dialog': (
      page: EmailDomainChecksPage.new,
      open: (t) => _tapText(t, 'Delete'),
      marker: 'Delete email domain check?',
    ),
    'communication template details dialog': (
      page: CommunicationTemplatesPage.new,
      open: (t) => _tapText(t, 'View'),
      marker: 'A managed website example for your business',
    ),
    'new communication template dialog': (
      page: CommunicationTemplatesPage.new,
      open: (t) => _tapText(t, 'New template'),
      marker: 'New communication template',
    ),
    'saved view detail dialog': (
      page: CrmCompletenessPage.new,
      open: (t) => _tapKey(t, 'view-tile-view-1'),
      marker: 'Pinned columns',
    ),
    'new custom field dialog': (
      page: CrmCompletenessPage.new,
      open: (t) => _tapText(t, 'New field'),
      marker: 'New custom field',
    ),
    'edit custom field dialog': (
      page: CrmCompletenessPage.new,
      open: (t) => _tapTooltip(t, 'Edit field'),
      marker: 'Edit custom field',
    ),
    'new saved view dialog': (
      page: CrmCompletenessPage.new,
      open: (t) => _tapText(t, 'New view'),
      marker: 'New saved view',
    ),
    'edit saved view dialog': (
      page: CrmCompletenessPage.new,
      open: (t) => _tapTooltip(t, 'Edit view'),
      marker: 'Edit saved view',
    ),
    'edit custom field values dialog': (
      page: () => const SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: CustomFieldValuesSection(entityType: 'lead', entityId: 'lead-1'),
      ),
      open: (t) => _tapText(t, 'Edit values'),
      marker: 'Save values',
    ),
    'crm records step-up proof dialog': (
      page: CrmCompletenessPage.new,
      open: (t) async {
        await _tapText(t, 'New field');
        await t.enterText(
          find.byKey(const Key('cf-key')),
          'qualification_budget',
        );
        await t.enterText(
          find.byKey(const Key('cf-label')),
          'Qualification budget confirmed with the owner',
        );
        await _tapKey(t, 'cf-submit');
      },
      marker: 'Confirm it is you',
    ),
    'library tag detail dialog': (
      page: LibraryPage.new,
      open: (t) => _tapKey(t, 'library-tag-tag-1'),
      marker: 'Rename / recolor',
    ),
    'library tag edit dialog': (
      page: LibraryPage.new,
      open: (t) async {
        await _tapKey(t, 'library-tag-tag-1');
        await _tapKey(t, 'library-tag-edit');
      },
      marker: 'Save tag',
    ),
    'library tag delete confirm dialog': (
      page: LibraryPage.new,
      open: (t) async {
        await _tapKey(t, 'library-tag-tag-1');
        await _tapKey(t, 'library-tag-delete');
      },
      marker: 'removed from every lead',
    ),
    'add media asset dialog': (
      page: LibraryPage.new,
      open: (t) => _tapKey(t, 'library-media-add'),
      marker: 'Add media asset',
    ),
    'edit discovery budget dialog': (
      page: InsightsPage.new,
      open: (t) => _tapKey(t, 'discovery-budget-edit-google_places'),
      marker: 'Edit Google Places budget',
    ),
    'discovery budget step-up proof dialog': (
      page: InsightsPage.new,
      open: (t) async {
        await _tapKey(t, 'discovery-budget-edit-google_places');
        await _tapKey(t, 'discovery-budget-save');
      },
      marker: 'Changing a discovery budget',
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
