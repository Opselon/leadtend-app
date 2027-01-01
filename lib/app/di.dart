import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:leadtend_app/core/cache/cache.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/platform/platform_info.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/data/datasources/app_links_google_deep_link_source.dart';
import 'package:leadtend_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:leadtend_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/domain/repositories/google_deep_link_source.dart';
import 'package:leadtend_app/features/b2b_commerce/data/b2b_datasource.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:leadtend_app/features/billing/data/datasources/billing_remote_datasource.dart';
import 'package:leadtend_app/features/billing/data/repositories/billing_repository_impl.dart';
import 'package:leadtend_app/features/billing/domain/repositories/billing_repository.dart';
import 'package:leadtend_app/features/bookings/data/datasources/bookings_remote_datasource.dart';
import 'package:leadtend_app/features/bookings/data/repositories/bookings_repository_impl.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/content_business/data/content_business_datasource.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/crm_ai/data/datasources/ai_remote_datasource.dart';
import 'package:leadtend_app/features/crm_ai/data/repositories/ai_repository_impl.dart';
import 'package:leadtend_app/features/crm_ai/domain/repositories/ai_repository.dart';
import 'package:leadtend_app/features/crm_analytics/data/datasources/analytics_remote_datasource.dart';
import 'package:leadtend_app/features/crm_analytics/data/repositories/analytics_repository_impl.dart';
import 'package:leadtend_app/features/crm_analytics/domain/repositories/analytics_repository.dart';
import 'package:leadtend_app/features/crm_bi/data/datasources/bi_remote_datasource.dart';
import 'package:leadtend_app/features/crm_bi/data/repositories/bi_repository_impl.dart';
import 'package:leadtend_app/features/crm_bi/domain/repositories/bi_repository.dart';
import 'package:leadtend_app/features/crm_communication_templates/data/datasources/communication_templates_remote_datasource.dart';
import 'package:leadtend_app/features/crm_communication_templates/data/repositories/communication_templates_repository_impl.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/repositories/communication_templates_repository.dart';
import 'package:leadtend_app/features/crm_completeness/data/datasources/crm_completeness_remote_datasource.dart';
import 'package:leadtend_app/features/crm_completeness/data/repositories/crm_completeness_repository_impl.dart';
import 'package:leadtend_app/features/crm_completeness/domain/repositories/crm_completeness_repository.dart';
import 'package:leadtend_app/features/crm_dashboard/data/datasources/crm_dashboard_remote_datasource.dart';
import 'package:leadtend_app/features/crm_dashboard/data/repositories/crm_dashboard_repository_impl.dart';
import 'package:leadtend_app/features/crm_dashboard/domain/repositories/crm_dashboard_repository.dart';
import 'package:leadtend_app/features/crm_directory/data/datasources/directory_remote_datasource.dart';
import 'package:leadtend_app/features/crm_directory/data/repositories/directory_repository_impl.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/data/datasources/email_domain_checks_remote_datasource.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/data/repositories/email_domain_checks_repository_impl.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/repositories/email_domain_checks_repository.dart';
import 'package:leadtend_app/features/crm_email_templates/data/datasources/email_templates_remote_datasource.dart';
import 'package:leadtend_app/features/crm_email_templates/data/repositories/email_templates_repository_impl.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/repositories/email_templates_repository.dart';
import 'package:leadtend_app/features/crm_enrichment/data/datasources/enrichment_remote_datasource.dart';
import 'package:leadtend_app/features/crm_enrichment/data/repositories/enrichment_repository_impl.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/repositories/enrichment_repository.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/data/datasources/enrichment_jobs_remote_datasource.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/data/repositories/enrichment_jobs_repository_impl.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/repositories/enrichment_jobs_repository.dart';
import 'package:leadtend_app/features/crm_growth/data/datasources/growth_remote_datasource.dart';
import 'package:leadtend_app/features/crm_growth/data/repositories/growth_repository_impl.dart';
import 'package:leadtend_app/features/crm_growth/domain/repositories/growth_repository.dart';
import 'package:leadtend_app/features/crm_insights/data/datasources/insights_remote_datasource.dart';
import 'package:leadtend_app/features/crm_insights/data/repositories/insights_repository_impl.dart';
import 'package:leadtend_app/features/crm_insights/domain/repositories/insights_repository.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_library/data/datasources/library_remote_datasource.dart';
import 'package:leadtend_app/features/crm_library/data/repositories/library_repository_impl.dart';
import 'package:leadtend_app/features/crm_library/domain/repositories/library_repository.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/repositories/operations_repository.dart';
import 'package:leadtend_app/features/crm_outreach/data/datasources/outreach_remote_datasource.dart';
import 'package:leadtend_app/features/crm_outreach/data/repositories/outreach_repository_impl.dart';
import 'package:leadtend_app/features/crm_outreach/domain/repositories/outreach_repository.dart';
import 'package:leadtend_app/features/crm_pipeline/data/datasources/pipeline_remote_datasource.dart';
import 'package:leadtend_app/features/crm_pipeline/data/repositories/pipeline_repository_impl.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/repositories/pipeline_repository.dart';
import 'package:leadtend_app/features/crm_prospecting/data/datasources/prospecting_remote_datasource.dart';
import 'package:leadtend_app/features/crm_prospecting/data/repositories/prospecting_repository_impl.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/repositories/prospecting_repository.dart';
import 'package:leadtend_app/features/crm_sender_profiles/data/datasources/sender_profiles_remote_datasource.dart';
import 'package:leadtend_app/features/crm_sender_profiles/data/repositories/sender_profiles_repository_impl.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/repositories/sender_profiles_repository.dart';
import 'package:leadtend_app/features/customer_onboarding/data/datasources/customer_onboarding_remote_datasource.dart';
import 'package:leadtend_app/features/customer_onboarding/data/repositories/customer_onboarding_repository_impl.dart';
import 'package:leadtend_app/features/customer_onboarding/domain/repositories/customer_onboarding_repository.dart';
import 'package:leadtend_app/features/customer_workspace/data/datasources/workspace_remote_datasource.dart';
import 'package:leadtend_app/features/customer_workspace/data/migration_repository.dart';
import 'package:leadtend_app/features/customer_workspace/data/ops_repository.dart';
import 'package:leadtend_app/features/customer_workspace/data/repositories/customer_workspace_repository_impl.dart';
import 'package:leadtend_app/features/customer_workspace/domain/repositories/customer_workspace_repository.dart';
import 'package:leadtend_app/features/dashboard/data/datasources/notifications_remote_datasource.dart';
import 'package:leadtend_app/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:leadtend_app/features/dashboard/data/repositories/notifications_repository_impl.dart';
import 'package:leadtend_app/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:leadtend_app/features/dashboard/domain/repositories/notifications_repository.dart';
import 'package:leadtend_app/features/explore/data/datasources/explore_remote_datasource.dart';
import 'package:leadtend_app/features/explore/data/repositories/explore_repository_impl.dart';
import 'package:leadtend_app/features/explore/domain/repositories/explore_repository.dart';
import 'package:leadtend_app/features/orders/data/datasources/orders_remote_datasource.dart';
import 'package:leadtend_app/features/orders/data/repositories/orders_repository_impl.dart';
import 'package:leadtend_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:leadtend_app/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:leadtend_app/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:leadtend_app/features/services/data/datasources/services_remote_datasource.dart';
import 'package:leadtend_app/features/services/data/repositories/services_repository_impl.dart';
import 'package:leadtend_app/features/services/domain/repositories/services_repository.dart';
import 'package:leadtend_app/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:leadtend_app/features/settings/domain/repositories/settings_repository.dart';
import 'package:leadtend_app/features/shared_documents/data/shared_documents_datasource.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents_repository.dart';
import 'package:leadtend_app/features/support/data/datasources/support_chat_remote_datasource.dart';
import 'package:leadtend_app/features/support/data/datasources/support_remote_datasource.dart';
import 'package:leadtend_app/features/support/data/repositories/support_chat_repository_impl.dart';
import 'package:leadtend_app/features/support/data/repositories/support_repository_impl.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_chat_repository.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:leadtend_app/platform/shared/local_auth_biometric_gate.dart';
import 'package:url_launcher/url_launcher.dart';

