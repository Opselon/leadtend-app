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

/// Full article body from the API. Errors (404 before the backend
/// deploy, network) surface as AsyncError; the reader falls back to
/// the list summary instead of crashing or inventing body text.
final articleDetailProvider = FutureProvider.autoDispose
    .family<ArticleDetail, String>((ref, slug) async {
      final result = await ref
          .watch(exploreRepositoryProvider)
          .articleDetail(slug);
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

final recentSearchesProvider =
    NotifierProvider<RecentSearchesController, List<String>>(
      RecentSearchesController.new,
    );

final class RecentSearchesController extends Notifier<List<String>> {
  @override
  List<String> build() {
    unawaited(_load());
    return const [];
  }

  Future<void> _load() async {
    final loaded = await ref.read(exploreRepositoryProvider).recentSearches();
    if (!ref.mounted) return;
    state = loaded;
  }

  Future<void> record(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return;
    state = [
      trimmed,
      ...state.where((s) => s.toLowerCase() != trimmed.toLowerCase()),
    ].take(8).toList();
    await ref.read(exploreRepositoryProvider).saveRecentSearches(state);
  }

  Future<void> clear() async {
    state = const [];
    await ref.read(exploreRepositoryProvider).saveRecentSearches(state);
  }
}

/// Device-local version whose What's New notes the user marked as
/// seen (null when never marked). Read by the updates page and the
/// home updates strip so the seen state is shown, not just stored.
final whatsNewSeenVersionProvider = FutureProvider.autoDispose<String?>(
  (ref) => ref.watch(exploreRepositoryProvider).seenWhatsNewVersion(),
);
