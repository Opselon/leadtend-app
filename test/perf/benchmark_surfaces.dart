// Benchmark surface definitions shared by the host suite and the
// on-device integration benchmark. Data is injected ONLY at the
// provider boundary (the same seam production repositories use):
//  * public surfaces use the dated real capture
//    (test/golden/real_public_data.dart — 79 real services, real blog);
//  * staff/customer surfaces use the labelled synthetic fixtures in
//    benchmark_fixtures.dart (no real staff/customer data in repo).
// `delayed: true` simulates a network fetch with a 300 ms provider
// future; `delayed: false` is the cached/instant path. Neither touches
// the network.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/bookmarks/bookmarks.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart' as jr;
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:leadtend_app/features/crm_directory/presentation/controllers/directory_controller.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/controllers/pipeline_controller.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/pages/pipeline_page.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/app_notification.dart';
import 'package:leadtend_app/features/dashboard/domain/repositories/notifications_repository.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/customer_dashboard_page.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/my_services_page.dart';
import 'package:leadtend_app/features/dashboard/presentation/pages/notifications_page.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/explore/domain/repositories/explore_repository.dart';
import 'package:leadtend_app/features/explore/presentation/controllers/explore_controller.dart';
import 'package:leadtend_app/features/explore/presentation/pages/content_pages.dart';
import 'package:leadtend_app/features/explore/presentation/pages/discover_pages.dart';
import 'package:leadtend_app/features/explore/presentation/pages/explore_home_page.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/presentation/controllers/services_controller.dart';
import 'package:leadtend_app/features/services/presentation/pages/services_page.dart';
import 'package:leadtend_app/features/support/presentation/controllers/support_controller.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../golden/real_public_data.dart';
import 'benchmark_fixtures.dart';

final class _BenchmarkNotificationsRepository
    implements NotificationsRepository {
  @override
  Future<Result<NotificationInbox>> inbox({
    bool unreadOnly = false,
    int limit = 30,
    int offset = 0,
  }) async => Ok(
    NotificationInbox(
      items: [
        for (var i = 0; i < limit; i++)
          AppNotification(
            id: 'benchmark-notification-${offset + i}',
            kind: i.isEven ? 'booking_requested' : 'payment_succeeded',
            title: 'Benchmark notification ${offset + i}',
            body: 'Synthetic benchmark inbox row.',
            createdAt: DateTime(2026, 12, 29).subtract(Duration(hours: i)),
            readAt: i < 12 ? null : DateTime(2026, 12, 29),
          ),
      ],
      total: 90,
      unreadTotal: 12,
      limit: limit,
      offset: offset,
    ),
  );

  @override
  Future<Result<int>> unreadCount() async => const Ok(12);

  @override
  Future<Result<AppNotification>> markRead(String id) async =>
      Ok(AppNotification(id: id, kind: 'booking_requested', title: 'Read'));

  @override
  Future<Result<({int markedRead, int unreadTotal})>> markAllRead() async =>
      const Ok((markedRead: 12, unreadTotal: 0));
}

final class _BenchmarkBookmarkStore implements BookmarkStore {
  @override
  Future<List<Bookmark>> load() async => benchmarkBookmarks();
  @override
  Future<void> save(List<Bookmark> bookmarks) async {}
}

final class BenchmarkSurface {
  const BenchmarkSurface({
    required this.name,
    required this.fixture,
    required this.readyText,
    required this.build,
    this.typingText,
    this.scrollable = true,
  });

  final String name;

  /// Where the data came from (real capture vs synthetic volume).
  final String fixture;

  /// Text that proves the meaningful content (not a skeleton) rendered.
  final String readyText;

  final Widget Function({required bool delayed, String? fontFamily}) build;

  /// When set, the script types this into the first search field.
  final String? typingText;
  final bool scrollable;
}

Future<T> _value<T>(T value, bool delayed) => delayed
    ? Future.delayed(const Duration(milliseconds: 300), () => value)
    : Future.value(value);

Cached<Page<ServiceOffering>> _catalog() => Cached.fresh(
  Page(items: realServices, total: realCatalogTotal, limit: 200, offset: 0),
);

Widget _app(List<Override> overrides, Widget page, {String? fontFamily}) =>
    ProviderScope(
      retry: noProviderRetry,
      overrides: overrides,
      child: MaterialApp(
        // Host benchmark passes 'Roboto' (loaded from the SDK, like the
        // goldens) so text layout is realistic instead of Ahem blocks;
        // on device the platform font is used.
        theme: fontFamily == null
            ? LtTheme.dark()
            : LtTheme.dark().copyWith(
                textTheme: LtTheme.dark().textTheme.apply(
                  fontFamily: fontFamily,
                ),
              ),
        home: Scaffold(body: page),
      ),
    );

