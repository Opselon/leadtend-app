// Public (pre-login) screens: welcome, catalog, support/legal, booking,
// register polish. Fake repositories only — never the real API.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/app/welcome_page.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:leadtend_app/features/auth/presentation/pages/register_page.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:leadtend_app/features/bookings/presentation/pages/public_booking_page.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/repositories/services_repository.dart';
import 'package:leadtend_app/features/services/domain/usecases/services_usecases.dart';
import 'package:leadtend_app/features/services/presentation/pages/services_page.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';
import 'package:leadtend_app/features/settings/domain/repositories/settings_repository.dart';
import 'package:leadtend_app/features/settings/presentation/controllers/settings_controller.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:leadtend_app/features/support/domain/usecases/support_usecases.dart';
import 'package:leadtend_app/features/support/presentation/pages/support_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

ServiceOffering _service(String code, String name, String group, int price) =>
    ServiceOffering(
      JsonRecord({
        'service_code': code,
        'service_name': name,
        'service_group': group,
        'tagline': 'Tagline for $name',
        'price_label': 'From \$$price',
        'billing_period': 'one_time',
        'effective_price_usd': price,
        'discount_percent': 0,
      }),
    );

final class _FakeServices implements ServicesRepository {
  _FakeServices(this.items);
  final List<ServiceOffering> items;
  @override
  Future<Result<Cached<Page<ServiceOffering>>>> catalog({
    int limit = 200,
    int offset = 0,
  }) async => Ok(
    Cached.fresh(
      Page(items: items, total: items.length, limit: limit, offset: 0),
    ),
  );
  @override
  Future<Result<Cached<ServicePlans>>> plans(String serviceCode) async => Ok(
    Cached.fresh(
      ServicePlans(
        serviceCode: serviceCode,
        tiers: const [],
        addons: const [],
        customizationFields: const [],
      ),
    ),
  );
}

final class _FakeSupport implements SupportRepository {
  @override
  Future<Result<ContactSubmissionReceipt>> submitContact(
    ContactMessage message,
  ) => throw UnimplementedError();
  @override
  Future<Result<SupportChannels>> channels() async => const Ok(
    SupportChannels({
      'operator': 'Test Operator',
      'support_email': 'support@example.com',
      'whatsapp_url': null,
      'telegram_url': null,
      'booking_url': '/book',
    }),
  );
  @override
  Future<Result<({String version, List<LegalDocumentSummary> documents})>>
  legalDocuments() async => const Ok((
    version: '2026-01-01.1',
    documents: [
      LegalDocumentSummary({
        'key': 'terms',
        'title': 'Terms of Service',
        'version': '2026-01-01.1',
        'mandatory': true,
      }),
    ],
  ));
  @override
  Future<Result<LegalDocument>> legalDocument(String key) async => const Ok(
    LegalDocument({
      'key': 'terms',
      'title': 'Terms of Service',
      'version': '2026-01-01.1',
      'body_markdown':
          '# Terms\n\n## 1. Agreement\n\nBody text.\n\n'
          '- First point\n- Second point',
    }),
  );
}

final class _FakeBookings extends Fake implements BookingsRepository {
  @override
  Future<Result<BookingCalendarFile>> calendarFile(String id) =>
      throw UnimplementedError();
  _FakeBookings(this.availabilityResult);
  final BookingAvailability availabilityResult;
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
      Ok(availabilityResult);
}

final class _FakeSettings implements SettingsRepository {
  AppSettings saved = const AppSettings(loaded: true);
  @override
  Future<AppSettings> load() async => saved;
  @override
  Future<void> save(AppSettings settings) async => saved = settings;
}

