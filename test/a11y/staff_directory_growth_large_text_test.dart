// Large-text layout on the staff directory, growth, enrichment,
// outreach and enrichment-jobs surfaces: each tab must render without
// overflow at accessibility text sizes on a narrow phone and on
// desktop, in both themes, and pass the tap-target and labeled-target
// guidelines.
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
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/presentation/controllers/directory_controller.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_page.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/controllers/enrichment_controller.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/pages/enrichment_page.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/repositories/enrichment_jobs_repository.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/pages/enrichment_jobs_page.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/presentation/controllers/growth_controller.dart';
import 'package:leadtend_app/features/crm_growth/presentation/pages/growth_page.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/controllers/outreach_controller.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/pages/outreach_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';
import '../support/phone_height_reveal.dart';

const _business = 'Example International Business Services Limited';

const _contact = DirectoryContact(
  id: 'contact-1',
  fullName: 'Alexandra Example-Wellington',
  accountId: 'account-1',
  accountName: _business,
  jobTitle: 'Head of operations and customer success',
  isDecisionMaker: true,
  decisionRole: 'operations_director',
  contactPoints: [
    DirectoryContactPoint(
      id: 'point-1',
      channel: 'email',
      value: 'alexandra.example-wellington@example.com',
      isPrimary: true,
      isVerified: true,
    ),
  ],
);

const _account = DirectoryAccount(
  id: 'account-1',
  name: _business,
  domain: 'example-international-business-services.example.com',
  industry: 'Business consulting and managed services',
  city: 'Berlin',
  countryCode: 'DE',
  contactCount: 12,
  opportunityCount: 3,
  relationshipType: 'customer',
);

const _submission = ContactSubmission(
  id: 'submission-1',
  name: 'Alexandra Example-Wellington',
  email: 'alexandra.example-wellington@example.com',
  message:
      'We would like a managed website, CRM onboarding and a booking '
      'system for our Berlin office before the next quarter starts.',
  status: 'new',
  company: _business,
  serviceInterest: 'website_and_crm',
  sourcePage: '/services/website-design-and-development',
);

const _segment = SavedSegment(
  id: 'segment-1',
  name: 'Berlin professional services without a website',
  definition: SegmentDefinition(
    category: 'Business consulting and managed services',
    city: 'Berlin',
    countryCode: 'DE',
    status: 'qualified',
    segment: 'no_website',
    hasChannel: 'email',
    minRating: 4.5,
    minReviewCount: 100,
  ),
);

const _senderProfile = SenderProfile(
  id: 'sender-1',
  channel: 'email',
  displayName: 'display identities',
  handleOrAddress: 'customer-success@example.com',
  signature: 'LeadTend customer success, Berlin office',
  isDefault: true,
);

const _coverage = EnrichmentCoverage(
  leadsTotal: 20600,
  leadsWithWebsite: 14900,
  leadsWithoutWebsite: 5700,
  leadsAuditedSuccessfully: 12100,
  leadsWithFailedAttempt: 1800,
  leadsWithSkippedAttempt: 640,
  leadsNeverAttempted: 360,
  jobs: EnrichmentJobCounts(
    queued: 42,
    running: 6,
    succeeded: 12100,
    failed: 1800,
    skipped: 640,
    cancelled: 25,
  ),
  decisionMakersTotal: 6900,
  leadsWithDecisionMaker: 5400,
  competitorEdges: 3200,
  basis:
      'Counts cover every lead in this workspace; audited means a '
      'website audit finished successfully at least once.',
  latestRun: EnrichmentRun(
    id: 'run-1',
    kind: 'website_audit',
    status: 'completed',
    leadsConsidered: 20600,
    jobsEnqueued: 14900,
    skippedNoWebsite: 5700,
    skippedAlreadyInFlight: 120,
    competitorEdgesInserted: 3200,
  ),
);

const _decisionMaker = DecisionMaker(
  id: 'decision-maker-1',
  leadId: 'lead-1',
  fullName: 'Alexandra Example-Wellington',
  role: 'Head of operations and customer success',
  sourceUrl: 'https://example.com/about/leadership-team',
  source: 'public_website',
  evidence: 'Listed on the leadership page of the business website.',
  confidence: 92,
  businessName: _business,
);

