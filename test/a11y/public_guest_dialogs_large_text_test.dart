// Large-text layout on the public/guest dialogs, sheets and
// menus — bookmarks clear-all, compare service picker, support
// chat sheet/close/status menu, catalog sort menu, service
// customization picker (order creation), guest booking and
// waitlist details + outcome dialogs, guest manage/waitlist
// dialogs with their reschedule/cancel/decline/leave dialogs,
// and the phone shell "More" sheet: each is opened through its
// real production control and must render without overflow at
// accessibility text sizes on a narrow phone and on desktop,
// in both themes, and pass the tap-target and labeled-target
// guidelines. The shell sheet is a phone-only surface (desktop
// uses the sidebar), so it is probed at phone sizes only.
//
// Denominator (grep showDialog/showModalBottomSheet/
// confirmDialog/PopupMenuButton/DropdownButtonFormField over
// explore, support, services, public/guest bookings and the
// shell): 15 call sites serving 18 surfaces — the guest details
// form, the outcome dialog and the waitlist leave/decline
// confirm each serve two flows. Because those surfaces were
// clean, the probe continues to the next unprobed surface
// class: the 18 public/guest pages themselves at large text.
//
// Fixture rows are test-only (example.com account, long names
// so wrapping is exercised); no real customer data and no
// network. Dependencies: the explore/support/services/bookings
// pages and the shell, with their repositories and the local
// bookmark store overridden here.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/bookmarks/bookmark_store.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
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
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_chat_repository.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:leadtend_app/features/support/presentation/pages/chat_pages.dart';
import 'package:leadtend_app/features/support/presentation/pages/support_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';
import '../support/phone_height_reveal.dart';

const _longService =
    'Managed website, CRM and international lead generation '
    'for growing businesses';
const _longServiceTwo =
    'Complete online presence and customer acquisition '
    'programme for professional services firms';
const _longOption =
    'English, German and Persian pages with full '
    'localisation review';

Session _session(List<String> permissions) => Session(
  user: const AppUser(
    id: 'user-1',
    email: 'customer.with.a.long.address@example.com',
    displayName: 'Example Customer With A Long Display Name',
    emailVerified: true,
  ),
  workspace: const Workspace(
    id: 'workspace-1',
    name: 'Example International Business Services Limited',
    slug: 'example-international-business-services',
  ),
  role: 'sales_member',
  roleKey: 'customer',
  roleName: 'Customer',
  capabilities: Capabilities(
    roleKey: 'customer',
    roleName: 'Customer',
    permissions: [
      for (final key in permissions) GrantedPermission(key: key, scope: 'own'),
    ],
  ),
);

DateTime get _slotStart => DateTime.now().toUtc().add(const Duration(days: 3));

Booking _booking() => Booking(
  JsonRecord({
    'id': 'booking-1',
    'status': 'pending',
    'slot_start': _slotStart.toIso8601String(),
    'slot_end': _slotStart.add(const Duration(minutes: 30)).toIso8601String(),
    'timezone': 'Europe/Berlin',
    'host_name': 'Example Host With A Long Display Name',
    'event_type_name': 'Product walkthrough and onboarding planning call',
    'location': 'Video call — link sent by email before the meeting',
    'service': _longService,
    'reschedule_count': 1,
    'max_reschedules': 2,
    'email_notification_status': 'sent',
    'manage_url': 'https://leadtend.tech/book/manage/fixture-token',
  }),
);

GuestWaitlistEntry _entry(String status) => GuestWaitlistEntry(
  JsonRecord({
    'id': 'wait-1',
    'status': status,
    'position': status == 'waiting' ? 2 : null,
    'host_name': 'Example Host With A Long Display Name',
    'event_type_name': 'Product walkthrough and onboarding planning call',
    'desired_start': _slotStart.toIso8601String(),
    'offered_slot_start': status == 'offered'
        ? _slotStart.toIso8601String()
        : null,
    'offered_slot_end': status == 'offered'
        ? _slotStart.add(const Duration(minutes: 30)).toIso8601String()
        : null,
    'offer_expires_at': status == 'offered'
        ? _slotStart.subtract(const Duration(hours: 2)).toIso8601String()
        : null,
    'waitlist_url': 'https://leadtend.tech/book/waitlist/fixture-token',
  }),
);

