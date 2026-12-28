/// Shared public bookmark language: services and articles saved on
/// this device. Lives in core/domain so services, explore and the
/// customer dashboard can all bookmark without feature cycles.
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
