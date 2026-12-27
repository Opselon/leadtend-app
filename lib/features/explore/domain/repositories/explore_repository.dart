import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';

abstract interface class ExploreRepository {
  /// Articles from the server API first; the RSS feed is used only
  /// when the API call itself fails (documented fallback).
  Future<Result<List<Article>>> articles();

  /// Full article body from the API. Fails honestly (404/network)
  /// when the endpoint is not deployed yet; the reader then shows
  /// the list summary plus the web link instead of invented text.
  Future<Result<ArticleDetail>> articleDetail(String slug);
  Future<Result<List<AppRelease>>> releases();
  Future<Result<List<RoadmapItem>>> roadmap();
  Future<Result<List<HealthProbe>>> health();

  Future<List<Bookmark>> bookmarks();
  Future<void> saveBookmarks(List<Bookmark> bookmarks);
  Future<List<String>> recentSearches();
  Future<void> saveRecentSearches(List<String> searches);
  Future<String?> seenWhatsNewVersion();
  Future<void> markWhatsNewSeen(String version);
}