final class _FixtureBookingsRepository extends Fake
    implements BookingsRepository {
  String entryStatus = 'offered';

  @override
  Future<Result<BookingAvailability>> availability() async => Ok(
    BookingAvailability(
      configured: true,
      timezone: 'Europe/Berlin',
      waitlistEnabled: true,
      slots: [
        (
          startsAt: _slotStart,
          endsAt: _slotStart.add(const Duration(minutes: 30)),
        ),
        (
          startsAt: _slotStart.add(const Duration(days: 1)),
          endsAt: _slotStart.add(const Duration(days: 1, minutes: 30)),
        ),
      ],
    ),
  );

  @override
  Future<Result<BookingHold>> holdSlot(
    DateTime slotStart, {
    String? hostSlug,
    String? eventTypeSlug,
  }) async => Ok(
    BookingHold(
      JsonRecord({
        'id': 'hold-1',
        'status': 'held',
        'hold_token': 'fixture-hold-token',
        'hold_expires_at': _slotStart
            .subtract(const Duration(days: 2))
            .toIso8601String(),
      }),
    ),
  );

  @override
  Future<Result<Booking>> requestBooking(
    String holdToken,
    GuestBookingDetails details,
  ) async => Ok(_booking());

  @override
  Future<Result<GuestWaitlistEntry>> joinWaitlist(
    GuestBookingDetails details, {
    String? hostSlug,
    String? eventTypeSlug,
    DateTime? desiredStart,
  }) async => Ok(_entry('waiting'));

  @override
  Future<Result<Booking>> managedBooking(String token) async => Ok(_booking());

  @override
  Future<Result<GuestWaitlistEntry>> waitlistEntry(String token) async =>
      Ok(_entry(entryStatus));
}

final class _FixtureServicesRepository extends Fake
    implements ServicesRepository {
  @override
  Future<Result<Cached<Page<ServiceOffering>>>> catalog({
    int limit = 200,
    int offset = 0,
  }) async => Ok(
    Cached.fresh(
      Page(
        items: [
          const ServiceOffering(
            JsonRecord({
              'service_code': 'managed-presence',
              'service_name': _longService,
              'service_group': 'Websites and customer acquisition',
              'price_label': 'From \$490',
            }),
          ),
          const ServiceOffering(
            JsonRecord({
              'service_code': 'complete-presence',
              'service_name': _longServiceTwo,
              'service_group': 'Websites and customer acquisition',
              'price_label': 'From \$990',
            }),
          ),
        ],
        total: 2,
        limit: limit,
        offset: offset,
      ),
    ),
  );

  @override
  Future<Result<Cached<ServicePlans>>> plans(String serviceCode) async => Ok(
    Cached.fresh(
      ServicePlans(
        serviceCode: serviceCode,
        tiers: [
          const ServiceTier({
            'tier_key': 'growth',
            'name': 'Growth plan for international businesses',
            'service_name': _longService,
            'price_usd': 490,
            'billing_period': 'month',
            'is_recommended': true,
            'features': ['Managed website', 'CRM included'],
          }),
        ],
        addons: const [],
        customizationFields: [
          const CustomizationField({
            'key': 'languages',
            'label': 'Website languages and localisation',
            'type': 'select',
            'options': [_longOption, 'English only'],
          }),
        ],
      ),
    ),
  );
}

final class _FixtureSupportChatRepository extends Fake
    implements SupportChatRepository {
  @override
  Future<Result<List<SupportConversation>>> myConversations() async =>
      const Ok([
        SupportConversation(
          id: 'conversation-1',
          subject: 'Question about my international website project',
          status: 'open',
        ),
      ]);

  @override
  Future<Result<List<SupportChatMessage>>> myMessages(
    String conversationId,
  ) async => Ok([
    SupportChatMessage(
      id: 'message-1',
      body: 'Hello, I have a question about the project timeline.',
      senderRole: 'customer',
      createdAt: DateTime.utc(2026, 12, 1, 10),
    ),
  ]);

  @override
  Future<Result<List<SupportChatMessage>>> staffMessages(
    String conversationId,
  ) => myMessages(conversationId);
}