const _edge = RelationshipEdge(
  id: 'edge-1',
  type: 'competitor',
  source: EdgeNode(type: 'lead', id: 'lead-1', label: _business),
  target: EdgeNode(
    type: 'lead',
    id: 'lead-2',
    label: 'Example Regional Consulting Group Limited',
  ),
  label: 'Same category and city',
  evidence: 'Both businesses offer consulting services in Berlin.',
  confidence: 78,
);

const _queueItem = OutreachQueueItem(
  id: 'queue-1',
  leadId: 'lead-1',
  businessName: _business,
  channel: 'email',
  status: 'planned',
  priority: 80,
  countryCode: 'DE',
  plannedDate: '2027-01-05',
  timezone: 'Europe/Berlin',
  windowStart: '09:00',
  windowEnd: '17:00',
  reason: 'Qualified lead without a website and a verified email.',
);

const _candidate = FirstBatchCandidate(
  leadId: 'lead-1',
  businessName: _business,
  segment: 'no_website',
  status: 'qualified',
  hasApprovedDraft: true,
  timezone: 'Europe/Berlin',
  timezoneKnown: true,
  reasons: [
    'Qualified and contactable by verified email',
    'No website, so the offer matches the recorded need',
  ],
  city: 'Berlin',
  countryCode: 'DE',
  industryGroup: 'Professional services',
  contactability: 88,
  priorityRank: 1,
  successProbability: 65,
);

const _suppression = Suppression(
  id: 'suppression-1',
  leadId: 'lead-1',
  reason: 'Asked not to be contacted about marketing offers again.',
  source: 'manual',
  channel: 'email',
);

const _job = EnrichmentJob(
  id: 'job-1',
  workspaceId: 'workspace-1',
  leadId: 'lead-1',
  businessName: _business,
  kind: 'provenance_verification',
  status: 'queued',
  priority: 80,
  attempts: 2,
  lastError: 'The business website did not answer within the timeout.',
);

final class _FixtureJobsRepository implements EnrichmentJobsRepository {
  @override
  Future<Result<EnrichmentJobPage>> list({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(EnrichmentJobPage(jobs: [_job], total: 1));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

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
            GrantedPermission(key: Perm.contactsView, scope: 'all'),
            GrantedPermission(key: Perm.contactsCreate, scope: 'all'),
            GrantedPermission(key: Perm.contactsUpdate, scope: 'all'),
            GrantedPermission(key: Perm.contactsDelete, scope: 'all'),
            GrantedPermission(key: Perm.accountsView, scope: 'all'),
            GrantedPermission(key: Perm.accountsCreate, scope: 'all'),
            GrantedPermission(key: Perm.accountsUpdate, scope: 'all'),
            GrantedPermission(key: Perm.accountsDelete, scope: 'all'),
            GrantedPermission(key: Perm.accountsBulkUpdate, scope: 'all'),
            GrantedPermission(key: Perm.contactSubmissionsView, scope: 'all'),
            GrantedPermission(key: Perm.contactSubmissionsManage, scope: 'all'),
            GrantedPermission(key: Perm.segmentsView, scope: 'all'),
            GrantedPermission(key: Perm.segmentsManage, scope: 'all'),
            GrantedPermission(key: Perm.segmentsExecute, scope: 'all'),
            GrantedPermission(key: Perm.senderProfilesView, scope: 'all'),
            GrantedPermission(key: Perm.senderProfilesManage, scope: 'all'),
            GrantedPermission(key: Perm.enrichmentView, scope: 'all'),
            GrantedPermission(key: Perm.enrichmentRun, scope: 'all'),
            GrantedPermission(key: Perm.outreachView, scope: 'all'),
            GrantedPermission(key: Perm.outreachManage, scope: 'all'),
            GrantedPermission(key: Perm.enrichmentJobsView, scope: 'all'),
            GrantedPermission(key: Perm.enrichmentJobsManage, scope: 'all'),
          ],
        ),
      ),
      contactsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_contact], total: 1, limit: 50, offset: 0),
      ),
      accountsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_account], total: 1, limit: 50, offset: 0),
      ),
      submissionsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_submission], total: 1, limit: 50, offset: 0),
      ),
      segmentsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_segment], total: 1, limit: 50, offset: 0),
      ),
      senderProfilesProvider.overrideWith(
        (ref) async => const [_senderProfile],
      ),
      coverageProvider.overrideWith((ref) async => _coverage),
      decisionMakersProvider.overrideWith(
        (ref) async =>
            const Page(items: [_decisionMaker], total: 1, limit: 50, offset: 0),
      ),
      edgesProvider.overrideWith(
        (ref) async =>
            const Page(items: [_edge], total: 1, limit: 50, offset: 0),
      ),
      outreachQueueProvider.overrideWith(
        (ref) async => const OutreachQueuePage(
          items: [_queueItem],
          total: 1,
          dailyCap: 25,
        ),
      ),
      firstBatchProvider.overrideWith(
        (ref) async => const FirstBatch(items: [_candidate], dailyCap: 25),
      ),
      suppressionsProvider.overrideWith(
        (ref) async =>
            const Page(items: [_suppression], total: 1, limit: 50, offset: 0),
      ),
      outreachSettingsProvider.overrideWith(
        (ref) async => const OutreachSettings(
          dailyCap: 25,
          windowStart: '09:00',
          windowEnd: '17:00',
          persisted: true,
        ),
      ),
      enrichmentJobsRepositoryProvider.overrideWithValue(
        _FixtureJobsRepository(),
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
  String? tabLabel,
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
  if (tabLabel != null) {
    final tab = find.text(tabLabel).first;
    await revealAtPhoneHeight(tester, tab);
    // Narrow pages render tabs as choice chips; tap the chip itself
    // so the hit lands inside its padded target.
    final chip = find.ancestor(of: tab, matching: find.byType(ChoiceChip));
    await tester.tap(chip.evaluate().isNotEmpty ? chip.first : tab);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }
}

