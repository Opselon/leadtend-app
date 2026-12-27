import 'dart:convert';

import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/explore/data/models/article_models.dart';
import 'package:leadtend_app/features/explore/data/models/rss_parser.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';

/// Real public sources only:
/// - Blog: the server articles API first
///   (`GET /api/v1/public/articles`); the live RSS feed published by
///   leadtend.tech is the fallback when the API call fails.
/// - App updates / roadmap: the public GitHub API of this open-source
///   repository (no token, no secrets).
/// - Health: timed live checks of public LeadTend endpoints.
// Not `final`: tests subclass it to fake the two article sources and
// prove the API-first / RSS-fallback order without network.
class ExploreRemoteDataSource {
  ExploreRemoteDataSource(this._client);
  final ApiClient _client;

  static const _repo = 'Opselon/leadtend-app';

  Future<Result<List<Article>>> articlesFromApi() async {
    final result = await _client.getRaw(
      '/api/v1/public/articles',
      query: const {'limit': 100, 'offset': 0},
    );
    return result.fold((body) => Ok(ArticleModels.articleList(body)), Err.new);
  }

  Future<Result<List<Article>>> articlesFromRss() async {
    final result = await _client.getText('${AppConfig.websiteUrl}/rss.xml');
    return result.fold((xml) => Ok(RssParser.parseArticles(xml)), Err.new);
  }

  Future<Result<ArticleDetail>> articleDetail(String slug) async {
    final result = await _client.getMap(
      '/api/v1/public/articles/${Uri.encodeComponent(slug)}',
    );
    return result.fold((json) {
      final detail = ArticleModels.detail(json);
      if (detail == null) {
        return const Err(NotFoundFailure('This article could not be found.'));
      }
      return Ok(detail);
    }, Err.new);
  }

  Future<Result<List<AppRelease>>> releases() async {
    final result = await _client.getText(
      'https://api.github.com/repos/$_repo/releases?per_page=20',
    );
    return result.fold((body) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is! List) return const Ok(<AppRelease>[]);
        return Ok([
          for (final item in decoded.whereType<Map<String, Object?>>())
            AppRelease(
              tag: item['tag_name'] as String? ?? '',
              name:
                  item['name'] as String? ?? item['tag_name'] as String? ?? '',
              url: item['html_url'] as String? ?? AppConfig.repositoryUrl,
              notes: item['body'] as String? ?? '',
              publishedAt: DateTime.tryParse(
                item['published_at'] as String? ?? '',
              ),
              prerelease: item['prerelease'] == true,
            ),
        ]);
      } on Object {
        return const Err(UnknownFailure('Could not read the releases feed.'));
      }
    }, Err.new);
  }

  Future<Result<List<RoadmapItem>>> roadmap() async {
    final result = await _client.getText(
      'https://api.github.com/repos/$_repo/issues?state=open&per_page=50',
    );
    return result.fold((body) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is! List) return const Ok(<RoadmapItem>[]);
        return Ok([
          for (final item in decoded.whereType<Map<String, Object?>>())
            // Pull requests appear in the issues API; roadmap = issues.
            if (item['pull_request'] == null)
              RoadmapItem(
                number: item['number'] as int? ?? 0,
                title: item['title'] as String? ?? '',
                url: item['html_url'] as String? ?? AppConfig.repositoryUrl,
                labels: [
                  for (final label
                      in (item['labels'] as List? ?? const [])
                          .whereType<Map<String, Object?>>())
                    if (label['name'] is String) label['name']! as String,
                ],
                updatedAt: DateTime.tryParse(
                  item['updated_at'] as String? ?? '',
                ),
              ),
        ]);
      } on Object {
        return const Err(UnknownFailure('Could not read the roadmap.'));
      }
    }, Err.new);
  }

  Future<Result<List<HealthProbe>>> health() async {
    const checks = <(String, String)>[
      ('Services & pricing API', '/api/v1/public/pricing?limit=1&offset=0'),
      ('Support channels', '/api/v1/public/support/channels'),
      ('Legal documents', '/api/v1/public/legal/documents'),
      ('Booking availability', '/api/v1/public/booking/availability'),
      ('Sign-in providers', '/api/v1/auth/providers'),
    ];
    final probes = <HealthProbe>[];
    for (final (name, path) in checks) {
      final result = await _client.probe(path);
      probes.add(
        HealthProbe(
          name: name,
          ok: result.ok,
          latencyMs: result.latencyMs,
          checkedAt: DateTime.now(),
          detail: result.status == null
              ? 'No response'
              : 'HTTP ${result.status}',
        ),
      );
    }
    return Ok(probes);
  }
}
