// Large-text layout on the staff operations platform, mail
// and conversation dialogs and menus — approval draft edit
// dialogs, the new-task dialog, the record-message form and
// its confirmation, the mail step-up proof, the new-meeting
// form with its date and time pickers, platform erasure
// create/execute/reject, the pricing-item edit forms and
// their step-up proof, the checkout payments step-up proof,
// and the pricing and team action menus: each surface is
// opened through its real production control on its real
// page and must render without overflow at accessibility
// text sizes on a narrow phone and on desktop, in both
// themes, and pass the tap-target and labeled-target
// guidelines.
//
// Denominator: grep for showDialog / showModalBottomSheet /
// PopupMenuButton / showMenu / showDatePicker /
// showTimePicker over lib/features/crm_operations = 33
// opener call sites. Already probed, with evidence:
// approval decision note and bulk report
// (approval_widgets.dart, in
// test/a11y/staff_dialogs_large_text_test.dart and
// test/a11y/staff_operations_dialogs_large_text_test.dart),
// task edit (staff_dialogs), booking feed-token and
// calendar-sync results, invoice detail/send outcome/
// printable, payment record, webhook reprocess confirm and
// result, and team legal-evidence result
// (staff_operations_dialogs), and the shared admin-form
// dialog shell (admin_form_dialog.dart), probed through
// the team, pricing, invoice, payment and booking forms in
// staff_operations_dialogs — so only the unprobed form
// contents on the paths below are probed here, not the
// shell again. Deduplicated repeats excluded: the platform
// step-up dialog is a byte-identical copy of the mail
// step-up dialog probed here (same title, copy and fields;
// the pricing-item and checkout copies carry their own
// copy, so both are probed), and the task, operations and
// payment date pickers are the same default Material date
// picker with no custom help text as the meeting date
// picker probed here. That probe found a real defect:
// the framework date picker day cells are 43.4dp wide on
// a 360dp phone, below the 48dp tap-target minimum; the
// shared accessible date picker in core/design_system
// widens the dialog to full width so cells reach 48dp,
// and every date-picker call site uses it.
//
// 20 surfaces x 6 checks = 120 checks (360dp at 1.3x/2.0x
// light and dark, 1280dp at 2.0x dark, tap-target and
// labeled-target guidelines at 360dp 1.3x). Each surface
// is proven by a content marker inside the dialog, menu or
// picker itself.
//
// Fixture rows are test-only (example.com people and
// businesses with long names, titles and notes so wrapping
// is exercised); no real customer data and no network —
// the shared fake operations repository is seeded here and
// overridden in. Staff surfaces render only under the
// granted permission keys, mirroring /permissions/me; the
// full staff key set for these surfaces is granted so
// every permission-gated opener is present. Dependencies:
// the approval, operations, conversation, mail, meetings,
// platform, pricing, payments and team pages plus the
// operations repository.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/approval_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/conversation_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/mail_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/meetings_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/payments_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/platform_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/pricing_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/pricing_item_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/team_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_operations_repository.dart';
import '../support/golden_fonts.dart';

const _memberName = 'Alexandra Example-Wellington';
const _business = 'Example International Business Services Limited';
const _serviceName = 'Managed website with online booking and CRM onboarding';