final class _FixtureExploreRepository extends Fake
    implements ExploreRepository {
  static const _article = Article(
    title: 'How international businesses win customers online',
    url: 'https://leadtend.tech/blog/international-customers',
    description:
        'A practical guide to websites, search visibility and '
        'customer acquisition for growing international businesses.',
    category: 'Growth',
    slugValue: 'international-customers',
    fromApi: true,
  );

  @override
  Future<Result<List<Article>>> articles() async => const Ok([_article]);

  @override
  Future<Result<ArticleDetail>> articleDetail(String slug) async => const Ok(
    ArticleDetail(
      article: _article,
      sections: [
        ArticleSection(
          heading: 'Start with a website customers can trust',
          paragraphs: [
            'Customers compare providers online before they ever '
                'make contact, so the website has to answer their '
                'questions clearly and honestly.',
          ],
        ),
      ],
      keyTakeaways: ['Trust comes before traffic.'],
    ),
  );

  @override
  Future<Result<List<AppRelease>>> releases() async => Ok([
    AppRelease(
      tag: 'v0.110.0',
      name: 'LeadTend app update',
      url: 'https://example.com/releases/v0.110.0',
      notes: 'Accessibility and reliability improvements.',
      publishedAt: DateTime.utc(2027, 1, 2),
    ),
  ]);

  @override
  Future<Result<List<RoadmapItem>>> roadmap() async => const Ok([
    RoadmapItem(
      number: 1,
      title: 'Public roadmap item with a long descriptive title',
      url: 'https://example.com/issues/1',
      labels: ['enhancement'],
    ),
  ]);

  @override
  Future<Result<List<HealthProbe>>> health() async => Ok([
    HealthProbe(
      name: 'LeadTend website and public API',
      ok: true,
      latencyMs: 120,
      checkedAt: DateTime.utc(2027, 1, 2, 10),
      detail: 'Responding normally',
    ),
  ]);

  @override
  Future<List<String>> recentSearches() async => const [
    'international website pricing',
  ];

  @override
  Future<void> saveRecentSearches(List<String> searches) async {}

  @override
  Future<String?> seenWhatsNewVersion() async => null;

  @override
  Future<void> markWhatsNewSeen(String version) async {}
}

final class _FixtureSupportRepository extends Fake
    implements SupportRepository {
  @override
  Future<Result<SupportChannels>> channels() async => const Ok(
    SupportChannels({
      'operator': 'LeadTend',
      'support_email': 'support@example.com',
      'human_support': true,
    }),
  );

  @override
  Future<Result<({String version, List<LegalDocumentSummary> documents})>>
  legalDocuments() async => const Ok((
    version: '2027-01',
    documents: [
      LegalDocumentSummary({
        'key': 'privacy',
        'title': 'Privacy policy',
        'version': '2027-01',
      }),
      LegalDocumentSummary({
        'key': 'terms',
        'title': 'Terms of service',
        'version': '2027-01',
      }),
    ],
  ));
}

final class _FixtureBookmarkStore implements BookmarkStore {
  @override
  Future<List<Bookmark>> load() async => const [
    Bookmark(
      kind: 'service',
      id: 'managed-presence',
      title: _longService,
      route: '/services/managed-presence',
      subtitle: 'Websites and customer acquisition — from \$490',
    ),
    Bookmark(
      kind: 'article',
      id: 'article-1',
      title: 'How international businesses win customers online',
      route: '/blog/article-1',
    ),
  ];

  @override
  Future<void> save(List<Bookmark> bookmarks) async {}
}

