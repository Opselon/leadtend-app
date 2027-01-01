@Tags(['golden'])
library;

// Golden screenshots of real UI. Data is a dated capture of the real
// public API (real_public_data.dart) or honest empty states — never
// invented. Regenerate with
// `flutter test --update-goldens --tags golden`. Pinned in CI on Ubuntu
// (the one golden platform, issue #15): the analyze-test job runs
// `flutter test --tags golden` after the main suite, with real fonts
// resolved from the SDK (test/support/golden_fonts.dart).
// The generated PNGs are copied to docs/screenshots for the README.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/app/welcome_page.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:leadtend_app/features/auth/presentation/pages/password_pages.dart';
import 'package:leadtend_app/features/auth/presentation/pages/register_page.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/bookings/presentation/pages/public_booking_page.dart';
import 'package:leadtend_app/features/customer_workspace/data/migration_repository.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/migration_page.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/explore/domain/repositories/explore_repository.dart';
import 'package:leadtend_app/features/explore/presentation/pages/content_pages.dart';
import 'package:leadtend_app/features/explore/presentation/pages/discover_pages.dart';
import 'package:leadtend_app/features/explore/presentation/pages/explore_home_page.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/repositories/services_repository.dart';
import 'package:leadtend_app/features/services/presentation/pages/service_detail_page.dart';
import 'package:leadtend_app/features/services/presentation/pages/services_page.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';
import 'package:leadtend_app/features/settings/domain/repositories/settings_repository.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents_repository.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:leadtend_app/features/support/presentation/pages/support_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

import 'real_public_data.dart';

final class _Auth implements AuthRepository {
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
  Future<Result<AuthProviders>> providers() async => const Ok(
    AuthProviders(
      passwordEnabled: true,
      googleEnabled: true,
      registrationEnabled: true,
      emailVerificationRequired: false,
      mailConfigured: true,
    ),
  );
  @override
  Future<Result<Session>> currentSession() async =>
      const Err(UnauthorizedFailure('Signed out'));
  @override
  Future<Result<LoginOutcome>> login(String i, String p) async =>
      const Err(UnauthorizedFailure('Signed out'));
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
  }) async => const Err(ValidationFailure('not used'));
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
  Future<Result<void>> resetPassword(String t, String p) async =>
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
  }) async => const Err(UnauthorizedFailure('Signed out'));

  @override
  Future<Result<Session>> switchWorkspace(String workspaceId) async =>
      const Err(UnauthorizedFailure('Signed out'));
}

final class _Services implements ServicesRepository {
  @override
  Future<Result<Cached<Page<ServiceOffering>>>> catalog({
    int limit = 200,
    int offset = 0,
  }) async => Ok(
    Cached.fresh(
      Page(
        items: realServices,
        total: realCatalogTotal,
        limit: limit,
        offset: 0,
      ),
    ),
  );
  @override
  Future<Result<Cached<ServicePlans>>> plans(String serviceCode) async =>
      Ok(Cached.fresh(realPlans));
}

final class _Support implements SupportRepository {
  @override
  Future<Result<ContactSubmissionReceipt>> submitContact(
    ContactMessage message,
  ) => throw UnimplementedError();
  @override
  Future<Result<SupportChannels>> channels() async =>
      const Ok(realSupportChannels);
  @override
  Future<Result<({String version, List<LegalDocumentSummary> documents})>>
  legalDocuments() async =>
      Ok((version: realLegalVersion, documents: realLegalDocuments));
  @override
  Future<Result<LegalDocument>> legalDocument(String key) async =>
      const Err(NotFoundFailure('not used'));
}

final class _Bookings extends Fake implements BookingsRepository {
  @override
  Future<Result<BookingCalendarFile>> calendarFile(String id) =>
      throw UnimplementedError();
  @override
  Future<Result<Cached<Page<Booking>>>> myBookings({
    int limit = 100,
    int offset = 0,
  }) async =>
      Ok(Cached.fresh(const Page(items: [], total: 0, limit: 100, offset: 0)));
  @override
  Future<Result<Booking>> cancel(String id, {String? reason}) async =>
      const Err(NotFoundFailure('not used'));
  @override
  Future<Result<Booking>> reschedule(String id, DateTime slotStart) async =>
      const Err(NotFoundFailure('not used'));
  @override
  Future<Result<BookingHold>> holdSlot(
    DateTime slotStart, {
    String? hostSlug,
    String? eventTypeSlug,
  }) async => const Err(NotFoundFailure('not used'));
  @override
  Future<Result<Booking>> requestBooking(
    String holdToken,
    GuestBookingDetails details,
  ) async => const Err(NotFoundFailure('not used'));
  @override
  Future<Result<GuestWaitlistEntry>> joinWaitlist(
    GuestBookingDetails details, {
    String? hostSlug,
    String? eventTypeSlug,
    DateTime? desiredStart,
  }) async => const Err(NotFoundFailure('not used'));
  @override
  Future<Result<BookingAvailability>> availability() async =>
      const Ok(realBookingAvailability);
}

