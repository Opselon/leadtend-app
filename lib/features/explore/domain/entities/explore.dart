/// Public explore bounded context: blog articles, product/app updates,
/// roadmap and live service health — all from real public sources
/// (leadtend.tech RSS, GitHub public API, live endpoint checks).
/// Nothing here is invented; empty sources render honest empty states.
final class Article {
  const Article({
    required this.title,
    required this.url,
    required this.description,
    this.category,
    this.publishedAt,
  });
  final String title;
  final String url;
  final String description;
  final String? category;
  final DateTime? publishedAt;

  String get slug => Uri.tryParse(url)?.pathSegments.lastOrNull ?? url;
  int get readingMinutes {
    final words = description.split(RegExp(r'\s+')).length;
    return (words / 180).ceil().clamp(1, 30);
  }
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

/// A locally saved bookmark (service or article). Local only by design;
/// it works signed-out and is never sent to the server.
final class Bookmark {
  const Bookmark({
    required this.kind,
    required this.id,
    required this.title,
    required this.route,
    this.subtitle,
  });

  /// service | article
  final String kind;
  final String id;
  final String title;
  final String route;
  final String? subtitle;

  String get key => '$kind:$id';

  Map<String, Object?> toJson() => {
        'kind': kind,
        'id': id,
        'title': title,
        'route': route,
        'subtitle': subtitle,
      };

  static Bookmark? fromJson(Map<String, Object?> json) {
    final kind = json['kind'];
    final id = json['id'];
    final title = json['title'];
    final route = json['route'];
    if (kind is! String || id is! String || title is! String) return null;
    if (route is! String) return null;
    final subtitle = json['subtitle'];
    return Bookmark(
      kind: kind,
      id: id,
      title: title,
      route: route,
      subtitle: subtitle is String ? subtitle : null,
    );
  }
}