FakeOperationsRepository _seeded() {
  final repo = FakeOperationsRepository(
    reviews: {
      const ApprovalRef(
        ApprovalKind.proposalDraft,
        'proposal-1',
      ): approvalReviewFixture(
        kind: ApprovalKind.proposalDraft,
        id: 'proposal-1',
        businessName: _business,
        title: 'Managed website, online booking and CRM proposal',
        content: const {
          'executive_summary':
              'A managed website with online booking and a CRM '
              'pipeline replaces phone-only bookings and '
              'spreadsheet follow-up for the whole team.',
          'observed_needs': [
            'Online booking outside opening hours',
            'One place to track every customer conversation',
          ],
          'approach': [
            'Launch the booking website first, then migrate '
                'the customer list into the CRM',
          ],
          'next_steps': [
            'Approve this proposal, then book the onboarding '
                'call with both owners',
          ],
          'unknowns': [
            'Whether the existing phone number can move to '
                'the new booking system',
          ],
          'services': [
            {
              'slug': 'managed_website',
              'title': 'Managed website with online booking',
              'rationale':
                  'Bookings currently arrive by phone only, '
                  'so evening requests are lost.',
              'evidence': 'Qualification call, 28 December',
              'pricing_text': 'Included in the monthly plan',
              'approved_min_usd': 900,
              'approved_max_usd': 1400,
            },
          ],
        },
        pricingNote:
            'Monthly fee fixed for the first twelve months, '
            'then reviewed together.',
      ),
      const ApprovalRef(
        ApprovalKind.messageDraft,
        'draft-1',
      ): approvalReviewFixture(
        kind: ApprovalKind.messageDraft,
        id: 'draft-1',
        businessName: _business,
        title: 'Your managed website and CRM proposal, as discussed',
        body:
            'Hello Alexandra, thank you for the call. As '
            'promised, here is the written proposal covering '
            'the managed website, online booking and CRM '
            'follow-up for the whole team.',
      ),
    },
  );
  repo.taskItems = const [
    CrmTask(
      JsonRecord({
        'id': 'task-1',
        'title':
            'Send the written proposal and book the decision '
            'call with both owners',
        'notes':
            'Confirmed during the qualification call that the '
            'current website cannot take online bookings.',
        'due_at': '2027-01-05T09:00:00Z',
        'lead_id': 'lead-1',
        'version': 3,
        'created_at': '2026-12-28T10:30:00Z',
        'updated_at': '2026-12-28T12:00:00Z',
      }),
    ),
  ];
  repo.conversationItems = const [
    AdminConversation(
      JsonRecord({
        'id': 'conversation-1',
        'channel': 'email',
        'subject':
            'Managed website, online booking and CRM proposal '
            'for the Berlin office',
        'status': 'open',
        'lead_id': 'lead-1',
        'message_count': 1,
        'created_at': '2026-12-28T10:00:00Z',
        'updated_at': '2026-12-28T11:00:00Z',
      }),
    ),
  ];
  repo.messageItems = const [
    ConversationMessage(
      JsonRecord({
        'id': 'message-1',
        'conversation_id': 'conversation-1',
        'direction': 'inbound',
        'channel': 'email',
        'subject': 'Re: managed website and CRM proposal',
        'body':
            'Thank you, the proposal looks good. Could we book '
            'the onboarding call for Thursday morning?',
        'status': 'recorded',
        'occurred_at': '2026-12-28T11:00:00Z',
      }),
    ),
  ];
  repo.meetingItems = const [
    AdminMeeting(
      JsonRecord({
        'id': 'meeting-1',
        'title': 'Onboarding planning call with both owners',
        'starts_at': '2027-01-06T09:00:00Z',
        'ends_at': '2027-01-06T09:30:00Z',
        'status': 'scheduled',
        'location': 'Video call',
        'notes': 'Walk through the booking website and CRM together.',
        'lead_id': 'lead-1',
        'created_at': '2026-12-28T10:00:00Z',
        'updated_at': '2026-12-28T10:00:00Z',
      }),
    ),
  ];
  repo.stepUpOnce = true;
  repo.erasureRequests = const [
    AdminErasureRequest({
      'id': 'erasure-1',
      'kind': 'account',
      'subject_user_id': 'user-example-0001',
      'request_source': 'platform_admin',
      'status': 'pending',
      'reason':
          'Verified erasure request received through the '
          'privacy contact form',
      'cooling_off_until': '2026-12-20T10:00:00Z',
      'created_at': '2026-12-13T10:00:00Z',
    }),
  ];
  repo.servicePriceDetail = const JsonRecord({
    'id': 'price-1',
    'service_code': 'managed_website',
    'service_name': _serviceName,
    'base_price_usd': 590,
    'discount_percent': 10,
    'effective_price_usd': 531,
    'billing_period': 'monthly',
    'price_type': 'starting',
    'is_active': true,
    'sort_order': 1,
    'notes': 'Monthly fee fixed for the first twelve months',
  });
  repo.pricingRangeDetail = const PricingRange(
    JsonRecord({
      'id': 'range-1',
      'service_code': 'managed_website',
      'min_usd': 490,
      'max_usd': 990,
      'is_active': true,
      'notes': 'Approved range for managed website quotations',
    }),
  );
  repo.replaceStepUpOnce = true;
  repo.billingNoticeStepUpOnce = true;
  repo.priceItems = const [
    JsonRecord({
      'id': 'price-1',
      'service_code': 'managed_website',
      'service_name': _serviceName,
      'base_price_usd': 590,
      'discount_percent': 10,
      'effective_price_usd': 531,
      'billing_period': 'monthly',
      'price_type': 'starting',
      'is_active': true,
      'sort_order': 1,
      'notes': 'Monthly fee fixed for the first twelve months',
    }),
  ];
  repo.rangeItems = const [
    PricingRange(
      JsonRecord({
        'id': 'range-1',
        'service_code': 'managed_website',
        'min_usd': 490,
        'max_usd': 990,
        'is_active': true,
        'notes': 'Approved range for managed website quotations',
      }),
    ),
  ];
  repo.teamMembers = const [
    JsonRecord({
      'user_id': 'user-1',
      'display_name': _memberName,
      'email': 'alexandra.example-wellington@example.com',
      'role_id': 'role-admin',
      'role_key': 'admin',
      'role_name': 'Workspace administrator',
      'created_at': '2026-12-01T00:00:00Z',
    }),
  ];
  repo.roleItems = const [
    WorkspaceRole(
      JsonRecord({
        'id': 'role-support',
        'role_key': 'support',
        'display_name': 'Customer support and onboarding specialist',
        'description':
            'Helps customers with onboarding, website reviews '
            'and booking questions during opening hours',
        'is_system': false,
        'member_count': 2,
        'permissions': [
          {'key': 'tasks.view', 'scope': 'all'},
        ],
      }),
    ),
  ];
  return repo;
}