final class _Settings implements SettingsRepository {
  @override
  Future<AppSettings> load() async =>
      const AppSettings(loaded: true, onboardingSeen: true);
  @override
  Future<void> save(AppSettings settings) async {}
}

/// Dated capture of the real public checkout state (2027-01-01):
/// Paddle/MoonPay disabled pending partner activation,
/// CoinRemitter Bitcoin live. Invoice/analysis reads are not
/// rendered by these goldens.
final class _SharedDocuments implements SharedDocumentsRepository {
  @override
  Future<Result<PublicCheckoutConfig>> checkoutConfig() async => const Ok(
    PublicCheckoutConfig({
      'brand': 'LeadTend',
      'plans': [],
      'paddle': {'enabled': false},
      'moonpay': {'enabled': false},
      'coinremitter': {'enabled': true},
    }),
  );
  @override
  Future<Result<PublicInvoice>> publicInvoice(String token) async =>
      const Err(NotFoundFailure('Invoice not found'));
  @override
  Future<Result<PublicAnalysisReport>> publicAnalysis(String token) async =>
      const Err(NotFoundFailure('Analysis not found'));
}

final class _Explore implements ExploreRepository {
  @override
  Future<Result<List<Article>>> articles() async => Ok(realArticles);
  @override
  Future<Result<ArticleDetail>> articleDetail(String slug) async =>
      const Err(NotFoundFailure('No article detail in fake.'));
  @override
  Future<Result<List<AppRelease>>> releases() async => const Ok([]);
  @override
  Future<Result<List<RoadmapItem>>> roadmap() async => const Ok([]);
  @override
  Future<Result<List<HealthProbe>>> health() async => const Ok([]);
  @override
  Future<List<Bookmark>> bookmarks() async => const [];
  @override
  Future<void> saveBookmarks(List<Bookmark> bookmarks) async {}
  @override
  Future<List<String>> recentSearches() async => const [];
  @override
  Future<void> saveRecentSearches(List<String> searches) async {}
  @override
  Future<String?> seenWhatsNewVersion() async => null;
  @override
  Future<void> markWhatsNewSeen(String version) async {}
}

/// Honest empty migration state for goldens: no entities loaded
/// from a server in tests, so the wizard shows its real empty
/// entity list rather than invented rows.
final class _Migration implements MigrationRepository {
  @override
  Future<Result<JsonMap>> entities() async => const Ok({
    'entities': <Object?>[],
    'max_file_bytes': 5242880,
    'max_rows': 10000,
  });
  @override
  Future<Result<Object?>> jobs({String? entity, int limit = 20}) async =>
      const Ok({'items': <Object?>[], 'total': 0, 'limit': 20, 'offset': 0});
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Widget _harness(String initial, {bool light = false}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomePage()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordPage(),
      ),
      GoRoute(path: '/legal/:key', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/pricing', builder: (_, _) => const PricingPage()),
      GoRoute(path: '/compare', builder: (_, _) => const ComparePage()),
      GoRoute(path: '/about', builder: (_, _) => const AboutPage()),
      GoRoute(path: '/search', builder: (_, _) => const PublicSearchPage()),
      GoRoute(path: '/bookmarks', builder: (_, _) => const BookmarksPage()),
      GoRoute(
        path: '/migration',
        builder: (_, _) => const Scaffold(body: MigrationPage()),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/services', builder: (_, _) => const ServicesPage()),
          GoRoute(
            path: '/services/:code',
            builder: (_, state) => ServiceDetailPage(
              serviceCode: state.pathParameters['code'] ?? '',
            ),
          ),
          GoRoute(path: '/book', builder: (_, _) => const PublicBookingPage()),
          GoRoute(path: '/explore', builder: (_, _) => const ExploreHomePage()),
          GoRoute(path: '/blog', builder: (_, _) => const BlogPage()),
          GoRoute(path: '/updates', builder: (_, _) => const UpdatesPage()),
          GoRoute(path: '/more', builder: (_, _) => const MorePage()),
          GoRoute(path: '/support', builder: (_, _) => const SupportPage()),
        ],
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      authRepositoryProvider.overrideWithValue(_Auth()),
      servicesRepositoryProvider.overrideWithValue(_Services()),
      supportRepositoryProvider.overrideWithValue(_Support()),
      bookingsRepositoryProvider.overrideWithValue(_Bookings()),
      settingsRepositoryProvider.overrideWithValue(_Settings()),
      exploreRepositoryProvider.overrideWithValue(_Explore()),
      migrationRepositoryProvider.overrideWithValue(_Migration()),
      sharedDocumentsRepositoryProvider.overrideWithValue(_SharedDocuments()),
    ],
    child: MaterialApp.router(
      // Roboto is loaded in setUpAll; applying it as the family keeps
      // button label styles from falling back to the Ahem block font.
      theme: (light ? LtTheme.light() : LtTheme.dark()).copyWith(
        textTheme: (light ? LtTheme.light() : LtTheme.dark()).textTheme.apply(
          fontFamily: 'Roboto',
        ),
      ),
      routerConfig: router,
    ),
  );
}

