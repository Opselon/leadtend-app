// Public explore screens (blog, updates, more) with fake repositories.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/bookmarks/bookmarks.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/explore/domain/repositories/explore_repository.dart';
import 'package:leadtend_app/features/explore/presentation/pages/content_pages.dart';
import 'package:leadtend_app/features/explore/presentation/pages/discover_pages.dart';
import 'package:leadtend_app/features/explore/presentation/pages/explore_home_page.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/repositories/services_repository.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _FakeExplore implements ExploreRepository {
  @override
  Future<Result<List<Article>>> articles() async => Ok([
    Article(
      title: 'A Practical Website Checklist for Local Businesses',
      url: 'https://leadtend.tech/articles/checklist',
      description: 'What a local business website needs.',
      category: 'Websites',
      publishedAt: DateTime.utc(2026, 12, 26),
    ),
  ]);
  @override
  Future<Result<ArticleDetail>> articleDetail(String slug) async =>
      const Err(NotFoundFailure('No article detail in fake.'));
  @override
  Future<Result<List<AppRelease>>> releases() async => const Ok([]);
  @override
  Future<Result<List<RoadmapItem>>> roadmap() async => const Ok([
    RoadmapItem(
      number: 4,
      title: 'Native Google sign-in',
      url: 'https://github.com/Opselon/leadtend-app/issues/4',
      labels: ['enhancement'],
    ),
  ]);
  @override
  Future<Result<List<HealthProbe>>> health() async => Ok([
    HealthProbe(
      name: 'Services & pricing API',
      ok: true,
      latencyMs: 42,
      checkedAt: DateTime.utc(2026, 12, 27),
      detail: 'HTTP 200',
    ),
  ]);

  @override
  Future<List<String>> recentSearches() async => const [];
  @override
  Future<void> saveRecentSearches(List<String> searches) async {}
  @override
  Future<String?> seenWhatsNewVersion() async => null;
  @override
  Future<void> markWhatsNewSeen(String version) async {}
}

final class _FakeServices implements ServicesRepository {
  @override
  Future<Result<Cached<Page<ServiceOffering>>>> catalog({
    int limit = 200,
    int offset = 0,
  }) async => Ok(
    Cached.fresh(
      const Page(
        items: [
          ServiceOffering(
            JsonRecord({
              'service_code': 'website-design-development',
              'service_name': 'Website Design & Development',
              'service_group': 'presence',
              'price_label': 'From \$590',
              'billing_period': 'one_time',
              'effective_price_usd': 590,
            }),
          ),
        ],
        total: 1,
        limit: 200,
        offset: 0,
      ),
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
  Future<Result<SupportChannels>> channels() async =>
      const Ok(SupportChannels(<String, Object?>{}));
  @override
  Future<Result<ContactSubmissionReceipt>> submitContact(
    ContactMessage message,
  ) async => const Err(ValidationFailure('not used'));
  @override
  Future<Result<({String version, List<LegalDocumentSummary> documents})>>
  legalDocuments() async =>
      const Ok((version: '1', documents: <LegalDocumentSummary>[]));
  @override
  Future<Result<LegalDocument>> legalDocument(String key) async =>
      const Err(NotFoundFailure('not used'));
}

final class _MemoryBookmarkStore implements BookmarkStore {
  _MemoryBookmarkStore(this.items);
  List<Bookmark> items;
  @override
  Future<List<Bookmark>> load() async => items;
  @override
  Future<void> save(List<Bookmark> bookmarks) async => items = bookmarks;
}

Widget _app(
  Widget home, {
  _FakeExplore? explore,
  BookmarkStore? bookmarkStore,
}) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: home),
      ),
      GoRoute(
        path: '/blog/:slug',
        builder: (_, _) => const Scaffold(body: Text('article')),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      exploreRepositoryProvider.overrideWithValue(explore ?? _FakeExplore()),
      supportRepositoryProvider.overrideWithValue(_FakeSupport()),
      bookmarkStoreProvider.overrideWithValue(
        bookmarkStore ?? _MemoryBookmarkStore(const []),
      ),
      servicesRepositoryProvider.overrideWithValue(_FakeServices()),
    ],
    child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
  );
}