/// Riverpod 3 retries failing providers automatically (up to 10 times).
/// LeadTend keeps the pre-3.0 behavior: a failure surfaces immediately as
/// an honest error state and the user retries explicitly, instead of the
/// app silently hammering the backend behind a loading spinner.
Duration? noProviderRetry(int retryCount, Object error) => null;

/// Composition root wiring (Riverpod providers). Tests override these
/// repository providers with fakes; no real API is called in widget tests.
final biometricGateProvider = Provider<BiometricGate>(
  (ref) => LocalAuthBiometricGate(),
);

final cookieStoreProvider = Provider<SecureCookieStore>(
  (ref) => SecureCookieStore(),
);

/// Set by the auth controller so a 401 anywhere signs the user out.
/// A plain mutable holder avoids provider-mutation-during-build errors.
final class UnauthorizedBus {
  void Function()? handler;
}

final unauthorizedBusProvider = Provider<UnauthorizedBus>(
  (ref) => UnauthorizedBus(),
);

/// Offline read cache (issue #14). Account-scoped entries are keyed by a
/// hash of the signed-in account id, held here by the auth controller;
/// when no account is known, account data is never read from or written
/// to the cache (fail closed). Guest/public entries stay separate.
final offlineCacheProvider = Provider<OfflineCache>(
  (ref) => SharedPrefsOfflineCache(),
);