void main() {
  setUpAll(loadGoldenFonts);

  Future<void> shot(
    WidgetTester tester,
    String route,
    String name, {
    Size size = const Size(430, 932),
    bool light = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(route, light: light));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('welcome dark mobile', (tester) async {
    await shot(tester, '/welcome', 'welcome-mobile');
  });
  testWidgets('welcome light desktop', (tester) async {
    await shot(
      tester,
      '/welcome',
      'welcome-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
  testWidgets('login dark mobile', (tester) async {
    await shot(tester, '/login', 'login-mobile');
  });
  testWidgets('login light desktop', (tester) async {
    await shot(
      tester,
      '/login',
      'login-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
  testWidgets('register dark mobile', (tester) async {
    await shot(
      tester,
      '/register',
      'register-mobile',
      size: const Size(430, 1100),
    );
  });
  testWidgets('forgot password dark mobile', (tester) async {
    await shot(tester, '/forgot-password', 'forgot-mobile');
  });
  testWidgets('services dark mobile (real catalog)', (tester) async {
    await shot(tester, '/services', 'services-mobile');
  });
  testWidgets('services light desktop (real catalog)', (tester) async {
    await shot(
      tester,
      '/services',
      'services-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
  testWidgets('service detail dark mobile (real plans)', (tester) async {
    await shot(
      tester,
      '/services/website-design-development',
      'service-detail-mobile',
      size: const Size(430, 1100),
    );
  });
  testWidgets('support dark mobile (real channels)', (tester) async {
    await shot(
      tester,
      '/support',
      'support-mobile',
      size: const Size(430, 1100),
    );
  });
  testWidgets('booking dark mobile (honest not-configured)', (tester) async {
    await shot(tester, '/book', 'booking-mobile');
  });
  testWidgets('explore dark mobile (real catalog + blog)', (tester) async {
    await shot(
      tester,
      '/explore',
      'explore-mobile',
      size: const Size(430, 1100),
    );
  });
  testWidgets('explore light mobile (real catalog + blog)', (tester) async {
    await shot(
      tester,
      '/explore',
      'explore-mobile-light',
      size: const Size(430, 1100),
      light: true,
    );
  });
  testWidgets('explore light desktop', (tester) async {
    await shot(
      tester,
      '/explore',
      'explore-desktop-light',
      size: const Size(1280, 900),
      light: true,
    );
  });
  testWidgets('blog dark mobile (real RSS articles)', (tester) async {
    await shot(tester, '/blog', 'blog-mobile', size: const Size(430, 1100));
  });
  testWidgets('updates dark mobile', (tester) async {
    await shot(
      tester,
      '/updates',
      'updates-mobile',
      size: const Size(430, 1100),
    );
  });
  testWidgets('more dark mobile', (tester) async {
    await shot(tester, '/more', 'more-mobile', size: const Size(430, 1100));
  });
  testWidgets('pricing dark mobile (real catalog)', (tester) async {
    await shot(
      tester,
      '/pricing',
      'pricing-mobile',
      size: const Size(430, 1100),
    );
  });
  testWidgets('pricing light desktop (real catalog)', (tester) async {
    await shot(
      tester,
      '/pricing',
      'pricing-desktop-light',
      size: const Size(1280, 900),
      light: true,
    );
  });
  testWidgets('about dark mobile (socials)', (tester) async {
    await shot(tester, '/about', 'about-mobile', size: const Size(430, 1100));
  });
  testWidgets('search dark mobile (suggested)', (tester) async {
    await shot(tester, '/search', 'search-mobile', size: const Size(430, 1100));
  });
  testWidgets('bookmarks dark mobile (honest empty)', (tester) async {
    await shot(
      tester,
      '/bookmarks',
      'bookmarks-mobile',
      size: const Size(430, 1100),
    );
  });
  testWidgets('compare dark mobile (real catalog)', (tester) async {
    await shot(
      tester,
      '/compare',
      'compare-mobile',
      size: const Size(430, 1100),
    );
  });
  testWidgets('migration dark mobile', (tester) async {
    await shot(
      tester,
      '/migration',
      'migration-mobile',
      size: const Size(430, 1100),
    );
  });
}