/// Repository-boundary fakes (benchmark only): the controllers are
/// final classes, and injecting here is the same seam production uses.
final class _BenchmarkExploreRepository implements ExploreRepository {
  @override
  Future<Result<List<Article>>> articles() async => const Ok([]);
  @override
  Future<Result<ArticleDetail>> articleDetail(String slug) async =>
      const Err(NotFoundFailure('No article detail in benchmark fake.'));
  @override
  Future<Result<List<AppRelease>>> releases() async => const Ok([]);
  @override
  Future<Result<List<RoadmapItem>>> roadmap() async => const Ok([]);
  @override
  Future<Result<List<HealthProbe>>> health() async => const Ok([]);
  @override
  Future<List<Bookmark>> bookmarks() async => benchmarkBookmarks();
  @override
  Future<void> saveBookmarks(List<Bookmark> bookmarks) async {}
  @override
  Future<List<String>> recentSearches() async => const [
    'website',
    'crm',
    'booking',
  ];
  @override
  Future<void> saveRecentSearches(List<String> searches) async {}
  @override
  Future<String?> seenWhatsNewVersion() async => null;
  @override
  Future<void> markWhatsNewSeen(String version) async {}
}

final class _BenchmarkAuthRepository implements AuthRepository {
  _BenchmarkAuthRepository({required this.delayed});
  final bool delayed;

