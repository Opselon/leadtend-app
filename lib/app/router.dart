import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/app/welcome_page.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/pages/invitation_page.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:leadtend_app/features/auth/presentation/pages/password_pages.dart';
import 'package:leadtend_app/features/auth/presentation/pages/register_page.dart';
import 'package:leadtend_app/features/b2b_commerce/b2b_commerce.dart';
import 'package:leadtend_app/features/billing/presentation/pages/billing_page.dart';
import 'package:leadtend_app/features/bookings/presentation/pages/bookings_page.dart';
import 'package:leadtend_app/features/bookings/presentation/pages/public_booking_page.dart';
import 'package:leadtend_app/features/content_business/content_business.dart';
import 'package:leadtend_app/features/crm_ai/presentation/pages/ai_page.dart';
import 'package:leadtend_app/features/crm_analytics/presentation/pages/analytics_page.dart';
import 'package:leadtend_app/features/crm_bi/presentation/pages/bi_page.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/pages/communication_templates_page.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/pages/crm_completeness_page.dart';
import 'package:leadtend_app/features/crm_dashboard/presentation/pages/crm_dashboard_page.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_detail_pages.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_page.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/pages/email_domain_checks_page.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/pages/email_templates_page.dart';
import 'package:leadtend_app/features/crm_enrichment/presentation/pages/enrichment_page.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/pages/enrichment_jobs_page.dart';
import 'package:leadtend_app/features/crm_growth/presentation/pages/growth_detail_pages.dart';
import 'package:leadtend_app/features/crm_growth/presentation/pages/growth_page.dart';
import 'package:leadtend_app/features/crm_insights/presentation/pages/insights_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/lead_detail_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/negotiation_board_page.dart';
import 'package:leadtend_app/features/crm_library/presentation/pages/library_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/approval_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/task_detail_page.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/pages/outreach_page.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/opportunity_detail_page.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/pipeline_page.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/pages/prospecting_page.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/pages/sender_profiles_page.dart';
import 'package:leadtend_app/features/customer_onboarding/customer_onboarding.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/customer_dashboard_page.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/my_services_page.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/notifications_page.dart';
import 'package:leadtend_app/features/explore/explore.dart';
import 'package:leadtend_app/features/intelligence/presentation/pages/intelligence_page.dart';
import 'package:leadtend_app/features/orders/presentation/pages/order_detail_page.dart';
import 'package:leadtend_app/features/orders/presentation/pages/orders_page.dart';
import 'package:leadtend_app/features/profile/presentation/pages/profile_page.dart';
import 'package:leadtend_app/features/services/presentation/pages/service_detail_page.dart';
import 'package:leadtend_app/features/services/presentation/pages/services_page.dart';
import 'package:leadtend_app/features/settings/presentation/controllers/settings_controller.dart';
import 'package:leadtend_app/features/settings/presentation/pages/settings_page.dart';
import 'package:leadtend_app/features/shared_documents/shared_documents.dart';
import 'package:leadtend_app/features/support/presentation/pages/chat_pages.dart';
import 'package:leadtend_app/features/support/presentation/pages/support_page.dart';
import 'package:material_ui/material_ui.dart';