final class CacheAccountHolder {
  String? accountId;
}

final cacheAccountProvider = Provider<CacheAccountHolder>(
  (ref) => CacheAccountHolder(),
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    cookieStore: ref.watch(cookieStoreProvider),
    onUnauthorized: () => ref.read(unauthorizedBusProvider).handler?.call(),
  ),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) =>
      AuthRepositoryImpl(AuthRemoteDataSource(ref.watch(apiClientProvider))),
);

/// Incoming deep links for the native Google sign-in callback.
/// Tests override with a fake source.
final googleDeepLinkSourceProvider = Provider<GoogleDeepLinkSource>(
  (ref) => AppLinksGoogleDeepLinkSource(),
);

/// Opens a URL in the system browser (custom tab / external app).
/// Google OAuth must never run in an in-app webview. Tests override
/// with a recording fake.
typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

final externalUrlLauncherProvider = Provider<ExternalUrlLauncher>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

final ordersRepositoryProvider = Provider<OrdersRepository>(
  (ref) => OrdersRepositoryImpl(
    OrdersRemoteDataSource(ref.watch(apiClientProvider)),
    cache: ref.watch(offlineCacheProvider),
    accountId: () => ref.read(cacheAccountProvider).accountId,
  ),
);

final billingRepositoryProvider = Provider<BillingRepository>(
  (ref) => BillingRepositoryImpl(
    BillingRemoteDataSource(ref.watch(apiClientProvider)),
    cache: ref.watch(offlineCacheProvider),
    accountId: () => ref.read(cacheAccountProvider).accountId,
  ),
);

final bookingsRepositoryProvider = Provider<BookingsRepository>(
  (ref) => BookingsRepositoryImpl(
    BookingsRemoteDataSource(ref.watch(apiClientProvider)),
    cache: ref.watch(offlineCacheProvider),
    accountId: () => ref.read(cacheAccountProvider).accountId,
  ),
);

