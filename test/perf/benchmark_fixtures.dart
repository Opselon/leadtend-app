// BENCHMARK FIXTURES — synthetic, deterministic, test-code only.
//
// Real public data (79-service catalog, blog articles) comes from
// test/golden/real_public_data.dart. Staff/customer surfaces have no
// real capture in this repo (and must never ship one), so their
// benchmark volume is generated here with obviously synthetic values
// ("Benchmark Lead 042"). These fixtures exist only to measure build /
// scroll / rebuild cost at realistic volume; they are never shown in
// the app or in screenshots, and every result line names its fixture.
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/customer_dashboard.dart';
import 'package:leadtend_app/features/dashboard/domain/usecases/build_customer_dashboard.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';

/// Staff session with the view permissions the CRM lists gate on.
/// Permission gating itself is covered by the feature tests; here it
/// only unlocks the surfaces so they can be measured.
const benchmarkStaffSession = Session(
  user: AppUser(
    id: 'benchmark-staff',
    email: 'benchmark@example.invalid',
    displayName: 'Benchmark Staff',
  ),
  workspace: Workspace(id: 'benchmark', name: 'Benchmark', slug: 'benchmark'),
  role: 'admin',
  roleKey: 'admin',
  roleName: 'Admin',
  capabilities: Capabilities(
    roleKey: 'admin',
    roleName: 'Admin',
    permissions: [
      GrantedPermission(key: Perm.contactsView, scope: 'all'),
      GrantedPermission(key: Perm.accountsView, scope: 'all'),
      GrantedPermission(key: Perm.opportunitiesView, scope: 'all'),
      GrantedPermission(key: Perm.pipelineStagesView, scope: 'all'),
      GrantedPermission(key: Perm.leadsView, scope: 'all'),
    ],
  ),
);

const benchmarkCustomerSession = Session(
  user: AppUser(
    id: 'benchmark-customer',
    email: 'benchmark@example.invalid',
    displayName: 'Benchmark Customer',
  ),
  workspace: Workspace(id: 'benchmark', name: 'Benchmark', slug: 'benchmark'),
  role: 'sales_member',
  roleKey: 'customer',
  roleName: 'Customer',
  capabilities: Capabilities(
    roleKey: 'customer',
    roleName: 'Customer',
    permissions: [GrantedPermission(key: Perm.ordersView, scope: 'own')],
  ),
);

Page<Lead> benchmarkLeads({int count = 100}) => Page(
  items: [
    for (var i = 0; i < count; i++)
      Lead(
        JsonRecord({
          'id': 'benchmark-lead-$i',
          'business_name': 'Benchmark Lead ${i.toString().padLeft(3, '0')}',
          'status': LeadStatuses.all[i % LeadStatuses.all.length],
          'segment': 'benchmark-segment-${i % 6}',
          'city': 'Benchmark City ${i % 12}',
          'country_code': 'DE',
          'rating': 3.5 + (i % 15) / 10,
          'review_count': i * 3,
          'proposed_price_usd': 300 + i * 17,
        }),
      ),
  ],
  total: count,
  limit: count,
  offset: 0,
);

Page<DirectoryContact> benchmarkContacts({int count = 100}) => Page(
  items: [
    for (var i = 0; i < count; i++)
      DirectoryContact(
        id: 'benchmark-contact-$i',
        fullName: 'Benchmark Contact ${i.toString().padLeft(3, '0')}',
        accountName: 'Benchmark Account ${i % 20}',
        jobTitle: 'Benchmark Role ${i % 8}',
      ),
  ],
  total: count,
  limit: count,
  offset: 0,
);

Page<DirectoryAccount> benchmarkAccounts({int count = 100}) => Page(
  items: [
    for (var i = 0; i < count; i++)
      DirectoryAccount(
        id: 'benchmark-account-$i',
        name: 'Benchmark Account ${i.toString().padLeft(3, '0')}',
        industry: 'Benchmark Industry ${i % 9}',
        city: 'Benchmark City ${i % 12}',
        countryCode: 'DE',
        contactCount: i % 14,
        opportunityCount: i % 5,
      ),
  ],
  total: count,
  limit: count,
  offset: 0,
);

const benchmarkStages = <PipelineStage>[
  PipelineStage(id: 'benchmark-stage-0', name: 'Discovery', position: 0),
  PipelineStage(id: 'benchmark-stage-1', name: 'Qualified', position: 1),
  PipelineStage(id: 'benchmark-stage-2', name: 'Proposal', position: 2),
  PipelineStage(id: 'benchmark-stage-3', name: 'Negotiation', position: 3),
  PipelineStage(id: 'benchmark-stage-4', name: 'Won', position: 4, isWon: true),
  PipelineStage(
    id: 'benchmark-stage-5',
    name: 'Lost',
    position: 5,
    isLost: true,
  ),
];