void main() {
  testWidgets('explore home shows hero, services and blog without login', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const ExploreHomePage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Digital services'), findsWidgets);
    // Below-fold sections are lazy slivers now (benchmark): scroll
    // to build them instead of expecting an eager build.
    await tester.scrollUntilVisible(
      find.text('Featured services'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Featured services'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Latest from the blog'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Latest from the blog'), findsOneWidget);
  });

  testWidgets('blog lists real-shaped articles with category filter', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const BlogPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Website Checklist'), findsOneWidget);
    expect(find.text('Websites'), findsWidgets);
  });

  testWidgets('updates shows whats-new, honest releases and roadmap', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const UpdatesPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining("What's new"), findsOneWidget);
    // Empty states inside the page are scrollable too, so the
    // page scrollable must be named explicitly.
    await tester.scrollUntilVisible(
      find.text('Latest news'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Latest news'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Roadmap'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.scrollUntilVisible(
      find.text('Native Google sign-in'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Native Google sign-in'), findsOneWidget);
  });

  testWidgets('more hub lists public sections', (tester) async {
    await tester.pumpWidget(_app(const MorePage()));
    await tester.pumpAndSettle();
    expect(find.text('Blog'), findsOneWidget);
    expect(find.text('Pricing'), findsOneWidget);
    expect(find.text('Service status'), findsOneWidget);
  });

  testWidgets('status page shows live-check result', (tester) async {
    await tester.pumpWidget(_app(const StatusPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('responding'), findsOneWidget);
    expect(find.text('42 ms'), findsOneWidget);
  });

  testWidgets('search: suggested label and honest no-results state', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const PublicSearchPage()));
    await tester.pumpAndSettle();
    expect(find.text('Suggested searches'), findsOneWidget);
    expect(find.text('Popular right now'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzzznope');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('No results for'), findsOneWidget);
    expect(find.text('Browse services'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Suggested searches'), findsOneWidget);
  });

  testWidgets('search: matching query shows count and service hit', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const PublicSearchPage()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'website');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('result'), findsWidgets);
    expect(find.text('Website Design & Development'), findsOneWidget);
  });

  testWidgets('bookmarks: kind filters and confirmed clear-all', (
    tester,
  ) async {
    final store = _MemoryBookmarkStore(const [
      Bookmark(
        kind: 'service',
        id: 'website-design-development',
        title: 'Website Design & Development',
        route: '/services/website-design-development',
        subtitle: 'From \$590',
      ),
      Bookmark(
        kind: 'article',
        id: 'checklist',
        title: 'A Practical Website Checklist',
        route: '/blog/checklist',
      ),
    ]);
    await tester.pumpWidget(_app(const BookmarksPage(), bookmarkStore: store));
    await tester.pumpAndSettle();
    expect(find.text('All (2)'), findsOneWidget);
    await tester.tap(find.text('Articles (1)'));
    await tester.pumpAndSettle();
    expect(find.text('A Practical Website Checklist'), findsOneWidget);
    expect(find.text('Website Design & Development'), findsNothing);
    await tester.tap(find.byTooltip('Remove all bookmarks'));
    await tester.pumpAndSettle();
    expect(find.text('Remove all bookmarks?'), findsOneWidget);
    await tester.tap(find.text('Remove all'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing saved yet'), findsOneWidget);
    expect(store.items, isEmpty);
  });

  testWidgets('pricing: search filters and empty state clears', (tester) async {
    await tester.pumpWidget(_app(const PricingPage()));
    await tester.pumpAndSettle();
    expect(find.text('Website Design & Development'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzzznope');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('No matching services'), findsOneWidget);
    await tester.tap(find.text('Clear search & filters'));
    await tester.pumpAndSettle();
    expect(find.text('Website Design & Development'), findsOneWidget);
  });

  testWidgets('compare: same service both sides is called out', (tester) async {
    await tester.pumpWidget(_app(const ComparePage()));
    await tester.pumpAndSettle();
    // One-service catalog: both pickers land on the same service.
    expect(find.text('Same service on both sides'), findsOneWidget);
    expect(find.text('Swap sides'), findsOneWidget);
    expect(find.text('Share comparison'), findsOneWidget);
  });

  testWidgets('compare: renders at phone width without layout error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const ComparePage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Swap sides'), findsOneWidget);
  });

  testWidgets('about: official socials and conversion links', (tester) async {
    await tester.pumpWidget(_app(const AboutPage()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('LeadTend on social media'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('@leadtendtech'), findsOneWidget);
    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('Facebook'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Explore services'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Explore services'), findsOneWidget);
  });
}
