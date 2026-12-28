/// Public explore bounded context: blog articles, product/app updates,
/// roadmap and live service health — all from real public sources.
/// Articles come from the server API first
/// (`GET /api/v1/public/articles`); the leadtend.tech RSS feed is a
/// fallback used only when the API call fails. Nothing here is
/// invented; empty sources render honest empty states.
library;

export 'package:leadtend_app/core/domain/bookmark.dart';

final class Article {
  const Article({
    required this.title,
    required this.url,
    required this.description,
    this.category,
    this.publishedAt,
    this.slugValue,
    this.tags = const [],
    this.author,
    this.updatedAt,
    this.readingMinutesValue,
    this.coverUrl,
    this.fromApi = false,
  });
  final String title;
  final String url;

  /// Excerpt/summary as published by the server (or the RSS feed).
  final String description;
  final String? category;
  final DateTime? publishedAt;
  final String? slugValue;
  final List<String> tags;
  final String? author;
  final DateTime? updatedAt;
  final int? readingMinutesValue;
  final String? coverUrl;

  /// True when this row came from the articles API (full in-app reader
  /// available); false for RSS-fallback rows (summary + web link).
  final bool fromApi;

  String get slug =>
      slugValue ?? Uri.tryParse(url)?.pathSegments.lastOrNull ?? url;
  int get readingMinutes {
    final server = readingMinutesValue;
    if (server != null && server > 0) return server;
    final words = description.split(RegExp(r'\s+')).length;
    return (words / 180).ceil().clamp(1, 30);
  }
}

final class ArticleSection {
  const ArticleSection({
    this.heading,
    this.paragraphs = const [],
    this.bullets = const [],
  });
  final String? heading;
  final List<String> paragraphs;
  final List<String> bullets;
}

final class ArticleFaq {
  const ArticleFaq({required this.question, required this.answer});
  final String question;
  final String answer;
}

final class ArticleRelatedService {
  const ArticleRelatedService({required this.slug, required this.label});
  final String slug;
  final String label;
}

final class ArticleSource {
  const ArticleSource({required this.label, required this.url});
  final String label;
  final String url;
}

/// Full article from `GET /api/v1/public/articles/{slug}`.
final class ArticleDetail {
  const ArticleDetail({
    required this.article,
    this.sections = const [],
    this.keyTakeaways = const [],
    this.faqs = const [],
    this.relatedServices = const [],
    this.sources = const [],
  });
  final Article article;
  final List<ArticleSection> sections;
  final List<String> keyTakeaways;
  final List<ArticleFaq> faqs;
  final List<ArticleRelatedService> relatedServices;
  final List<ArticleSource> sources;

  bool get hasBody =>
      sections.any((s) => s.paragraphs.isNotEmpty || s.bullets.isNotEmpty);
}

final class AppRelease {
  const AppRelease({
    required this.tag,
    required this.name,
    required this.url,
    required this.notes,
    this.publishedAt,
    this.prerelease = false,
  });
  final String tag;
  final String name;
  final String url;
  final String notes;
  final DateTime? publishedAt;
  final bool prerelease;
}

final class RoadmapItem {
  const RoadmapItem({
    required this.number,
    required this.title,
    required this.url,
    required this.labels,
    this.updatedAt,
  });
  final int number;
  final String title;
  final String url;
  final List<String> labels;
  final DateTime? updatedAt;
}

final class HealthProbe {
  const HealthProbe({
    required this.name,
    required this.ok,
    required this.latencyMs,
    required this.checkedAt,
    this.detail,
  });
  final String name;
  final bool ok;
  final int latencyMs;
  final DateTime checkedAt;
  final String? detail;
}
