import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';

/// Parsing for the public articles API
/// (`GET /api/v1/public/articles`, `.../articles/{slug}`).
/// Defensive by design: missing/odd fields stay null/empty and rows
/// without a slug or title are skipped, never invented.
abstract final class ArticleModels {
  static Article? article(JsonMap json) {
    final slug = json.str('slug');
    final title = json.str('title');
    if (slug == null || title == null) return null;
    return Article(
      title: title,
      url: json.str('url') ?? '${AppConfig.websiteUrl}/blog/$slug',
      description: json.str('excerpt') ?? json.str('description') ?? '',
      category: json.str('category'),
      publishedAt: json.date('published_at'),
      slugValue: slug,
      tags: json.stringList('tags'),
      author: json.str('author'),
      updatedAt: json.date('updated_at'),
      readingMinutesValue: json.integer('reading_minutes'),
      coverUrl: json.str('cover_url'),
      fromApi: true,
    );
  }

  /// List envelope `{items,total,limit,offset}`; a bare list or a
  /// `{data:[...]}` wrapper is tolerated so a backend shape tweak
  /// degrades to data, not a crash.
  static List<Article> articleList(Object? body) {
    final rows = switch (body) {
      final List<Object?> list => asJsonMapList(list),
      final Map<Object?, Object?> map =>
        asJsonMap(map).nestedList('items').isNotEmpty
            ? asJsonMap(map).nestedList('items')
            : asJsonMap(map).nestedList('data'),
      _ => const <JsonMap>[],
    };
    return [
      for (final row in rows)
        if (article(row) != null) article(row)!,
    ];
  }

  static ArticleDetail? detail(JsonMap json) {
    // Tolerate a `{article: {...}}` wrapper around the detail object.
    final root = json.nested('article').isNotEmpty
        ? json.nested('article')
        : json;
    final base = article(root);
    if (base == null) return null;
    return ArticleDetail(
      article: base,
      sections: [
        for (final section in root.nestedList('sections'))
          ArticleSection(
            heading: section.str('heading'),
            paragraphs: section.stringList('paragraphs'),
            bullets: section.stringList('bullets'),
          ),
      ],
      keyTakeaways: root.stringList('key_takeaways'),
      faqs: [
        for (final faq in root.nestedList('faqs'))
          if (faq.str('question') != null && faq.str('answer') != null)
            ArticleFaq(
              question: faq.str('question')!,
              answer: faq.str('answer')!,
            ),
      ],
      relatedServices: [
        for (final service in root.nestedList('related_services'))
          if (service.str('slug') != null)
            ArticleRelatedService(
              slug: service.str('slug')!,
              label: service.str('label') ?? service.str('slug')!,
            ),
      ],
      sources: [
        for (final source in root.nestedList('sources'))
          if (source.str('url') != null)
            ArticleSource(
              label: source.str('label') ?? source.str('url')!,
              url: source.str('url')!,
            ),
      ],
    );
  }
}
