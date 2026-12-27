@Tags(['golden'])
library;

// Golden screenshots of real UI. Data is a dated capture of the real
// public API (real_public_data.dart) or honest empty states — never
// invented. Generated locally with
// `flutter test --update-goldens --tags golden` and excluded from CI
// (--exclude-tags golden) so platform font differences cannot flake CI.
// The generated PNGs are copied to docs/screenshots for the README.
import 'dart:io';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/app/welcome_page.dart';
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
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:leadtend_app/features/support/presentation/pages/support_page.dart';

import 'real_public_data.dart';

final class _Auth implements AuthRepository {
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
  Future<Result<Session>> login(String i, String p) async =>
      const Err(UnauthorizedFailure('Signed out'));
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
  }) async =>
      const Err(ValidationFailure('not used'));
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
  }) async =>
      const Ok(null);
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
  Future<Result<Session>> switchWorkspace(String workspaceId) async =>
      const Err(UnauthorizedFailure('Signed out'));
}

final class _Services implements ServicesRepository {
  @override
  Future<Result<Page<ServiceOffering>>> catalog({
    int limit = 200,
    int offset = 0,
  }) async =>
      Ok(
        Page(
          items: realServices,
          total: realCatalogTotal,
          limit: limit,
          offset: 0,
        ),
      );
  @override
  Future<Result<ServicePlans>> plans(String serviceCode) async => Ok(realPlans);
}

final class _Support implements SupportRepository {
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

final class _Bookings implements BookingsRepository {
  @override
  Future<Result<Page<Booking>>> myBookings({
    int limit = 100,
    int offset = 0,
  }) async =>
      const Ok(Page(items: [], total: 0, limit: 100, offset: 0));
  @override
  Future<Result<Booking>> cancel(String id, {String? reason}) async =>
      const Err(NotFoundFailure('not used'));
  @override
  Future<Result<Booking>> reschedule(String id, DateTime slotStart) async =>
      const Err(NotFoundFailure('not used'));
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

final class _Explore implements ExploreRepository {
  @override
  Future<Result<List<Article>>> articles() async => Ok(realArticles);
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

Widget _harness(String initial, {bool light = false}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomePage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, __) => const ForgotPasswordPage(),
      ),
      GoRoute(path: '/legal/:key', builder: (_, __) => const Scaffold()),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/services', builder: (_, __) => const ServicesPage()),
          GoRoute(
            path: '/services/:code',
            builder: (_, state) => ServiceDetailPage(
              serviceCode: state.pathParameters['code'] ?? '',
            ),
          ),
          GoRoute(path: '/book', builder: (_, __) => const PublicBookingPage()),
          GoRoute(
            path: '/explore',
            builder: (_, __) => const ExploreHomePage(),
          ),
          GoRoute(path: '/blog', builder: (_, __) => const BlogPage()),
          GoRoute(path: '/updates', builder: (_, __) => const UpdatesPage()),
          GoRoute(path: '/more', builder: (_, __) => const MorePage()),
          GoRoute(path: '/support', builder: (_, __) => const SupportPage()),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(_Auth()),
      servicesRepositoryProvider.overrideWithValue(_Services()),
      supportRepositoryProvider.overrideWithValue(_Support()),
      bookingsRepositoryProvider.overrideWithValue(_Bookings()),
      settingsRepositoryProvider.overrideWithValue(_Settings()),
      exploreRepositoryProvider.overrideWithValue(_Explore()),
    ],
    child: MaterialApp.router(
      // Roboto is loaded in setUpAll; applying it as the family keeps
      // button label styles from falling back to the Ahem block font.
      theme: (light ? LtTheme.light() : LtTheme.dark()).copyWith(
        textTheme: (light ? LtTheme.light() : LtTheme.dark())
            .textTheme
            .apply(fontFamily: 'Roboto'),
      ),
      routerConfig: router,
    ),
  );
}

Future<void> _loadRealFonts() async {
  // Golden tests default to the Ahem block font; load Roboto + icons from
  // the Flutter SDK cache when available so screenshots are readable.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/workspace/.tools/flutter';
  final fonts = <String, List<String>>{
    'Roboto': [
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf',
    ],
    'MaterialIcons': [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    var added = false;
    for (final path in entry.value) {
      final file = File(path);
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
        added = true;
      }
    }
    if (added) await loader.load();
  }
}

void main() {
  setUpAll(_loadRealFonts);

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
}
