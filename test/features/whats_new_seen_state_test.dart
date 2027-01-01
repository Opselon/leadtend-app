// What's-new seen state: the stored seen version must be read back
// and shown (updates page chip/button, home updates strip), not just
// written. Depends on ExploreRepository's device-local seen version,
// AppConfig.appVersion, and the explore presentation pages.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/explore/domain/repositories/explore_repository.dart';
import 'package:leadtend_app/features/explore/presentation/controllers/explore_controller.dart';
import 'package:leadtend_app/features/explore/presentation/pages/content_pages.dart';
import 'package:material_ui/material_ui.dart';

final class _FakeExplore implements ExploreRepository {
  _FakeExplore(this.seenVersion);

  String? seenVersion;
  bool failReads = false;
  final marked = <String>[];

  @override
  Future<Result<List<Article>>> articles() async => const Ok([]);
  @override
  Future<Result<ArticleDetail>> articleDetail(String slug) async =>
      const Err(NotFoundFailure('not used'));
  @override
  Future<Result<List<AppRelease>>> releases() async => const Ok([]);
  @override
  Future<Result<List<RoadmapItem>>> roadmap() async => const Ok([]);
  @override
  Future<Result<List<HealthProbe>>> health() async => const Ok([]);
  @override
  Future<List<String>> recentSearches() async => const [];
  @override
  Future<void> saveRecentSearches(List<String> searches) async {}
  @override
  Future<String?> seenWhatsNewVersion() async {
    if (failReads) throw StateError('storage unavailable');
    return seenVersion;
  }

  @override
  Future<void> markWhatsNewSeen(String version) async {
    marked.add(version);
    seenVersion = version;
  }
}

Widget _app(_FakeExplore explore) => ProviderScope(
  retry: noProviderRetry,
  overrides: [exploreRepositoryProvider.overrideWithValue(explore)],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: const Scaffold(body: UpdatesPage()),
  ),
);

void main() {
  testWidgets('unseen version shows New chip and Mark as seen', (tester) async {
    final explore = _FakeExplore(null);
    await tester.pumpWidget(_app(explore));
    await tester.pumpAndSettle();

    expect(find.text('New'), findsOneWidget);
    expect(find.text('Mark as seen'), findsOneWidget);
    expect(find.text('Seen'), findsNothing);
  });

  testWidgets('older seen version still counts as unseen', (tester) async {
    final explore = _FakeExplore('0.0.1');
    await tester.pumpWidget(_app(explore));
    await tester.pumpAndSettle();

    expect(find.text('New'), findsOneWidget);
    expect(find.text('Mark as seen'), findsOneWidget);
  });

  testWidgets('marking as seen flips chip and hides the button', (
    tester,
  ) async {
    final explore = _FakeExplore(null);
    await tester.pumpWidget(_app(explore));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mark as seen'));
    await tester.pumpAndSettle();

    expect(explore.marked, [AppConfig.appVersion]);
    expect(find.text('Seen'), findsOneWidget);
    expect(find.text('Mark as seen'), findsNothing);
    expect(find.text('New'), findsNothing);
  });

  testWidgets('failed refresh after a seen read does not claim New', (
    tester,
  ) async {
    final explore = _FakeExplore(AppConfig.appVersion);
    final container = ProviderContainer(
      retry: noProviderRetry,
      overrides: [exploreRepositoryProvider.overrideWithValue(explore)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: LtTheme.dark(),
          home: const Scaffold(body: UpdatesPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Seen'), findsOneWidget);

    explore.failReads = true;
    container.invalidate(whatsNewSeenVersionProvider);
    await tester.pumpAndSettle();

    // Neither new nor seen is claimed after the failed read.
    expect(find.text('New'), findsNothing);
    expect(find.text('Seen'), findsNothing);
    expect(find.text('Installed'), findsOneWidget);
  });

  testWidgets('already-seen version shows Seen and no button', (tester) async {
    final explore = _FakeExplore(AppConfig.appVersion);
    await tester.pumpWidget(_app(explore));
    await tester.pumpAndSettle();

    expect(find.text('Seen'), findsOneWidget);
    expect(find.text('Mark as seen'), findsNothing);
    expect(find.text('New'), findsNothing);
  });
}