final class _FakeAuth implements AuthRepository {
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

Widget _harness(
  String initial,
  Map<String, WidgetBuilder> routes, {
  List<Override> overrides = const [],
  Brightness brightness = Brightness.dark,
}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      for (final entry in routes.entries)
        GoRoute(path: entry.key, builder: (c, s) => entry.value(c)),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: overrides,
    child: MaterialApp.router(
      theme: brightness == Brightness.dark ? LtTheme.dark() : LtTheme.light(),
      routerConfig: router,
    ),
  );
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('domain', () {
    test('password strength scores length and variety', () {
      expect(PasswordStrength.score(''), 0);
      expect(PasswordStrength.score('short'), 0);
      expect(PasswordStrength.score('longenough'), 1);
      expect(PasswordStrength.score('LongEnough1!x'), 4);
      expect(PasswordStrength.label(''), contains('8 characters'));
    });

    test('humanizeAuthFailure maps transport failures, keeps backend text', () {
      expect(
        humanizeAuthFailure(const NetworkFailure('SocketException')),
        contains('Check your connection'),
      );
      expect(
        humanizeAuthFailure(const RateLimitFailure('slow down')),
        contains('Too many attempts'),
      );
      expect(
        humanizeAuthFailure(const UnauthorizedFailure('Invalid credentials')),
        'Invalid credentials',
      );
    });

    test('service sort by price and name, unpriced last', () {
      final items = [
        _service('b', 'Beta', 'g', 300),
        _service('a', 'Alpha', 'g', 100),
        const ServiceOffering(
          JsonRecord({'service_code': 'c', 'service_name': 'Gamma'}),
        ),
      ];
      expect(sortServices(items, ServiceSort.priceAsc).map((s) => s.code), [
        'a',
        'b',
        'c',
      ]);
      expect(sortServices(items, ServiceSort.nameAsc).map((s) => s.code), [
        'a',
        'b',
        'c',
      ]);
      expect(sortServices(items, ServiceSort.featured).map((s) => s.code), [
        'b',
        'a',
        'c',
      ]);
      expect(serviceGroupCounts(items), {'g': 2});
    });

    test('legal blocks keep headings, bullets and verbatim text', () {
      final blocks = legalBlocks(
        '# Title\n\n## 1. Part\n\nText **bold**.\n'
        '- one\n- two',
      );
      expect(blocks.map((b) => b.kind), [
        LegalBlockKind.heading,
        LegalBlockKind.subheading,
        LegalBlockKind.paragraph,
        LegalBlockKind.bullet,
        LegalBlockKind.bullet,
      ]);
      expect(blocks[2].text, 'Text bold.');
    });

    test('public shell destinations are public-only when signed out', () {
      final paths = destinationsFor(
        const Capabilities.none(),
        signedIn: false,
      ).map((d) => d.path).toList();
      expect(paths, ['/explore', '/services', '/blog', '/updates', '/more']);
    });
  });

