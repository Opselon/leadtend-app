import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';

final articlesProvider = FutureProvider.autoDispose<List<Article>>((ref) async {
  final result = await ref.watch(exploreRepositoryProvider).articles();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

final releasesProvider = FutureProvider.autoDispose<List<AppRelease>>((
  ref,
) async {
  final result = await ref.watch(exploreRepositoryProvider).releases();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

final roadmapProvider = FutureProvider.autoDispose<List<RoadmapItem>>((
  ref,
) async {
  final result = await ref.watch(exploreRepositoryProvider).roadmap();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

final healthProvider = FutureProvider.autoDispose<List<HealthProbe>>((
  ref,
) async {
  final result = await ref.watch(exploreRepositoryProvider).health();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Local bookmarks (services + articles). Works signed-out; never synced.
final bookmarksProvider =
    StateNotifierProvider<BookmarksController, List<Bookmark>>(
      BookmarksController.new,
    );

final class BookmarksController extends StateNotifier<List<Bookmark>> {
  BookmarksController(this._ref) : super(const []) {
    unawaited(_load());
  }
  final Ref _ref;

  Future<void> _load() async {
    state = await _ref.read(exploreRepositoryProvider).bookmarks();
  }

  bool contains(String key) => state.any((b) => b.key == key);

  Future<void> toggle(Bookmark bookmark) async {
    state = contains(bookmark.key)
        ? state.where((b) => b.key != bookmark.key).toList()
        : [bookmark, ...state];
    await _ref.read(exploreRepositoryProvider).saveBookmarks(state);
  }
}

final recentSearchesProvider =
    StateNotifierProvider<RecentSearchesController, List<String>>(
      RecentSearchesController.new,
    );

final class RecentSearchesController extends StateNotifier<List<String>> {
  RecentSearchesController(this._ref) : super(const []) {
    unawaited(_load());
  }
  final Ref _ref;

  Future<void> _load() async {
    state = await _ref.read(exploreRepositoryProvider).recentSearches();
  }

  Future<void> record(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return;
    state = [
      trimmed,
      ...state.where((s) => s.toLowerCase() != trimmed.toLowerCase()),
    ].take(8).toList();
    await _ref.read(exploreRepositoryProvider).saveRecentSearches(state);
  }

  Future<void> clear() async {
    state = const [];
    await _ref.read(exploreRepositoryProvider).saveRecentSearches(state);
  }
}
