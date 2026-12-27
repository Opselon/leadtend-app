import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';

abstract interface class ExploreRepository {
  Future<Result<List<Article>>> articles();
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