  testWidgets('welcome offers create/sign-in/explore and marks seen', (
    tester,
  ) async {
    _setSize(tester, const Size(430, 932));
    final settings = _FakeSettings();
    await tester.pumpWidget(
      _harness(
        '/welcome',
        {
          '/welcome': (_) => const WelcomePage(),
          '/register': (_) => const Scaffold(body: Text('register-screen')),
          '/login': (_) => const Scaffold(body: Text('login-screen')),
          '/services': (_) => const Scaffold(body: Text('services-screen')),
        },
        overrides: [settingsRepositoryProvider.overrideWithValue(settings)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Business growth,\ntended.'), findsOneWidget);
    expect(find.byKey(const Key('welcome-create')), findsOneWidget);
    expect(find.byKey(const Key('welcome-signin')), findsOneWidget);
    expect(find.byKey(const Key('welcome-explore')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('welcome-explore')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('welcome-explore')));
    await tester.pumpAndSettle();
    expect(find.text('services-screen'), findsOneWidget);
    expect(settings.saved.onboardingSeen, isTrue);
  });

  testWidgets('welcome renders wide two-column without overflow', (
    tester,
  ) async {
    _setSize(tester, const Size(1280, 800));
    await tester.pumpWidget(
      _harness(
        '/welcome',
        {'/welcome': (_) => const WelcomePage()},
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_FakeSettings()),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('welcome-create')), findsOneWidget);
  });

  testWidgets('catalog searches, counts and clears filters', (tester) async {
    _setSize(tester, const Size(430, 932));
    final items = [
      _service('web', 'Website Design', 'presence', 590),
      _service('seo', 'Local SEO', 'presence', 249),
      _service('ads', 'Ads Management', 'growth', 399),
    ];
    await tester.pumpWidget(
      _harness(
        '/services',
        {
          '/services': (_) => const Scaffold(body: ServicesPage()),
          '/services/:code': (_) => const Scaffold(),
        },
        overrides: [
          servicesRepositoryProvider.overrideWithValue(_FakeServices(items)),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 services'), findsOneWidget);
    expect(find.text('Presence (2)'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'seo');
    // Search is debounced 250 ms (benchmark).
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('1 of 3 services'), findsOneWidget);
    expect(find.text('Local SEO'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('No matching services'), findsOneWidget);
    await tester.tap(find.text('Clear search & filters'));
    await tester.pumpAndSettle();
    expect(find.text('3 services'), findsOneWidget);
  });

  testWidgets('support groups unavailable channels, legal list opens reader', (
    tester,
  ) async {
    _setSize(tester, const Size(430, 1200));
    await tester.pumpWidget(
      _harness(
        '/support',
        {
          '/support': (_) => const Scaffold(body: SupportPage()),
          '/legal/:key': (_) => const LegalDocumentPage(documentKey: 'terms'),
          '/book': (_) => const Scaffold(),
        },
        overrides: [
          supportRepositoryProvider.overrideWithValue(_FakeSupport()),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('support@example.com'), findsOneWidget);
    expect(find.textContaining('Not available yet:'), findsOneWidget);
    expect(find.textContaining('WhatsApp'), findsWidgets);
    expect(find.text('Send us a message'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Terms of Service'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Terms of Service'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terms of Service'));
    await tester.pumpAndSettle();
    expect(find.text('1. Agreement'), findsOneWidget);
    expect(find.textContaining('First point'), findsOneWidget);
  });

  testWidgets('public booking honest not-configured state routes to support', (
    tester,
  ) async {
    _setSize(tester, const Size(430, 932));
    await tester.pumpWidget(
      _harness(
        '/book',
        {
          '/book': (_) => const Scaffold(body: PublicBookingPage()),
          '/support': (_) => const Scaffold(body: Text('support-screen')),
          '/services': (_) => const Scaffold(),
        },
        overrides: [
          bookingsRepositoryProvider.overrideWithValue(
            _FakeBookings(
              const BookingAvailability(
                configured: false,
                slots: [],
                reason: 'Online booking is not configured yet.',
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Online booking is not open yet'), findsOneWidget);
    expect(
      find.textContaining('Online booking is not configured yet.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Contact support'));
    await tester.pumpAndSettle();
    expect(find.text('support-screen'), findsOneWidget);
  });

  testWidgets('public booking lists real slots when configured', (
    tester,
  ) async {
    _setSize(tester, const Size(430, 932));
    await tester.pumpWidget(
      _harness(
        '/book',
        {
          '/book': (_) => const Scaffold(body: PublicBookingPage()),
          '/login': (_) => const Scaffold(body: Text('login-screen')),
        },
        overrides: [
          bookingsRepositoryProvider.overrideWithValue(
            _FakeBookings(
              BookingAvailability(
                configured: true,
                timezone: 'UTC',
                slots: [
                  (
                    startsAt: DateTime.utc(2027, 1, 5, 10),
                    endsAt: DateTime.utc(2027, 1, 5, 10, 30),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Times shown in UTC'), findsOneWidget);
    expect(find.textContaining('no account needed'), findsOneWidget);
  });

  testWidgets('register shows strength meter and visibility toggle', (
    tester,
  ) async {
    _setSize(tester, const Size(430, 1100));
    await tester.pumpWidget(
      _harness(
        '/register',
        {
          '/register': (_) => const RegisterPage(),
          '/login': (_) => const Scaffold(),
          '/legal/:key': (_) => const Scaffold(),
        },
        overrides: [authRepositoryProvider.overrideWithValue(_FakeAuth())],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'LongEnough1!x',
    );
    await tester.pumpAndSettle();
    expect(find.text('Strong password.'), findsOneWidget);
    expect(find.byTooltip('Show password'), findsOneWidget);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });

  testWidgets('settings controller persists onboarding seen', (tester) async {
    final settings = _FakeSettings();
    final container = ProviderContainer(
      retry: noProviderRetry,
      overrides: [settingsRepositoryProvider.overrideWithValue(settings)],
    );
    addTearDown(container.dispose);
    await container
        .read(settingsControllerProvider.notifier)
        .markOnboardingSeen();
    expect(container.read(settingsControllerProvider).onboardingSeen, isTrue);
    expect(settings.saved.onboardingSeen, isTrue);
  });
}
