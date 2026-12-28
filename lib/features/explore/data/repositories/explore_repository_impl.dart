import 'dart:convert';

import 'package:leadtend_app/core/bookmarks/bookmarks.dart';
import 'package:leadtend_app/core/domain/bookmark.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/explore/data/datasources/explore_remote_datasource.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/explore/domain/repositories/explore_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class ExploreRepositoryImpl implements ExploreRepository {
  ExploreRepositoryImpl(this._remote);
  final ExploreRemoteDataSource _remote;

  static const _searchesKey = 'explore.recentSearches.v1';
  static const _whatsNewKey = 'explore.whatsNewSeenVersion';

  /// API first; RSS only when the API call fails (e.g. the endpoint
  /// is not deployed yet and answers 404). An API success — even an
  /// empty list — is the truth and never falls back.
  @override
  Future<Result<List<Article>>> articles() async {
    final api = await _remote.articlesFromApi();
    if (api.isOk) return api;
    return _remote.articlesFromRss();
  }

  @override
  Future<Result<ArticleDetail>> articleDetail(String slug) =>
      _remote.articleDetail(slug);

  @override
  Future<Result<List<AppRelease>>> releases() => _remote.releases();

  @override
  Future<Result<List<RoadmapItem>>> roadmap() => _remote.roadmap();

  @override
  Future<Result<List<HealthProbe>>> health() => _remote.health();

  // Bookmarks live in core/bookmarks (shared with services/customer
  // surfaces); this port delegates to the same device-local store.
  @override
  Future<List<Bookmark>> bookmarks() =>
      const SharedPreferencesBookmarkStore().load();

  @override
  Future<void> saveBookmarks(List<Bookmark> bookmarks) =>
      const SharedPreferencesBookmarkStore().save(bookmarks);

  @override
  Future<List<String>> recentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_searchesKey) ?? const [];
  }

  @override
  Future<void> saveRecentSearches(List<String> searches) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_searchesKey, searches.take(8).toList());
  }

  @override
  Future<String?> seenWhatsNewVersion() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_whatsNewKey);
  }

  @override
  Future<void> markWhatsNewSeen(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_whatsNewKey, version);
  }
}