Page<Opportunity> benchmarkOpportunities({int count = 100}) => Page(
  items: [
    for (var i = 0; i < count; i++)
      Opportunity(
        id: 'benchmark-opportunity-$i',
        stageId: benchmarkStages[i % benchmarkStages.length].id,
        name: 'Benchmark Opportunity ${i.toString().padLeft(3, '0')}',
        status: opportunityStatuses[i % opportunityStatuses.length],
        accountName: 'Benchmark Account ${i % 20}',
        amountUsd: 500 + i * 43,
      ),
  ],
  total: count,
  limit: count,
  offset: 0,
);

/// Customer dashboard at volume: 40 orders, 12 bookings, invoices +
/// payments, so the timeline carries ~90 milestones. Built through the
/// real BuildCustomerDashboard use case (same derivation as production).
CustomerDashboard benchmarkDashboard() {
  final now = DateTime(2026, 12, 27, 12);
  final orders = [
    for (var i = 0; i < 40; i++)
      Order(
        JsonRecord({
          'id': 'benchmark-order-$i',
          'service_code': 'benchmark-service-${i % 10}',
          'service_name': 'Benchmark Service ${i % 10}',
          'tier_key': i.isEven ? 'growth' : 'starter',
          'status': i % 5 == 0 ? 'in_progress' : 'completed',
          'payment_status': i % 5 == 0 ? 'pending' : 'paid',
          'billing_period': i.isEven ? 'monthly' : 'one_time',
          'currency': 'USD',
          'total_minor': 29000 + i * 1100,
          'contract_version': '2026-12-26.3',
          'contract_accepted_at': now
              .subtract(Duration(days: 120 - i * 2))
              .toIso8601String(),
          'created_at': now
              .subtract(Duration(days: 121 - i * 2))
              .toIso8601String(),
        }),
      ),
  ];
  final bookings = [
    for (var i = 0; i < 12; i++)
      Booking(
        JsonRecord({
          'id': 'benchmark-booking-$i',
          'status': 'confirmed',
          'service': 'Benchmark Consultation',
          'slot_start': now.add(Duration(days: i - 4)).toIso8601String(),
          'created_at': now.subtract(Duration(days: 30 - i)).toIso8601String(),
        }),
      ),
  ];
  final billing = Billing(
    invoices: [
      for (var i = 0; i < 20; i++)
        JsonRecord({
          'id': 'benchmark-invoice-$i',
          'number': 'BENCH-$i',
          'status': i == 0 ? 'open' : 'paid',
          'total_minor': 29000 + i * 500,
          'created_at': now
              .subtract(Duration(days: 100 - i * 4))
              .toIso8601String(),
        }),
    ],
    payments: [
      for (var i = 0; i < 19; i++)
        JsonRecord({
          'id': 'benchmark-payment-$i',
          'status': 'paid',
          'amount_minor': 29000 + i * 500,
          'paid_at': now.subtract(Duration(days: 99 - i * 4)).toIso8601String(),
        }),
    ],
    subscriptions: [
      for (var i = 0; i < 6; i++)
        JsonRecord({
          'id': 'benchmark-subscription-$i',
          'plan_name': 'Benchmark Plan $i',
          'status': 'active',
          'current_period_end': now
              .add(Duration(days: 10 + i * 7))
              .toIso8601String(),
        }),
    ],
  );
  return BuildCustomerDashboard.call(
    orders: orders,
    billing: billing,
    bookings: bookings,
    now: now,
  );
}

/// Blog at volume. The real capture has 6 articles; this labelled
/// synthetic set measures the list at 60 (a year of weekly posts).
List<Article> benchmarkArticles({int count = 60}) => [
  for (var i = 0; i < count; i++)
    Article(
      title:
          'Benchmark article ${i.toString().padLeft(2, '0')} about '
          'local growth topic ${i % 9}',
      url: 'https://example.invalid/blog/benchmark-$i',
      description:
          'Synthetic benchmark summary used only to measure list '
              'rendering cost at volume. ' *
          4,
      category: 'Benchmark ${i % 5}',
      publishedAt: DateTime(2026, 12, 27).subtract(Duration(days: i * 6)),
    ),
];

List<AppRelease> benchmarkReleases({int count = 10}) => [
  for (var i = 0; i < count; i++)
    AppRelease(
      tag: 'v0.${18 - i}.0',
      name: 'Benchmark release ${18 - i}',
      url: 'https://example.invalid/releases/$i',
      notes: 'Synthetic benchmark release notes.',
      publishedAt: DateTime(2026, 12, 27).subtract(Duration(days: i * 9)),
    ),
];

List<RoadmapItem> benchmarkRoadmap({int count = 20}) => [
  for (var i = 0; i < count; i++)
    RoadmapItem(
      number: 100 + i,
      title: 'Benchmark roadmap item ${i.toString().padLeft(2, '0')}',
      url: 'https://example.invalid/issues/${100 + i}',
      labels: const ['benchmark'],
    ),
];

List<Bookmark> benchmarkBookmarks({int count = 60}) => [
  for (var i = 0; i < count; i++)
    Bookmark(
      kind: i.isEven ? 'service' : 'article',
      id: 'benchmark-bookmark-$i',
      title: 'Benchmark Bookmark ${i.toString().padLeft(2, '0')}',
      route: '/services/benchmark-$i',
      subtitle: 'Benchmark',
    ),
];