Widget _app(
  Widget page, {
  required bool light,
  required double scale,
  Session? session,
  _FixtureBookingsRepository? bookings,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(session),
      bookingsRepositoryProvider.overrideWithValue(
        bookings ?? _FixtureBookingsRepository(),
      ),
      servicesRepositoryProvider.overrideWithValue(
        _FixtureServicesRepository(),
      ),
      supportChatRepositoryProvider.overrideWithValue(
        _FixtureSupportChatRepository(),
      ),
      bookmarkStoreProvider.overrideWithValue(_FixtureBookmarkStore()),
      exploreRepositoryProvider.overrideWithValue(_FixtureExploreRepository()),
      supportRepositoryProvider.overrideWithValue(_FixtureSupportRepository()),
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

Widget _shellApp({required bool light, required double scale}) {
  final router = GoRouter(
    initialLocation: '/explore',
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          for (final path in [
            '/explore',
            '/services',
            '/blog',
            '/updates',
            '/more',
          ])
            GoRoute(
              path: path,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('Section'))),
            ),
        ],
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [sessionProvider.overrideWithValue(null)],
    child: MaterialApp.router(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

typedef _Probe = ({
  String name,
  String marker,
  bool phoneOnly,
  Future<void> Function(WidgetTester tester, bool light, double scale) open,
});

Future<void> _pump(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tapAtPhoneHeight(tester, finder);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tapAtPhoneHeight(tester, finder);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _fillGuestDetails(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('guest-booking-name')),
    'Example Visitor With A Long Name',
  );
  await tester.enterText(
    find.byKey(const Key('guest-booking-email')),
    'visitor.with.a.long.address@example.com',
  );
  // Tap the checkbox control itself: at phone height the tile
  // title wraps tall and a center tap on the title text does
  // not toggle the tile.
  await tapAtPhoneHeight(
    tester,
    find.descendant(
      of: find.byKey(const Key('guest-booking-consent')),
      matching: find.byType(Checkbox),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await _tapKey(tester, 'guest-booking-submit');
}

Future<void> _openManaged(WidgetTester tester, {required bool waitlist}) async {
  if (waitlist) await _tapText(tester, 'Waitlist link');
  await tester.enterText(
    find.byKey(const Key('guest-manage-link-field')),
    waitlist
        ? 'https://leadtend.tech/book/waitlist/fixture-token'
        : 'https://leadtend.tech/book/manage/fixture-token',
  );
  await _tapKey(tester, 'guest-manage-open-button');
}

void main() {
  setUpAll(loadGoldenFonts);

  _Probe pageProbe({
    required String name,
    required String marker,
    required Widget Function() page,
    required Future<void> Function(WidgetTester tester) act,
    Session? session,
    String? entryStatus,
  }) => (
    name: name,
    marker: marker,
    phoneOnly: false,
    open: (tester, light, scale) async {
      final bookings = _FixtureBookingsRepository();
      if (entryStatus != null) bookings.entryStatus = entryStatus;
      await _pump(
        tester,
        _app(
          page(),
          light: light,
          scale: scale,
          session: session,
          bookings: bookings,
        ),
      );
      await act(tester);
    },
  );

  final probes = <_Probe>[
    pageProbe(
      name: 'remove all bookmarks confirm',
      marker: 'Remove all bookmarks?',
      page: BookmarksPage.new,
      act: (tester) async {
        final opener = find.byTooltip('Remove all bookmarks');
        await tapAtPhoneHeight(tester, opener);
        await tester.pump(const Duration(milliseconds: 600));
      },
    ),
    pageProbe(
      name: 'compare service picker menu',
      marker: _longServiceTwo,
      page: ComparePage.new,
      act: (tester) async {
        await tapAtPhoneHeight(
          tester,
          find.byType(DropdownButtonFormField<String>),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
      },
    ),
    pageProbe(
      name: 'new support conversation sheet',
      marker: 'Start conversation',
      page: SupportChatListPage.new,
      session: _session(const []),
      act: (tester) => _tapText(tester, 'New conversation'),
    ),
    pageProbe(
      name: 'close support conversation confirm',
      marker: 'Close conversation?',
      page: () => const SupportChatThreadPage(
        conversationId: 'conversation-1',
        subject: 'Question about my international website project',
      ),
      session: _session(const []),
      act: (tester) async {
        await tapAtPhoneHeight(tester, find.byTooltip('Close conversation'));
        await tester.pump(const Duration(milliseconds: 600));
      },
    ),
    pageProbe(
      name: 'support conversation status menu',
      marker: 'Resolved',
      page: () => const SupportChatThreadPage(
        conversationId: 'conversation-1',
        subject: 'Question about my international website project',
        staff: true,
      ),
      session: _session(const [Perm.supportChatManage]),
      act: (tester) async {
        await tapAtPhoneHeight(tester, find.byTooltip('Set status'));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
      },
    ),
    pageProbe(
      name: 'catalog sort menu',
      marker: 'Price: low to high',
      page: ServicesPage.new,
      act: (tester) => _tapText(tester, 'Featured'),
    ),
    pageProbe(
      name: 'service customization picker menu',
      marker: _longOption,
      page: () => const ServiceDetailPage(serviceCode: 'managed-presence'),
      session: _session(const [Perm.ordersCreate]),
      act: (tester) async {
        final dropdown = find.byType(DropdownButtonFormField<String>);
        await tapAtPhoneHeight(tester, dropdown);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
      },
    ),
    pageProbe(
      name: 'guest booking details dialog',
      marker: 'Request this meeting',
      page: PublicBookingPage.new,
      act: (tester) => _tapKey(tester, 'guest-booking-slot-0'),
    ),
    pageProbe(
      name: 'guest waitlist details dialog',
      marker: 'Join the waitlist',
      page: PublicBookingPage.new,
      act: (tester) => _tapKey(tester, 'guest-booking-waitlist-button'),
    ),
    pageProbe(
      name: 'guest booking outcome dialog',
      marker: 'Booking request sent',
      page: PublicBookingPage.new,
      act: (tester) async {
        await _tapKey(tester, 'guest-booking-slot-0');
        await _fillGuestDetails(tester);
      },
    ),
    pageProbe(
      name: 'guest waitlist outcome dialog',
      marker: 'You are on the waitlist',
      page: PublicBookingPage.new,
      act: (tester) async {
        await _tapKey(tester, 'guest-booking-waitlist-button');
        await _fillGuestDetails(tester);
      },
    ),
    pageProbe(
      name: 'managed guest booking dialog',
      marker: 'Your booking',
      page: PublicBookingPage.new,
      act: (tester) => _openManaged(tester, waitlist: false),
    ),
    pageProbe(
      name: 'guest waitlist entry dialog',
      marker: 'Your waitlist entry',
      page: PublicBookingPage.new,
      act: (tester) => _openManaged(tester, waitlist: true),
    ),
    pageProbe(
      name: 'guest reschedule picker dialog',
      marker: 'Pick a new time',
      page: PublicBookingPage.new,
      act: (tester) async {
        await _openManaged(tester, waitlist: false);
        await _tapKey(tester, 'guest-manage-reschedule-button');
      },
    ),
    pageProbe(
      name: 'guest cancel booking dialog',
      marker: 'Cancel this booking?',
      page: PublicBookingPage.new,
      act: (tester) async {
        await _openManaged(tester, waitlist: false);
        await _tapKey(tester, 'guest-manage-cancel-button');
      },
    ),
    pageProbe(
      name: 'decline waitlist offer confirm',
      marker: 'Decline this offer?',
      page: PublicBookingPage.new,
      entryStatus: 'offered',
      act: (tester) async {
        await _openManaged(tester, waitlist: true);
        await _tapKey(tester, 'guest-waitlist-decline-button');
      },
    ),
    pageProbe(
      name: 'leave waitlist confirm',
      marker: 'Leave the waitlist?',
      page: PublicBookingPage.new,
      entryStatus: 'waiting',
      act: (tester) async {
        await _openManaged(tester, waitlist: true);
        await _tapKey(tester, 'guest-waitlist-leave-button');
      },
    ),
    for (final (name, marker, page) in <(String, String, Widget Function())>[
      ('explore home page', 'Sign in', ExploreHomePage.new),
      ('blog page', 'Blog', BlogPage.new),
      (
        'article page',
        'How international businesses win customers online',
        () => const ArticlePage(slug: 'international-customers'),
      ),
      ('updates page', 'News & updates', UpdatesPage.new),
      ('public search page', 'Search LeadTend', PublicSearchPage.new),
      ('bookmarks page', 'Bookmarks', BookmarksPage.new),
      ('pricing page', 'Pricing', PricingPage.new),
      ('compare services page', 'Compare services', ComparePage.new),
      ('faq page', 'Help & FAQ', FaqPage.new),
      ('how it works page', 'How LeadTend works', HowItWorksPage.new),
      ('industries page', 'Industries & use cases', IndustriesPage.new),
      ('about page', 'About LeadTend', AboutPage.new),
      ('service status page', 'Service status', StatusPage.new),
      ('more page', 'Everything public', MorePage.new),
      ('services catalog page', 'Services', ServicesPage.new),
      (
        'guest service detail page',
        'Sign in to order',
        () => const ServiceDetailPage(serviceCode: 'managed-presence'),
      ),
      ('public booking page', 'Book a meeting', PublicBookingPage.new),
      ('support page', 'Support', SupportPage.new),
    ])
      pageProbe(name: name, marker: marker, page: page, act: (tester) async {}),
    (
      name: 'shell more sections sheet',
      marker: 'All sections',
      phoneOnly: true,
      open: (tester, light, scale) async {
        await _pump(tester, _shellApp(light: light, scale: scale));
        await _tapText(tester, 'More');
      },
    ),
  ];

  for (final probe in probes) {
    group('${probe.name} at large text', () {
      Future<void> openProbe(
        WidgetTester tester, {
        required bool light,
        required double scale,
        Size size = const Size(360, 800),
      }) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await probe.open(tester, light, scale);
        expect(
          find.textContaining(probe.marker),
          findsWidgets,
          reason: '${probe.name} marker "${probe.marker}" missing',
        );
      }

      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await openProbe(tester, light: light, scale: scale);
              expect(
                tester.takeException(),
                isNull,
                reason: '${probe.name} overflow at ${scale}x',
              );
            },
          );
        }
      }
      if (!probe.phoneOnly) {
        testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
          await openProbe(
            tester,
            light: false,
            scale: 2,
            size: const Size(1280, 800),
          );
          expect(tester.takeException(), isNull);
        });
      }
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await openProbe(tester, light: true, scale: 1.3);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