const _permissions = <String>[
  Perm.approvalsView,
  Perm.approvalsDecide,
  Perm.leadsView,
  Perm.tasksView,
  Perm.tasksCreate,
  Perm.tasksComplete,
  Perm.conversationsView,
  Perm.conversationsManage,
  Perm.mailView,
  Perm.mailManage,
  Perm.meetingsView,
  Perm.meetingsManage,
  Perm.dataErasureAdmin,
  Perm.usageView,
  Perm.pricingView,
  Perm.pricingManage,
  Perm.servicesView,
  Perm.paymentsView,
  Perm.paymentsManage,
  Perm.teamView,
  Perm.teamManage,
  Perm.rolesView,
  Perm.rolesManage,
  Perm.legalConsentView,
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
      operationsRepositoryProvider.overrideWithValue(_seeded()),
    ],
    // A real router: detail pages read GoRouter state while
    // building (back affordance), exactly as in production.
    child: MaterialApp.router(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(body: page),
          ),
        ],
      ),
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
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  // Tall viewport: scrollable lists only build on-screen
  // rows, so a short viewport would leave sections below
  // the fold unprobed at 2.0x text.
  Size size = const Size(360, 40000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  final target = finder.first;
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(target, warnIfMissed: false);
  await _settle(tester);
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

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

  Widget proposalPage() =>
      const ApprovalDetailPage(kind: 'proposal_draft', id: 'proposal-1');
  Widget messagePage() =>
      const ApprovalDetailPage(kind: 'message_draft', id: 'draft-1');
  Widget conversationPage() =>
      ConversationDetailPage(conversation: _seeded().conversationItems.first);

  final surfaces = <String, _Surface>{
    'edit proposal draft dialog': (
      page: proposalPage,
      open: (t) => _tapText(t, 'Edit draft'),
      marker: 'Edit proposal draft',
    ),
    'edit message draft dialog': (
      page: messagePage,
      open: (t) => _tapText(t, 'Edit draft'),
      marker: 'Edit message draft',
    ),
    'new task dialog': (
      page: OperationsPage.new,
      open: (t) async {
        await _tapText(t, 'Tasks');
        await _tapText(t, 'New task');
      },
      marker: 'Due ',
    ),
    'record message form dialog': (
      page: conversationPage,
      open: (t) => _tapText(t, 'Record message'),
      marker: 'Review',
    ),
    'record message confirmation dialog': (
      page: conversationPage,
      open: (t) async {
        await _tapText(t, 'Record message');
        await t.enterText(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextField),
              )
              .last,
          'Confirmed the onboarding call for Thursday morning '
          'with both owners and their accountant.',
        );
        await _tapText(t, 'Review');
      },
      marker: 'Record this message?',
    ),
    'mail step-up proof dialog': (
      page: MailAdminTab.new,
      open: (t) => _tapText(t, 'Dispatch now'),
      marker: 'This action needs a fresh confirmation',
    ),
    'new meeting form dialog': (
      page: MeetingsAdminTab.new,
      open: (t) => _tapText(t, 'New meeting'),
      marker: 'Link to at least one record',
    ),
    'meeting date picker dialog': (
      page: MeetingsAdminTab.new,
      open: (t) async {
        await _tapText(t, 'New meeting');
        await _tapText(t, 'Change');
      },
      marker: 'Select date',
    ),
    'meeting time picker dialog': (
      page: MeetingsAdminTab.new,
      open: (t) async {
        await _tapText(t, 'New meeting');
        await _tapText(t, 'Change');
        await _tapText(t, 'OK');
      },
      marker: 'Select time',
    ),
    'create erasure request dialog': (
      page: PlatformAdminTab.new,
      open: (t) => _tapText(t, 'New request'),
      marker: 'New erasure request',
    ),
    'execute erasure dialog': (
      page: PlatformAdminTab.new,
      open: (t) => _tapText(t, 'Execute erasure'),
      marker: 'Execute erasure?',
    ),
    'reject erasure confirmation dialog': (
      page: PlatformAdminTab.new,
      open: (t) => _tapText(t, 'Reject'),
      marker: 'Reject erasure request?',
    ),
    'edit service price form dialog': (
      page: () => const ServicePriceDetailPage(id: 'price-1'),
      open: (t) => _tapText(t, 'Edit price'),
      marker: 'replaces the whole published price',
    ),
    'edit quote range form dialog': (
      page: () => const PricingRangeDetailPage(id: 'range-1'),
      open: (t) => _tapText(t, 'Edit range'),
      marker: 'Edit quote range',
    ),
    'pricing change step-up proof dialog': (
      page: () => const ServicePriceDetailPage(id: 'price-1'),
      open: (t) async {
        await _tapText(t, 'Edit price');
        await _tapText(t, 'Save price');
      },
      marker: 'This pricing change needs a fresh confirmation',
    ),
    'payments action step-up proof dialog': (
      page: PaymentsAdminTab.new,
      open: (t) async {
        await _tapText(t, 'Checkout');
        await _tapText(t, 'Dispatch notices');
        await _tap(
          t,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Dispatch notices'),
          ),
        );
      },
      marker: 'This payments action needs a fresh confirmation',
    ),
    'service price actions menu': (
      page: PricingAdminTab.new,
      open: (t) => _tapTooltip(t, 'Price actions'),
      marker: 'Edit price',
    ),
    'quote range actions menu': (
      page: PricingAdminTab.new,
      open: (t) async {
        await _tapText(t, 'Ranges');
        await _tapTooltip(t, 'Range actions');
      },
      marker: 'Deactivate',
    ),
    'team member actions menu': (
      page: TeamAdminTab.new,
      open: (t) => _tapTooltip(t, 'Member actions'),
      marker: 'Remove from workspace',
    ),
    'team role actions menu': (
      page: TeamAdminTab.new,
      open: (t) => _tapTooltip(t, 'Role actions'),
      marker: 'Edit',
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
          size: const Size(1280, 20000),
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