void main() {
  setUpAll(loadGoldenFonts);

  // (page, tab label to tap, content marker proving the tab opened)
  final surfaces = <String, (Widget Function(), String?, String)>{
    'directory contacts': (
      DirectoryPage.new,
      null,
      'Alexandra Example-Wellington',
    ),
    'directory accounts': (DirectoryPage.new, 'Accounts', 'New account'),
    'growth inbox': (GrowthPage.new, null, 'Alexandra Example-Wellington'),
    'growth segments': (
      GrowthPage.new,
      'Segments',
      'Berlin professional services without a website',
    ),
    'growth sender profiles': (
      GrowthPage.new,
      'Sender profiles',
      'display identities',
    ),
    'enrichment coverage': (EnrichmentPage.new, null, 'Counts cover'),
    'enrichment decision makers': (
      EnrichmentPage.new,
      'Decision makers',
      'Alexandra Example-Wellington',
    ),
    'enrichment edges': (EnrichmentPage.new, 'Edges', 'Same category and city'),
    'outreach queue': (OutreachPage.new, null, 'planned item(s)'),
    'outreach first batch': (
      OutreachPage.new,
      'First batch',
      'Approved draft ready',
    ),
    'outreach suppressions': (
      OutreachPage.new,
      'Suppressions',
      'Asked not to be contacted',
    ),
    'enrichment jobs': (EnrichmentJobsPage.new, null, _business),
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
                tabLabel: entry.value.$2,
              );
              await scrollUntilBuiltAtPhoneHeight(
                tester,
                find.textContaining(entry.value.$3),
              );
              expect(
                find.textContaining(entry.value.$3),
                findsWidgets,
                reason: '${entry.key} tab content did not render',
              );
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
          tabLabel: entry.value.$2,
        );
        await scrollUntilBuiltAtPhoneHeight(
          tester,
          find.textContaining(entry.value.$3),
        );
        expect(
          find.textContaining(entry.value.$3),
          findsWidgets,
          reason: '${entry.key} tab content did not render',
        );
        await expectNoOverflowScrollingThroughPage(
          tester,
          reason: '${entry.key} overflow at desktop 2.0x',
        );
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(
          tester,
          _app(entry.value.$1(), light: true, scale: 1.3),
          tabLabel: entry.value.$2,
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