  @override
  Future<Result<AuthProviders>> providers() => _value(
    const Ok(
      AuthProviders(
        passwordEnabled: true,
        googleEnabled: true,
        registrationEnabled: true,
        emailVerificationRequired: false,
        mailConfigured: true,
      ),
    ),
    delayed,
  );
  @override
  Future<Result<Session>> currentSession() async =>
      const Err(UnauthorizedFailure('Signed out'));
  @override
  Future<Result<LoginOutcome>> login(String identifier, String password) =>
      throw UnimplementedError();
  @override
  Future<Result<Session>> completeMfaLogin(String code) =>
      throw UnimplementedError();
  @override
  Future<Result<Uri>> beginGoogleSignIn() => throw UnimplementedError();
  @override
  Future<Result<LoginOutcome>> exchangeGoogleCode(String code) =>
      throw UnimplementedError();
  @override
  Future<bool> hasPendingGoogleSignIn() async => false;
  @override
  Future<void> discardPendingGoogleSignIn() async {}
  @override
  Future<Result<RegisterOutcome>> register({
    required String email,
    required String password,
    required String displayName,
    String? workspaceName,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) => throw UnimplementedError();
  @override
  Future<Result<Session>> acceptInvitation({
    required String token,
    String? displayName,
    String? password,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) => throw UnimplementedError();
  @override
  Future<Result<void>> logout() async => const Ok(null);
  @override
  Future<Result<void>> logoutAll() async => const Ok(null);
  @override
  Future<Result<List<UserSessionInfo>>> sessions() async => const Ok([]);
  @override
  Future<Result<void>> revokeSession(String id) async => const Ok(null);
  @override
  Future<Result<void>> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async => const Ok(null);
  @override
  Future<Result<void>> requestPasswordReset(String email) async =>
      const Ok(null);
  @override
  Future<Result<void>> resetPassword(String token, String newPassword) async =>
      const Ok(null);
  @override
  Future<Result<void>> verifyEmail(String token) async => const Ok(null);
  @override
  Future<Result<void>> resendVerification(String email) async => const Ok(null);
  @override
  Future<Result<List<Workspace>>> workspaces() async => const Ok([]);
  @override
  Future<Result<Workspace>> createWorkspace({
    required String name,
    String? slug,
  }) => throw UnimplementedError();

  @override
  Future<Result<Session>> switchWorkspace(String workspaceId) =>
      throw UnimplementedError();
}

final class _NoopOfflineCache implements OfflineCache {
  @override
  Future<Cached<jr.JsonMap>?> read(
    CacheScope scope,
    String key, {
    required Duration maxAge,
  }) async => null;
  @override
  Future<void> write(CacheScope scope, String key, jr.JsonMap payload) async {}
  @override
  Future<void> clearScope(CacheScope scope) async {}
  @override
  Future<void> clearAccountScopes() async {}
  @override
  Future<void> clearOtherAccountScopes(CacheScope keep) async {}
}

List<BenchmarkSurface> benchmarkSurfaces() => [
  BenchmarkSurface(
    name: 'explore',
    fixture: 'real capture: 79 services + 6 articles',
    readyText: 'Digital services & lead management',
    build: ({required delayed, fontFamily}) => _app(
      [
        sessionProvider.overrideWithValue(null),
        catalogProvider.overrideWith((ref) => _value(_catalog(), delayed)),
        articlesProvider.overrideWith((ref) => _value(realArticles, delayed)),
        releasesProvider.overrideWith(
          (ref) => _value(benchmarkReleases(), delayed),
        ),
      ],
      const ExploreHomePage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'services',
    fixture: 'real capture: 79 services',
    readyText: '79 services',
    typingText: 'website design',
    build: ({required delayed, fontFamily}) => _app(
      [catalogProvider.overrideWith((ref) => _value(_catalog(), delayed))],
      const ServicesPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'pricing',
    fixture: 'real capture: 79 services',
    readyText: 'Published starting prices',
    build: ({required delayed, fontFamily}) => _app(
      [catalogProvider.overrideWith((ref) => _value(_catalog(), delayed))],
      const PricingPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'blog',
    fixture: 'synthetic volume: 60 articles (real capture has 6)',
    readyText: 'Benchmark article 00',
    typingText: 'local growth',
    build: ({required delayed, fontFamily}) => _app(
      [
        articlesProvider.overrideWith(
          (ref) => _value(benchmarkArticles(), delayed),
        ),
      ],
      const BlogPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'search',
    fixture: 'real capture: 79 services + 6 articles + legal docs',
    readyText: 'Recent searches',
    typingText: 'website',
    build: ({required delayed, fontFamily}) => _app(
      [
        catalogProvider.overrideWith((ref) => _value(_catalog(), delayed)),
        articlesProvider.overrideWith((ref) => _value(realArticles, delayed)),
        legalDocumentsProvider.overrideWith(
          (ref) => _value((
            version: realLegalVersion,
            documents: realLegalDocuments,
          ), delayed),
        ),
        exploreRepositoryProvider.overrideWithValue(
          _BenchmarkExploreRepository(),
        ),
      ],
      const PublicSearchPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'updates',
    fixture: 'real articles + synthetic releases/roadmap volume',
    readyText: 'A Practical Website Checklist',
    build: ({required delayed, fontFamily}) => _app(
      [
        articlesProvider.overrideWith((ref) => _value(realArticles, delayed)),
        releasesProvider.overrideWith(
          (ref) => _value(benchmarkReleases(), delayed),
        ),
        roadmapProvider.overrideWith(
          (ref) => _value(benchmarkRoadmap(), delayed),
        ),
      ],
      const UpdatesPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'bookmarks',
    fixture: 'synthetic volume: 60 bookmarks',
    readyText: 'Benchmark Bookmark 00',
    build: ({required delayed, fontFamily}) => _app(
      [bookmarkStoreProvider.overrideWithValue(_BenchmarkBookmarkStore())],
      const BookmarksPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'login',
    fixture: 'provider options only (no account data)',
    readyText: 'Continue with Google',
    scrollable: false,
    build: ({required delayed, fontFamily}) => _app(
      [
        authRepositoryProvider.overrideWithValue(
          _BenchmarkAuthRepository(delayed: delayed),
        ),
        offlineCacheProvider.overrideWithValue(_NoopOfflineCache()),
      ],
      const LoginPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'dashboard',
    fixture: 'synthetic volume: 40 orders / ~90 timeline milestones',
    readyText: 'Total orders',
    build: ({required delayed, fontFamily}) => _app(
      [
        sessionProvider.overrideWithValue(benchmarkCustomerSession),
        customerDashboardProvider.overrideWith(
          (ref) => _value(Cached.fresh(benchmarkDashboard()), delayed),
        ),
        catalogProvider.overrideWith((ref) => _value(_catalog(), delayed)),
      ],
      const CustomerDashboardPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'notifications',
    fixture:
        'synthetic volume: 90 inbox rows (30/page) + '
        '~90 timeline milestones',
    readyText: 'Benchmark notification 0',
    build: ({required delayed, fontFamily}) => _app(
      [
        customerDashboardProvider.overrideWith(
          (ref) => _value(Cached.fresh(benchmarkDashboard()), delayed),
        ),
        notificationsRepositoryProvider.overrideWithValue(
          _BenchmarkNotificationsRepository(),
        ),
      ],
      const NotificationsPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'my-services',
    fixture: 'synthetic volume: 40 orders + 6 subscriptions',
    readyText: 'Purchased services',
    build: ({required delayed, fontFamily}) => _app(
      [
        customerDashboardProvider.overrideWith(
          (ref) => _value(Cached.fresh(benchmarkDashboard()), delayed),
        ),
      ],
      const MyServicesPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'leads',
    fixture: 'synthetic volume: 100 leads',
    readyText: '100 leads',
    build: ({required delayed, fontFamily}) => _app(
      [
        leadsProvider.overrideWith(
          (ref, query) => _value(benchmarkLeads(), delayed),
        ),
      ],
      const LeadsPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'directory',
    fixture: 'synthetic volume: 100 contacts + 100 accounts',
    readyText: 'Benchmark Contact 000',
    build: ({required delayed, fontFamily}) => _app(
      [
        sessionProvider.overrideWithValue(benchmarkStaffSession),
        contactsProvider.overrideWith(
          (ref) => _value(benchmarkContacts(), delayed),
        ),
        accountsProvider.overrideWith(
          (ref) => _value(benchmarkAccounts(), delayed),
        ),
      ],
      const DirectoryPage(),
      fontFamily: fontFamily,
    ),
  ),
  BenchmarkSurface(
    name: 'pipeline',
    fixture: 'synthetic volume: 100 opportunities + 6 stages',
    readyText: 'Benchmark Opportunity 000',
    build: ({required delayed, fontFamily}) => _app(
      [
        sessionProvider.overrideWithValue(benchmarkStaffSession),
        opportunitiesProvider.overrideWith(
          (ref) => _value(benchmarkOpportunities(), delayed),
        ),
        pipelineStagesProvider.overrideWith(
          (ref) => _value(benchmarkStages, delayed),
        ),
      ],
      const PipelinePage(),
      fontFamily: fontFamily,
    ),
  ),
];