final servicesRepositoryProvider = Provider<ServicesRepository>(
  (ref) => ServicesRepositoryImpl(
    ServicesRemoteDataSource(ref.watch(apiClientProvider)),
    cache: ref.watch(offlineCacheProvider),
  ),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepositoryImpl(
    ProfileRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Customer onboarding. Live-only: email/phone are PII
/// and are never written to the offline cache.
final customerOnboardingRepositoryProvider =
    Provider<CustomerOnboardingRepository>(
      (ref) => CustomerOnboardingRepositoryImpl(
        CustomerOnboardingRemoteDataSource(ref.watch(apiClientProvider)),
      ),
    );

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => SupportRepositoryImpl(
    SupportRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => DashboardRepositoryImpl(
    orders: ref.watch(ordersRepositoryProvider),
    billing: ref.watch(billingRepositoryProvider),
    bookings: ref.watch(bookingsRepositoryProvider),
    profile: ref.watch(profileRepositoryProvider),
  ),
);

/// Own notification inbox (authenticated-only, live-only).
final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepositoryImpl(
    NotificationsRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

final crmDashboardRepositoryProvider = Provider<CrmDashboardRepository>(
  (ref) => CrmDashboardRepositoryImpl(
    CrmDashboardRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

final leadsRepositoryProvider = Provider<LeadsRepository>(
  (ref) =>
      LeadsRepositoryImpl(LeadsRemoteDataSource(ref.watch(apiClientProvider))),
);

final directoryRepositoryProvider = Provider<DirectoryRepository>(
  (ref) => DirectoryRepositoryImpl(
    DirectoryRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Growth hub. No offline cache: triage submissions
/// are pre-tenant PII.
final growthRepositoryProvider = Provider<GrowthRepository>(
  (ref) => GrowthRepositoryImpl(
    GrowthRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Outreach planner. No offline cache: staff planning
/// data is never stored on device.
final outreachRepositoryProvider = Provider<OutreachRepository>(
  (ref) => OutreachRepositoryImpl(
    OutreachRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Enrichment. No offline cache: staff audit/decision-maker
/// data is never stored on device.
final enrichmentRepositoryProvider = Provider<EnrichmentRepository>(
  (ref) => EnrichmentRepositoryImpl(
    EnrichmentRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Enrichment jobs. No offline cache: staff queue data
/// is never stored on device.
final enrichmentJobsRepositoryProvider = Provider<EnrichmentJobsRepository>(
  (ref) => EnrichmentJobsRepositoryImpl(
    EnrichmentJobsRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// AI center. No offline cache: staff AI data is never
/// stored on device.
final aiRepositoryProvider = Provider<AiRepository>(
  (ref) => AiRepositoryImpl(AiRemoteDataSource(ref.watch(apiClientProvider))),
);

/// Prospecting. No offline cache: transient provider
/// results and staff search history are never stored on device.
final prospectingRepositoryProvider = Provider<ProspectingRepository>(
  (ref) => ProspectingRepositoryImpl(
    ProspectingRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

final pipelineRepositoryProvider = Provider<PipelineRepository>(
  (ref) => PipelineRepositoryImpl(
    PipelineRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => AnalyticsRepositoryImpl(
    AnalyticsRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Email templates. No offline cache: staff templates
/// are never stored on device.
final emailTemplatesRepositoryProvider = Provider<EmailTemplatesRepository>(
  (ref) => EmailTemplatesRepositoryImpl(
    EmailTemplatesRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Communication templates. No offline cache: staff
/// templates are never stored on device.
final communicationTemplatesRepositoryProvider =
    Provider<CommunicationTemplatesRepository>(
      (ref) => CommunicationTemplatesRepositoryImpl(
        CommunicationTemplatesRemoteDataSource(ref.watch(apiClientProvider)),
      ),
    );

/// Email domain checks. No offline cache: staff
/// domain-check records are never stored on device.
final emailDomainChecksRepositoryProvider =
    Provider<EmailDomainChecksRepository>(
      (ref) => EmailDomainChecksRepositoryImpl(
        EmailDomainChecksRemoteDataSource(ref.watch(apiClientProvider)),
      ),
    );

/// CRM completeness: custom fields, record
/// timeline, list export + ledger. No offline cache: staff
/// record data and export files are never stored on device.
final crmCompletenessRepositoryProvider = Provider<CrmCompletenessRepository>(
  (ref) => CrmCompletenessRepositoryImpl(
    CrmCompletenessRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Sender profiles. No offline cache: staff
/// display identities are never stored on device.
final senderProfilesRepositoryProvider = Provider<SenderProfilesRepository>(
  (ref) => SenderProfilesRepositoryImpl(
    SenderProfilesRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// BI/KPI/usage (contract issue #58). No offline cache: staff
/// figures are never stored on device.
final biRepositoryProvider = Provider<BiRepository>(
  (ref) => BiRepositoryImpl(BiRemoteDataSource(ref.watch(apiClientProvider))),
);

/// Staff insights & global search. No offline cache:
/// staff search hits, revenue figures and graph labels are never
/// stored on device.
final insightsRepositoryProvider = Provider<InsightsRepository>(
  (ref) => InsightsRepositoryImpl(
    InsightsRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Tag management & media library. No offline cache:
/// staff tag/media data is never stored on device.
final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepositoryImpl(
    LibraryRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

final operationsRepositoryProvider = Provider<OperationsRepository>(
  (ref) => OperationsRepositoryImpl(
    OperationsRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepositoryImpl(),
);

/// Public shared documents (checkout config, tokenized invoice /
/// analysis). No cache: tokens are credentials, documents are
/// no-store server-side.
final sharedDocumentsRepositoryProvider = Provider<SharedDocumentsRepository>(
  (ref) => SharedDocumentsDataSource(ref.watch(apiClientProvider)),
);

final exploreRepositoryProvider = Provider<ExploreRepository>(
  (ref) => ExploreRepositoryImpl(
    ExploreRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);

/// Customer's own business workspace. No offline cache:
/// accounting/inventory/marketing figures are never stored on device.
/// Business-operations depth repository (ADR 0045).
final opsRepositoryProvider = Provider<OpsRepository>(
  (ref) => OpsRepository(ref.watch(apiClientProvider)),
);

/// Business migration + contacts/invoices (backend ADR 0052).
final migrationRepositoryProvider = Provider<MigrationRepository>(
  (ref) => MigrationRepository(ref.watch(apiClientProvider)),
);

/// Content engine + business registration (backend ADR 0045).
final contentBusinessRepositoryProvider = Provider<ContentBusinessRepository>(
  (ref) => ContentBusinessDataSource(ref.watch(apiClientProvider)),
);

/// Customer B2B commerce (backend ADR 0048, issue #58).
final b2bRepositoryProvider = Provider<B2bRepository>(
  (ref) => B2bDataSource(ref.watch(apiClientProvider)),
);

final customerWorkspaceRepositoryProvider =
    Provider<CustomerWorkspaceRepository>(
      (ref) => CustomerWorkspaceRepositoryImpl(
        WorkspaceRemoteDataSource(ref.watch(apiClientProvider)),
      ),
    );

/// Online support chat. Chat content is never cached.
final supportChatRepositoryProvider = Provider<SupportChatRepository>(
  (ref) => SupportChatRepositoryImpl(
    SupportChatRemoteDataSource(ref.watch(apiClientProvider)),
  ),
);
