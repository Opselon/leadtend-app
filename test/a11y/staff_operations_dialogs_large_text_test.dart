// Large-text layout on the staff list-page and operations
// dialogs — team and roles (add, invite, change role, remove,
// legal evidence, revoke invitation, create/edit/delete role),
// pricing (service price, plan tier, add-on and quote range
// create/edit/delete/deactivate), admin invoices (create,
// detail, edit draft/notes, delete, mark status, send and its
// outcome, printable document), admin payments (record,
// checkout catalog sync, refund execution, billing-notice
// dispatch, webhook reprocess and its result), admin bookings
// (availability, confirm/decline/cancel/reschedule/attendance,
// catalog host and event-type create/edit, calendar sync, feed
// token, busy-block add/delete) and bulk actions (lead
// assign/tag/edit/purge, approval bulk decision and report):
// each dialog is opened through its real production button on
// its real list page and must render without overflow at
// accessibility text sizes on a narrow phone and on desktop,
// in both themes, and pass the tap-target and labeled-target
// guidelines. These are the staff dialogs beyond the detail
// pages probed earlier.
//
// Fixture rows are test-only (example.com people and businesses
// with long names, titles and notes so wrapping is exercised);
// no real customer data. Dependencies: the list pages under
// test plus the operations/leads/bookings repositories,
// overridden here (the shared fake operations repository plus
// small local fakes) so no network is touched. Staff modules
// render only under the granted permission keys, mirroring
// /permissions/me; the full staff key set for these surfaces is
// granted so every permission-gated dialog opener is present.
// Card billing stays honestly inactive: the catalog-sync dialog
// is probed with the server reporting Paddle/MoonPay sync not
// configured, exactly as the fake repository seeds it.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/approval_center_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/bookings_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/invoices_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/payments_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/pricing_admin_tab.dart';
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
    items: [
      approvalItem(
        kind: ApprovalKind.messageDraft,
        id: 'draft-1',
        businessName: _business,
        title: 'Your managed website and CRM proposal, as discussed',
        excerpt:
            'Hello, thank you for the call. As promised, here is '
            'the written proposal covering the managed website.',
        createdAt: DateTime.utc(2026, 12, 28, 11),
      ),
      approvalItem(
        kind: ApprovalKind.proposalDraft,
        id: 'proposal-1',
        businessName: _business,
        title: 'Managed website, online booking and CRM proposal',
        status: 'draft',
        version: 2,
        createdAt: DateTime.utc(2026, 12, 28, 11, 30),
      ),
    ],
  );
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
  repo.evidence = const LegalEvidence(
    userId: 'user-1',
    acceptances: [
      JsonRecord({
        'document_key': 'terms_of_service_and_acceptable_use',
        'document_version': '2026-12-26.3',
        'source': 'signup_confirmation',
        'ip_address': '203.0.113.10',
        'accepted_at': '2026-12-29T00:00:00Z',
      }),
    ],
    events: [
      JsonRecord({
        'event_type': 'password_changed_after_security_review',
        'source': 'account_settings',
        'created_at': '2026-12-29T01:00:00Z',
      }),
    ],
    marketingEvents: [
      JsonRecord({
        'action': 'marketing_consent_withdrawn',
        'source': 'email_unsubscribe_link',
        'created_at': '2026-12-29T02:00:00Z',
      }),
    ],
  );
  repo.invitationItems = const [
    TeamInvitation(
      JsonRecord({
        'id': 'invitation-1',
        'email': 'pending.invitation-recipient@example.com',
        'role_id': 'role-sales',
        'role_key': 'sales',
        'role_name': 'Sales and customer success',
        'status': 'pending',
        'expires_at': '2027-01-15T00:00:00Z',
        'created_at': '2026-12-27T00:00:00Z',
      }),
    ),
  ];
  repo.roleItems = const [
    WorkspaceRole(
      JsonRecord({
        'id': 'role-admin',
        'role_key': 'admin',
        'display_name': 'Workspace administrator',
        'is_system': true,
        'member_count': 1,
        'permissions': [
          {'key': 'team.manage', 'scope': 'all'},
        ],
      }),
    ),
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
  repo.catalogItems = const [
    PermissionCatalogItem({
      'key': 'leads.view',
      'label': 'View leads and their qualification history',
      'description':
          'See lead records, analysis summaries and the full '
          'qualification timeline for every business.',
      'category': 'Leads and qualification',
      'sensitive': false,
      'supported_scopes': ['all', 'assigned', 'own'],
    }),
    PermissionCatalogItem({
      'key': 'tasks.view',
      'label': 'View follow-up tasks',
      'category': 'Tasks and follow-up',
      'sensitive': false,
      'supported_scopes': ['all'],
    }),
  ];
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
  repo.tierItems = const [
    JsonRecord({
      'id': 'tier-growth',
      'service_code': 'managed_website',
      'service_name': _serviceName,
      'tier_key': 'growth',
      'name': 'Growth plan with booking and CRM follow-up',
      'price_usd': 990,
      'billing_period': 'monthly',
      'is_recommended': true,
      'is_active': true,
    }),
  ];
  repo.addonItems = const [
    JsonRecord({
      'addon_key': 'extra-pages',
      'title': 'Extra designed pages and service sections',
      'description':
          'Additional designed pages for every service the '
          'business offers, with booking calls to action.',
      'category': 'Design and content',
      'price_percent': 12,
      'min_price_usd': 90,
      'is_active': true,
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
  repo.configItems = const [
    PricingConfigEntry({
      'service_code': 'managed_website',
      'service_title': _serviceName,
      'quotable': true,
    }),
    PricingConfigEntry({
      'service_code': 'search_optimisation',
      'service_title': 'Search optimisation and local listings care',
      'quotable': false,
    }),
  ];
  repo.invoiceItems = [
    const AdminInvoice(
      JsonRecord({
        'id': 'invoice-1',
        'number': 'INV-2026-001',
        'customer_name': _memberName,
        'customer_email': 'alexandra.example-wellington@example.com',
        'customer_company': _business,
        'currency': 'USD',
        'status': 'draft',
        'subtotal_minor': 10000,
        'discount_percent': 10,
        'tax_percent': 0,
        'total_minor': 9000,
        'issue_date': '2026-12-28',
        'due_date': '2027-01-27',
        'notes':
            'First invoice covering the managed website setup '
            'and the first month of CRM onboarding support.',
        'created_at': '2026-12-28T10:00:00Z',
        'updated_at': '2026-12-28T10:00:00Z',
        'items': [
          {
            'id': 'item-1',
            'description':
                'Managed website setup with online booking and '
                'CRM onboarding for the whole team',
            'quantity': 1,
            'unit_amount_minor': 10000,
            'sort_order': 0,
          },
        ],
      }),
    ),
  ];
  repo.paymentItems = const [
    AdminPayment(
      JsonRecord({
        'id': 'payment-1',
        'contract_id': 'contract-1',
        'amount_usd': 531,
        'status': 'recorded',
        'paid_at': '2026-12-28T10:00:00Z',
        'method': 'bank transfer',
        'reference': 'EXAMPLE-REFERENCE-2026-001',
        'notes': 'First monthly payment received by bank transfer',
        'created_at': '2026-12-28T10:00:00Z',
      }),
    ),
  ];
  repo.contractItems = const [
    AdminContract(
      JsonRecord({
        'id': 'contract-1',
        'title':
            'Managed website, online booking and CRM onboarding '
            'retainer for Example International Business Services',
        'status': 'active',
        'contract_value_usd': 6372,
        'pricing_model': 'monthly retainer',
        'starts_on': '2026-12-01',
        'created_at': '2026-12-01T00:00:00Z',
      }),
    ),
  ];
  repo.unreconciledItems = const [
    UnreconciledEvent({
      'provider': 'paddle',
      'event_id': 'evt_example_unreconciled_001',
      'event_type': 'transaction.completed',
      'reconciliation_status': 'unreconciled',
      'processing_note': 'No matching order was found for this provider event',
      'occurred_at': '2026-12-28T09:00:00Z',
      'received_at': '2026-12-28T09:01:00Z',
      'reprocess_count': 0,
    }),
  ];
  repo.bookingSettingsValue = const BookingSettings(
    configured: true,
    enabled: true,
    timezone: 'Europe/Berlin',
    workingHours: 'mon-fri:09:00-17:00',
    slotMinutes: 30,
    bufferMinutes: 10,
    leadTimeHours: 24,
    horizonDays: 30,
    holdMinutes: 15,
    effectiveSource: 'admin',
  );
  Booking booking(String id, String status) => Booking(
    JsonRecord({
      'id': id,
      'status': status,
      'slot_start': '2027-02-01T10:00:00Z',
      'slot_end': '2027-02-01T10:30:00Z',
      'timezone': 'Europe/Berlin',
      'name': _memberName,
      'company': _business,
      'email': 'alexandra.example-wellington@example.com',
      'service': 'Product walkthrough and onboarding planning call',
      'message':
          'We still take every booking by phone and would like '
          'to see the managed website and CRM together.',
      'email_notification_status': 'sent',
      'admin_email_status': 'not_configured',
      'created_at': '2026-12-28T10:00:00Z',
    }),
  );
  repo.bookingItems = [
    booking('booking-pending', 'pending'),
    booking('booking-confirmed', 'confirmed'),
  ];
  repo.bookingHostItems = const [
    BookingHost(
      id: 'host-1',
      slug: 'alexandra-example-wellington',
      displayName: _memberName,
      email: 'alexandra.example-wellington@example.com',
      timezone: 'Europe/Berlin',
      workingHours: 'mon-fri:09:00-17:00',
      enabled: true,
      sortOrder: 0,
      syncProvider: 'none',
      syncStatus: 'not_configured',
      syncDetail: 'No calendar sync provider is configured for this host.',
      busyBlockCount: 1,
    ),
  ];
  repo.bookingEventTypeItems = const [
    BookingEventType(
      id: 'event-type-1',
      hostId: 'host-1',
      slug: 'product-walkthrough',
      name: 'Product walkthrough and onboarding planning call',
      description:
          'A walkthrough of the managed website, online booking '
          'and CRM follow-up for the whole team.',
      location: 'Video call',
      durationMinutes: 30,
      enabled: true,
      sortOrder: 0,
    ),
  ];
  repo.bookingBusyBlockItems = [
    BookingBusyBlock(
      id: 'block-1',
      hostId: 'host-1',
      startsAt: DateTime.utc(2027, 2, 2, 9),
      endsAt: DateTime.utc(2027, 2, 2, 17),
      source: 'manual',
      summary: 'Team training day — no customer calls scheduled',
    ),
  ];
  return repo;
}

final class _FixtureLeadsRepository extends Fake implements LeadsRepository {
  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async {
    final items = [
      const Lead(
        JsonRecord({
          'id': 'lead-1',
          'business_name': _business,
          'status': 'qualified',
          'segment': 'no_website',
          'city': 'Berlin',
          'country_code': 'DE',
        }),
      ),
      const Lead(
        JsonRecord({
          'id': 'lead-2',
          'business_name': 'Example Rival Consulting Group Berlin Mitte',
          'status': 'new',
          'segment': 'no_website',
          'city': 'Berlin',
          'country_code': 'DE',
        }),
      ),
    ];
    return Ok(Page(items: items, total: items.length, limit: limit, offset: 0));
  }

  @override
  Future<Result<List<LeadTag>>> allTags() async => const Ok([
    LeadTag(
      JsonRecord({
        'id': 'tag-1',
        'name': 'Website upgrade — decision maker confirmed',
        'lead_count': 8,
      }),
    ),
    LeadTag(
      JsonRecord({
        'id': 'tag-2',
        'name': 'No website — high priority',
        'lead_count': 17,
      }),
    ),
  ]);
}

final class _FixtureBookingsRepository extends Fake
    implements BookingsRepository {
  @override
  Future<Result<BookingAvailability>> availability() async => Ok(
    BookingAvailability(
      configured: true,
      timezone: 'Europe/Berlin',
      slots: [
        (
          startsAt: DateTime.utc(2027, 2, 3, 10),
          endsAt: DateTime.utc(2027, 2, 3, 10, 30),
        ),
        (
          startsAt: DateTime.utc(2027, 2, 3, 11),
          endsAt: DateTime.utc(2027, 2, 3, 11, 30),
        ),
      ],
    ),
  );

  @override
  Future<Result<Cached<Page<Booking>>>> myBookings({
    int limit = 100,
    int offset = 0,
  }) async => throw UnimplementedError();
}

const _permissions = <String>[
  Perm.teamView,
  Perm.teamManage,
  Perm.rolesView,
  Perm.rolesManage,
  Perm.legalConsentView,
  Perm.pricingView,
  Perm.pricingManage,
  Perm.servicesView,
  Perm.paymentsView,
  Perm.paymentsManage,
  Perm.contractsView,
  Perm.bookingsView,
  Perm.bookingsManage,
  Perm.leadsView,
  Perm.leadsBulkAssign,
  Perm.leadsBulkTag,
  Perm.leadsBulkUpdate,
  Perm.leadsPurgeCoordinates,
  Perm.tagsView,
  Perm.tagsAssign,
  Perm.approvalsView,
  Perm.approvalsDecide,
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
      leadsRepositoryProvider.overrideWithValue(_FixtureLeadsRepository()),
      bookingsRepositoryProvider.overrideWithValue(
        _FixtureBookingsRepository(),
      ),
    ],
    // A real router: list pages read GoRouter state while
    // building (back affordance), exactly as in production.
    child: MaterialApp.router(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(body: page),
          ),
          GoRoute(
            path: '/crm/leads/:id',
            builder: (context, state) =>
                const Scaffold(body: Text('Lead detail')),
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

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  // Tall viewport: scrollable lists only build on-screen rows,
  // so a short viewport would leave sections below the fold
  // unprobed at 2.0x text.
  Size size = const Size(360, 40000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  final target = finder.first;
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(target);
  // Dialog-open fetches (role catalog, contract picker, booking
  // availability) resolve through the fixture repositories.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

/// One dialog probe: the list page it opens from, the real
/// production controls tapped in order to open it, and a content
/// marker proving the dialog itself rendered (not just the page
/// behind it).
typedef _DialogProbe = ({
  String name,
  Widget Function() page,
  List<Finder Function()> steps,
  String marker,
});

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget teamPage() => const TeamAdminTab();
  Widget pricingPage() => const PricingAdminTab();
  Widget invoicesPage() => const InvoicesAdminTab();
  Widget paymentsPage() => const PaymentsAdminTab();
  Widget bookingsPage() => const BookingsAdminTab();
  Widget leadsPage() => const LeadsPage();
  Widget approvalsPage() => const ApprovalCenterTab();

  Finder Function() text(String value) =>
      () => find.text(value);
  Finder Function() containing(String value) =>
      () => find.textContaining(value);
  Finder Function() tooltip(String value) =>
      () => find.byTooltip(value);
  Finder Function() key(String value) =>
      () => find.byKey(Key(value));

  _DialogProbe probe(
    String name,
    Widget Function() page,
    List<Finder Function()> steps,
    String marker,
  ) => (name: name, page: page, steps: steps, marker: marker);

  // Steps that first open the invoice detail dialog, inside
  // which the invoice action dialogs live.
  List<Finder Function()> invoiceDetail(Finder Function() action) => [
    containing('Invoice INV-2026-001'),
    action,
  ];
  // Steps that select two leads, revealing the bulk bar.
  List<Finder Function()> selectLeads(Finder Function() action) => [
    key('leads-select-toggle'),
    key('lead-select-lead-1'),
    key('lead-select-lead-2'),
    action,
  ];
  // Steps that open the booking catalog segment.
  List<Finder Function()> catalog(Finder Function() action) => [
    text('Catalog'),
    action,
  ];

  final probes = <_DialogProbe>[
    // Team and roles.
    probe('add team member', teamPage, [text('Add member')], 'Add team member'),
    probe('invite team member', teamPage, [
      text('Invite'),
    ], 'Invite team member'),
    probe('change member role', teamPage, [
      tooltip('Member actions'),
      text('Change role'),
    ], 'currently holds'),
    probe('remove team member', teamPage, [
      tooltip('Member actions'),
      text('Remove from workspace'),
    ], 'Remove team member?'),
    probe('legal evidence confirmation', teamPage, [
      tooltip('Member actions'),
      text('Legal evidence'),
    ], 'View legal evidence?'),
    probe('legal evidence result', teamPage, [
      tooltip('Member actions'),
      text('Legal evidence'),
      text('View evidence'),
    ], 'Legal acceptances'),
    probe('revoke invitation', teamPage, [
      tooltip('Revoke invitation'),
    ], 'Revoke invitation?'),
    probe('create role', teamPage, [text('New role')], 'New custom role'),
    probe('edit role', teamPage, [
      tooltip('Role actions'),
      text('Edit'),
    ], 'Edit role'),
    probe('delete role', teamPage, [
      tooltip('Role actions'),
      text('Delete'),
    ], 'Delete role?'),
    // Pricing: service prices, tiers, add-ons, quote ranges.
    probe('create service price', pricingPage, [
      text('New price'),
    ], 'New service price'),
    probe('edit service price', pricingPage, [
      tooltip('Price actions'),
      text('Edit price'),
    ], 'Edit service price'),
    probe('deactivate service price', pricingPage, [
      tooltip('Price actions'),
      text('Deactivate'),
    ], 'Deactivate price?'),
    probe('delete service price', pricingPage, [
      tooltip('Price actions'),
      text('Delete'),
    ], 'Delete service price?'),
    probe('edit plan tier', pricingPage, [
      text('Tiers'),
      tooltip('Edit tier price'),
    ], 'Edit plan tier'),
    probe('edit add-on price', pricingPage, [
      text('Add-ons'),
      tooltip('Edit add-on price'),
    ], 'Edit add-on price'),
    probe('create quote range', pricingPage, [
      text('Ranges'),
      text('New range'),
    ], 'New quote range'),
    probe('deactivate quote range', pricingPage, [
      text('Ranges'),
      tooltip('Range actions'),
      text('Deactivate'),
    ], 'Deactivate range?'),
    probe('delete quote range', pricingPage, [
      text('Ranges'),
      tooltip('Range actions'),
      text('Delete'),
    ], 'Delete quote range?'),
    // Admin invoices.
    probe('create invoice', invoicesPage, [text('New invoice')], 'New invoice'),
    probe('invoice detail', invoicesPage, [
      containing('Invoice INV-2026-001'),
    ], 'Line items'),
    probe(
      'edit draft invoice',
      invoicesPage,
      invoiceDetail(text('Edit draft')),
      'Edit draft invoice',
    ),
    probe(
      'edit invoice notes',
      invoicesPage,
      invoiceDetail(text('Edit notes')),
      'Edit invoice notes',
    ),
    probe(
      'delete draft invoice',
      invoicesPage,
      invoiceDetail(text('Delete draft')),
      'Delete draft invoice?',
    ),
    probe(
      'mark invoice status',
      invoicesPage,
      invoiceDetail(text('Mark unpaid')),
      'Mark invoice unpaid?',
    ),
    probe(
      'send invoice confirmation',
      invoicesPage,
      invoiceDetail(text('Send to customer')),
      'Send invoice to customer?',
    ),
    probe(
      'invoice send outcome',
      invoicesPage,
      invoiceDetail(text('Send to customer')),
      'Invoice send outcome',
    ),
    probe(
      'printable invoice',
      invoicesPage,
      invoiceDetail(text('Print document')),
      'Printable invoice',
    ),
    // Admin payments and checkout operations.
    probe('record payment', paymentsPage, [
      text('Record payment'),
    ], 'Record payment'),
    probe('run catalog sync', paymentsPage, [
      text('Checkout'),
      text('Run sync'),
    ], 'Run catalog sync'),
    probe('execute refund', paymentsPage, [
      text('Checkout'),
      text('Execute refund'),
    ], 'Execute refund'),
    probe('dispatch billing notices', paymentsPage, [
      text('Checkout'),
      text('Dispatch notices'),
    ], 'Dispatch billing notices'),
    probe('reprocess webhook event', paymentsPage, [
      text('Unreconciled'),
      text('Reprocess'),
    ], 'Reprocess webhook event?'),
    // Admin bookings and the booking catalog.
    probe('booking availability', bookingsPage, [
      text('Edit availability'),
    ], 'Booking availability'),
    probe('confirm booking', bookingsPage, [
      text('Confirm'),
    ], 'Confirm booking'),
    probe('decline booking', bookingsPage, [
      text('Decline'),
    ], 'Decline booking'),
    probe('reschedule booking', bookingsPage, [
      text('Reschedule'),
    ], 'Reschedule booking'),
    probe('cancel booking', bookingsPage, [text('Cancel')], 'Cancel booking'),
    probe('mark booking completed', bookingsPage, [
      text('Mark completed'),
    ], 'Mark completed'),
    probe('mark booking no-show', bookingsPage, [
      text('Mark no-show'),
    ], 'Mark no-show'),
    probe(
      'add booking host',
      bookingsPage,
      catalog(text('Add host')),
      'Add booking host',
    ),
    probe(
      'edit booking host',
      bookingsPage,
      catalog(text('Edit host')),
      'Edit booking host',
    ),
    probe(
      'add booking event type',
      bookingsPage,
      catalog(text('Add event type')),
      'Add event type',
    ),
    probe(
      'edit booking event type',
      bookingsPage,
      catalog(text('Edit event type')),
      'Edit event type',
    ),
    probe(
      'sync booking calendar',
      bookingsPage,
      catalog(text('Sync calendar')),
      'Sync calendar for',
    ),
    probe(
      'create booking feed token',
      bookingsPage,
      catalog(text('Create feed token')),
      'Create feed token',
    ),
    probe(
      'add booking busy block',
      bookingsPage,
      catalog(text('Busy blocks')),
      'Add busy block',
    ),
    probe(
      'delete booking busy block',
      bookingsPage,
      catalog(text('Busy blocks')),
      'Delete busy block',
    ),
    // Bulk actions: leads and approvals.
    probe(
      'bulk assign leads',
      leadsPage,
      selectLeads(key('bulk-assign-button')),
      'Assign 2 leads',
    ),
    probe(
      'bulk tag leads',
      leadsPage,
      selectLeads(key('bulk-tag-button')),
      'Tag 2 leads',
    ),
    probe(
      'bulk edit leads',
      leadsPage,
      selectLeads(key('bulk-edit-button')),
      'Bulk edit 2 leads',
    ),
    probe('purge expired coordinates', leadsPage, [
      key('leads-purge-button'),
    ], 'Purge expired coordinates?'),
    probe('bulk approve approvals', approvalsPage, [
      text('Select all shown'),
      text('Approve 2'),
    ], 'Approve 2'),
    probe('bulk reject approvals', approvalsPage, [
      text('Select all shown'),
      text('Reject 2'),
    ], 'Reject 2'),
    probe('reprocess webhook result', paymentsPage, [
      text('Unreconciled'),
      text('Reprocess'),
    ], 'Reprocess result'),
    probe(
      'booking feed token result',
      bookingsPage,
      catalog(text('Create feed token')),
      'Copy the feed URL now',
    ),
    probe(
      'booking calendar sync result',
      bookingsPage,
      catalog(text('Sync calendar')),
      'Calendar sync for',
    ),
    probe('bulk approval report', approvalsPage, [
      text('Select all shown'),
      text('Approve 2'),
    ], 'Bulk approve:'),
  ];

  // Dialogs whose final step is a submit inside the dialog
  // itself, plus the two busy-block dialogs that need the
  // blocks list loaded first: handled by name so the probe
  // table above stays a plain opener list.
  Future<void> openDialog(WidgetTester tester, _DialogProbe probe) async {
    for (final step in probe.steps) {
      await _tap(tester, step());
    }
    switch (probe.name) {
      case 'invoice send outcome':
        // Confirm the send inside its confirmation dialog; the
        // outcome dialog replaces it with the server result.
        await _tap(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Send invoice'),
          ),
        );
      case 'add booking busy block':
        await _tap(tester, find.text('Add busy block'));
      case 'delete booking busy block':
        await _tap(tester, find.byTooltip('Delete busy block'));
      case 'reprocess webhook result':
        await _tap(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Reprocess'),
          ),
        );
      case 'booking feed token result':
        await _tap(tester, find.text('Create token'));
      case 'booking calendar sync result':
        await _tap(tester, find.text('Sync now'));
      case 'bulk approval report':
        await _tap(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Approve'),
          ),
        );
    }
    // Invoice actions stack their dialog over the invoice
    // detail dialog, so the probed dialog is the last one.
    expect(
      find.byType(AlertDialog),
      findsWidgets,
      reason: '${probe.name} dialog did not open',
    );
    expect(
      find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.textContaining(probe.marker),
      ),
      findsWidgets,
      reason: '${probe.name} dialog marker "${probe.marker}" missing',
    );
  }

  for (final probe in probes) {
    group('${probe.name} dialog at large text', () {
      Future<void> pumpDialog(
        WidgetTester tester, {
        required bool light,
        required double scale,
        Size size = const Size(360, 40000),
      }) async {
        await _pump(
          tester,
          _app(probe.page(), light: light, scale: scale),
          size: size,
        );
        await openDialog(tester, probe);
      }

      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await pumpDialog(tester, light: light, scale: scale);
              expect(
                tester.takeException(),
                isNull,
                reason: '${probe.name} dialog overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await pumpDialog(
          tester,
          light: false,
          scale: 2,
          size: const Size(1280, 20000),
        );
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpDialog(tester, light: true, scale: 1.3);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
