// Public explore screens (blog, updates, more) with fake repositories.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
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

Widget _app(Widget home) {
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
      exploreRepositoryProvider.overrideWithValue(_FakeExplore()),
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
    // Below-fold sections are lazy slivers now (benchmark wave): scroll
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
    expect(find.text('Latest news'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Roadmap'), 300);
    await tester.scrollUntilVisible(find.text('Native Google sign-in'), 300);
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
}