/// Declarative routing with auth + permission guards. Deep links to admin
/// routes without the permission land on an honest 403 screen; the backend
/// independently enforces RBAC/RLS on every request.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.listen(settingsControllerProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  bool signedIn() => ref.read(authControllerProvider) is AuthSignedIn;
  bool unknown() => ref.read(authControllerProvider) is AuthUnknown;
  Capabilities capabilities() => ref.read(capabilitiesProvider);

  const publicPaths = {
    '/welcome',
    '/login',
    '/register',
    '/forgot-password',
    '/reset-password',
    '/verify-email',
    '/accept-invitation',
    '/explore',
    '/blog',
    '/updates',
    '/more',
    '/search',
    '/bookmarks',
    '/pricing',
    '/compare',
    '/faq',
    '/how-it-works',
    '/industries',
    '/about',
    '/status',
    '/services',
    '/support',
    '/book',
    '/shared-link',
    '/settings',
  };
  bool isPublic(String location) =>
      publicPaths.contains(location) ||
      location.startsWith('/services/') ||
      location.startsWith('/blog/') ||
      location.startsWith('/legal/');

  String? guard(String permission, String location) {
    if (!capabilities().has(permission)) return '/forbidden/$permission';
    return null;
  }

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final location = state.matchedLocation;
      if (unknown()) return location == '/splash' ? null : '/splash';
      if (!signedIn()) {
        final settings = ref.read(settingsControllerProvider);
        // First run: welcome before sign-in, but never hijack a deep
        // link into a public section. Wait for preferences to load so
        // returning users do not flash the welcome screen.
        final entry =
            location == '/' ||
            location == '/home' ||
            location == '/splash' ||
            location == '/login';
        if (entry && !settings.loaded) {
          return location == '/splash' ? null : '/splash';
        }
        if (entry && !settings.onboardingSeen) {
          return location == '/welcome' ? null : '/welcome';
        }
        if (isPublic(location)) return null;
        if (entry) return '/explore';
        return '/login';
      }
      if (location == '/splash' ||
          location == '/login' ||
          location == '/register' ||
          location == '/') {
        return '/home';
      }
      // Permission guards for deep links.
      if (location.startsWith('/crm/leads')) {
        return guard(Perm.leadsView, location);
      }
      if (location == '/crm/negotiation') {
        return guard(Perm.negotiationView, location);
      }
      if (location.startsWith('/crm/directory/contacts/')) {
        return guard(Perm.contactsView, location);
      }
      if (location.startsWith('/crm/directory/accounts/')) {
        return guard(Perm.accountsView, location);
      }
      if (location == '/crm/directory') {
        final caps = capabilities();
        final allowed = caps.hasAny(const [
          Perm.contactsView,
          Perm.accountsView,
        ]);
        return allowed ? null : '/forbidden/${Perm.contactsView}';
      }
      if (location.startsWith('/crm/pipeline/opportunities/')) {
        return guard(Perm.opportunitiesView, location);
      }
      if (location == '/crm/pipeline') {
        final caps = capabilities();
        final allowed = caps.hasAny(const [
          Perm.opportunitiesView,
          Perm.pipelineStagesView,
        ]);
        return allowed ? null : '/forbidden/${Perm.opportunitiesView}';
      }
      if (location.startsWith('/crm/growth/submissions/')) {
        return guard(Perm.contactSubmissionsView, location);
      }
      if (location.startsWith('/crm/growth/segments/')) {
        return guard(Perm.segmentsView, location);
      }
      if (location == '/crm/growth') {
        final caps = capabilities();
        return caps.hasGrowthAccess
            ? null
            : '/forbidden/${Perm.contactSubmissionsView}';
      }
      if (location == '/crm/outreach') {
        return guard(Perm.outreachView, location);
      }
      if (location == '/crm/enrichment') {
        return guard(Perm.enrichmentView, location);
      }
      if (location == '/crm/enrichment-jobs') {
        final caps = capabilities();
        return caps.hasEnrichmentJobsAccess
            ? null
            : '/forbidden/${Perm.enrichmentJobsView}';
      }
      if (location == '/crm/ai') {
        final caps = capabilities();
        return caps.hasAiAccess ? null : '/forbidden/${Perm.aiEngineView}';
      }
      if (location == '/crm/prospecting') {
        final caps = capabilities();
        return caps.hasProspectingAccess
            ? null
            : '/forbidden/${Perm.prospectingSearch}';
      }
      if (location == '/crm/analytics') {
        return guard(Perm.analyticsView, location);
      }
      if (location == '/crm/intelligence') {
        return guard(Perm.analyticsView, location);
      }
      if (location == '/crm/bi') {
        final caps = capabilities();
        return caps.hasBiAccess ? null : '/forbidden/${Perm.kpiView}';
      }
      if (location == '/crm/insights') {
        final caps = capabilities();
        return caps.hasInsightsAccess ? null : '/forbidden/${Perm.searchView}';
      }
      if (location == '/crm/library') {
        final caps = capabilities();
        return caps.hasLibraryAccess ? null : '/forbidden/${Perm.tagsView}';
      }
      if (location == '/crm/email-templates') {
        final caps = capabilities();
        return caps.hasEmailTemplatesAccess
            ? null
            : '/forbidden/${Perm.templatesView}';
      }
      if (location == '/crm/communication-templates') {
        final caps = capabilities();
        return caps.hasCommunicationTemplatesAccess
            ? null
            : '/forbidden/${Perm.templatesView}';
      }
      if (location == '/crm/email-domain-checks') {
        final caps = capabilities();
        return caps.hasEmailDomainChecksAccess
            ? null
            : '/forbidden/${Perm.emailDomainChecksView}';
      }
      if (location == '/crm/records') {
        final caps = capabilities();
        return caps.hasCrmCompletenessAccess
            ? null
            : '/forbidden/${Perm.crmCustomFieldsView}';
      }
      if (location == '/crm/sender-profiles') {
        final caps = capabilities();
        return caps.hasSenderProfilesAccess
            ? null
            : '/forbidden/${Perm.senderProfilesView}';
      }
      if (location.startsWith('/crm/operations/approvals/')) {
        return guard(Perm.approvalsView, location);
      }
      if (location.startsWith('/crm/operations/tasks/')) {
        return guard(Perm.tasksView, location);
      }
      if (location == '/crm/operations') {
        final caps = capabilities();
        final allowed = caps.hasAny(const [
          Perm.approvalsView,
          Perm.tasksView,
          Perm.trashView,
          Perm.teamView,
          Perm.rolesView,
          Perm.pricingView,
          Perm.auditLogsView,
          Perm.aiEngineView,
          Perm.bookingsView,
          Perm.paymentsView,
          Perm.contractsView,
          Perm.conversationsView,
          Perm.meetingsView,
          Perm.proposalsView,
          Perm.mailView,
          Perm.mailManage,
          Perm.dataErasureAdmin,
          Perm.usageView,
          Perm.observabilityView,
        ]);
        return allowed ? null : '/forbidden/${Perm.approvalsView}';
      }
      if (location == '/crm') return guard(Perm.dashboardView, location);
      if (location.startsWith('/orders')) {
        return guard(Perm.ordersView, location);
      }
      if (location == '/billing') {
        return guard(Perm.customerBillingView, location);
      }
      if (location == '/profile') {
        return guard(Perm.customerProfileView, location);
      }
      if (location.startsWith('/support/inbox')) {
        return guard(Perm.supportChatView, location);
      }
      if (location.startsWith('/content-admin')) {
        return guard(Perm.contentArticlesView, location);
      }
      if (location.startsWith('/my-business/b2b')) {
        final caps = capabilities();
        return caps.hasB2b ? null : '/forbidden/${Perm.customerB2bView}';
      }
      if (location.startsWith('/my-business/businesses')) {
        final caps = capabilities();
        final allowed = caps.hasBusinesses;
        return allowed ? null : '/forbidden/${Perm.customerBusinessesView}';
      }
      if (location == '/my-business/onboarding') {
        return guard(Perm.customerOnboardingView, location);
      }
      if (location == '/bookings') {
        final caps = capabilities();
        final allowed =
            caps.has(Perm.customerBookingsView) || caps.has(Perm.bookingsView);
        return allowed ? null : '/forbidden/${Perm.customerBookingsView}';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashPage()),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomePage(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: '/accept-invitation',
        builder: (context, state) => AcceptInvitationPage(
          initialToken: state.uri.queryParameters['token'],
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) =>
            ResetPasswordPage(initialToken: state.uri.queryParameters['token']),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) =>
            VerifyEmailPage(initialToken: state.uri.queryParameters['token']),
      ),
      GoRoute(
        path: '/forbidden/:permission',
        builder: (context, state) =>
            ForbiddenPage(permission: state.pathParameters['permission'] ?? ''),
      ),
      GoRoute(
        path: '/legal/:key',
        builder: (context, state) =>
            LegalDocumentPage(documentKey: state.pathParameters['key'] ?? ''),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const PublicSearchPage(),
      ),
      GoRoute(
        path: '/bookmarks',
        builder: (context, state) => const BookmarksPage(),
      ),
      GoRoute(
        path: '/pricing',
        builder: (context, state) => const PricingPage(),
      ),
      GoRoute(
        path: '/compare',
        builder: (context, state) => const ComparePage(),
      ),
      GoRoute(path: '/faq', builder: (context, state) => const FaqPage()),
      GoRoute(
        path: '/how-it-works',
        builder: (context, state) => const HowItWorksPage(),
      ),
      GoRoute(
        path: '/industries',
        builder: (context, state) => const IndustriesPage(),
      ),
      GoRoute(path: '/about', builder: (context, state) => const AboutPage()),
      GoRoute(path: '/status', builder: (context, state) => const StatusPage()),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const CustomerDashboardPage(),
          ),
          GoRoute(
            path: '/explore',
            builder: (context, state) => const ExploreHomePage(),
          ),
          GoRoute(path: '/blog', builder: (context, state) => const BlogPage()),
          GoRoute(
            path: '/blog/:slug',
            builder: (context, state) =>
                ArticlePage(slug: state.pathParameters['slug'] ?? ''),
          ),
          GoRoute(
            path: '/updates',
            builder: (context, state) => const UpdatesPage(),
          ),
          GoRoute(path: '/more', builder: (context, state) => const MorePage()),
          GoRoute(
            path: '/my-services',
            builder: (context, state) => const MyServicesPage(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (context, state) => const NotificationsPage(),
          ),
          GoRoute(
            path: '/orders',
            builder: (context, state) => const OrdersPage(),
          ),
          GoRoute(
            path: '/orders/:id',
            builder: (context, state) =>
                OrderDetailPage(orderId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/services',
            builder: (context, state) => const ServicesPage(),
          ),
          GoRoute(
            path: '/services/:code',
            builder: (context, state) => ServiceDetailPage(
              serviceCode: state.pathParameters['code'] ?? '',
            ),
          ),
          GoRoute(
            path: '/book',
            builder: (context, state) => const PublicBookingPage(),
          ),
          // Public shared documents: paste a private invoice /
          // analysis link, no account, no permission gate (the
          // token is the credential, memory-only).
          GoRoute(
            path: '/shared-link',
            builder: (context, state) => const SharedLinkPage(),
          ),
          GoRoute(
            path: '/bookings',
            builder: (context, state) => const BookingsPage(),
          ),
          GoRoute(
            path: '/billing',
            builder: (context, state) => const BillingPage(),
          ),
          GoRoute(
            path: '/crm',
            builder: (context, state) => const CrmDashboardPage(),
          ),
          GoRoute(
            path: '/crm/leads',
            builder: (context, state) => LeadsPage(
              initialStatus: state.uri.queryParameters['status'],
              initialSearch: state.uri.queryParameters['search'] ?? '',
            ),
          ),
          GoRoute(
            path: '/crm/leads/:id',
            builder: (context, state) =>
                LeadDetailPage(leadId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/crm/negotiation',
            builder: (context, state) => const NegotiationBoardPage(),
          ),
          GoRoute(
            path: '/crm/directory',
            builder: (context, state) => const DirectoryPage(),
          ),
          GoRoute(
            path: '/crm/directory/contacts/:id',
            builder: (context, state) =>
                ContactDetailPage(contactId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/crm/directory/accounts/:id',
            builder: (context, state) =>
                AccountDetailPage(accountId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/crm/pipeline',
            builder: (context, state) => const PipelinePage(),
          ),
          GoRoute(
            path: '/crm/pipeline/opportunities/:id',
            builder: (context, state) => OpportunityDetailPage(
              opportunityId: state.pathParameters['id'] ?? '',
            ),
          ),
          GoRoute(
            path: '/crm/growth',
            builder: (context, state) => const GrowthPage(),
          ),
          GoRoute(
            path: '/crm/growth/submissions/:id',
            builder: (context, state) => SubmissionDetailPage(
              submissionId: state.pathParameters['id'] ?? '',
            ),
          ),
          GoRoute(
            path: '/crm/growth/segments/:id',
            builder: (context, state) =>
                SegmentDetailPage(segmentId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/crm/outreach',
            builder: (context, state) => const OutreachPage(),
          ),
          GoRoute(
            path: '/crm/enrichment',
            builder: (context, state) => const EnrichmentPage(),
          ),
          GoRoute(
            path: '/crm/enrichment-jobs',
            builder: (context, state) => const EnrichmentJobsPage(),
          ),
          GoRoute(path: '/crm/ai', builder: (context, state) => const AiPage()),
          GoRoute(
            path: '/crm/prospecting',
            builder: (context, state) => const ProspectingPage(),
          ),
          GoRoute(
            path: '/crm/analytics',
            builder: (context, state) => const AnalyticsPage(),
          ),
          GoRoute(
            path: '/crm/intelligence',
            builder: (context, state) => const IntelligencePage(),
          ),
          GoRoute(path: '/crm/bi', builder: (context, state) => const BiPage()),
          GoRoute(
            path: '/crm/insights',
            builder: (context, state) => const InsightsPage(),
          ),
          GoRoute(
            path: '/crm/library',
            builder: (context, state) => const LibraryPage(),
          ),
          GoRoute(
            path: '/crm/email-templates',
            builder: (context, state) => const EmailTemplatesPage(),
          ),
          GoRoute(
            path: '/crm/communication-templates',
            builder: (context, state) => const CommunicationTemplatesPage(),
          ),
          GoRoute(
            path: '/crm/email-domain-checks',
            builder: (context, state) => const EmailDomainChecksPage(),
          ),
          GoRoute(
            path: '/crm/records',
            builder: (context, state) => const CrmCompletenessPage(),
          ),
          GoRoute(
            path: '/crm/sender-profiles',
            builder: (context, state) => const SenderProfilesPage(),
          ),
          GoRoute(
            path: '/crm/operations',
            builder: (context, state) => const OperationsPage(),
          ),
          GoRoute(
            path: '/crm/operations/tasks/:id',
            builder: (context, state) =>
                TaskDetailPage(id: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/crm/operations/approvals/:kind/:id',
            builder: (context, state) => ApprovalDetailPage(
              kind: state.pathParameters['kind'] ?? '',
              id: state.pathParameters['id'] ?? '',
            ),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfilePage(),
          ),
          GoRoute(
            path: '/support',
            builder: (context, state) => const SupportPage(),
          ),
          GoRoute(
            path: '/support/chat',
            builder: (context, state) => const SupportChatListPage(),
          ),
          GoRoute(
            path: '/support/chat/:id',
            builder: (context, state) => SupportChatThreadPage(
              conversationId: state.pathParameters['id'] ?? '',
              subject: state.extra is String ? state.extra! as String : null,
            ),
          ),
          GoRoute(
            path: '/support/inbox',
            builder: (context, state) => const SupportInboxPage(),
          ),
          GoRoute(
            path: '/support/inbox/:id',
            builder: (context, state) => SupportChatThreadPage(
              conversationId: state.pathParameters['id'] ?? '',
              subject: state.extra is String ? state.extra! as String : null,
              staff: true,
            ),
          ),
          GoRoute(
            path: '/my-business',
            builder: (context, state) => const MyBusinessPage(),
          ),
          GoRoute(
            path: '/my-business/business',
            builder: (context, state) => const BusinessPage(),
          ),
          GoRoute(
            path: '/my-business/onboarding',
            builder: (context, state) => const CustomerOnboardingPage(),
          ),
          GoRoute(
            path: '/my-business/accounting',
            builder: (context, state) => const AccountingPage(),
          ),
          GoRoute(
            path: '/my-business/inventory',
            builder: (context, state) => const InventoryPage(),
          ),
          GoRoute(
            path: '/my-business/marketing',
            builder: (context, state) => const MarketingPage(),
          ),
          GoRoute(
            path: '/my-business/documents',
            builder: (context, state) => const DocumentsPage(),
          ),
          GoRoute(
            path: '/my-business/orders',
            builder: (context, state) => const TradeOrdersPage(),
          ),
          GoRoute(
            path: '/my-business/warehouses',
            builder: (context, state) => const InventoryDepthPage(),
          ),
          GoRoute(
            path: '/my-business/crm',
            builder: (context, state) => const CrmCustomizationPage(),
          ),
          GoRoute(
            path: '/my-business/marketing-depth',
            builder: (context, state) => const MarketingDepthPage(),
          ),
          GoRoute(
            path: '/my-business/reports',
            builder: (context, state) => const OpsReportsPage(),
          ),
          GoRoute(
            path: '/my-business/tax-rates',
            builder: (context, state) =>
                const OpsResourcePage(config: taxRatesConfig),
          ),
          GoRoute(
            path: '/my-business/businesses',
            builder: (context, state) => const BusinessesPage(),
          ),
          GoRoute(
            path: '/my-business/b2b',
            builder: (context, state) => const B2bPage(),
          ),
          GoRoute(
            path: '/content-admin',
            builder: (context, state) => const ContentAdminPage(),
          ),
          GoRoute(
            path: '/my-business/migration',
            builder: (context, state) => const MigrationPage(),
          ),
          GoRoute(
            path: '/my-business/contacts-invoices',
            builder: (context, state) => const ContactsInvoicesPage(),
          ),
          GoRoute(
            path: '/my-business/kpis',
            builder: (context, state) => const KpiPage(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsPage(),
          ),
        ],
      ),
    ],
  );
});
