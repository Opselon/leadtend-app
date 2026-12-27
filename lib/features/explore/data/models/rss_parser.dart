import 'package:leadtend_app/features/explore/domain/entities/explore.dart';

/// Minimal, tolerant RSS 2.0 parser for the real LeadTend articles feed
/// (https://leadtend.tech/rss.xml). Unknown/missing fields never crash;
/// items without a title or link are skipped, never invented.
abstract final class RssParser {
  static List<Article> parseArticles(String xml) {
    final articles = <Article>[];
    for (final match in RegExp(
      r'<item>(.*?)</item>',
      dotAll: true,
    ).allMatches(xml)) {
      final item = match.group(1) ?? '';
      final title = _tag(item, 'title');
      final link = _tag(item, 'link');
      if (title == null || title.isEmpty || link == null || link.isEmpty) {
        continue;
      }
      articles.add(
        Article(
          title: title,
          url: link,
          description: _tag(item, 'description') ?? '',
          category: _tag(item, 'category'),
          publishedAt: _parseDate(_tag(item, 'pubDate')),
        ),
      );
    }
    articles.sort(
      (a, b) => (b.publishedAt ?? DateTime(1970)).compareTo(
        a.publishedAt ?? DateTime(1970),
      ),
    );
    return articles;
  }

  static String? _tag(String xml, String name) {
    final match = RegExp(
      '<$name>(?:<!\\[CDATA\\[)?(.*?)(?:\\]\\]>)?</$name>',
      dotAll: true,
    ).firstMatch(xml);
    final raw = match?.group(1)?.trim();
    if (raw == null || raw.isEmpty) return null;
    return _unescape(raw);
  }

  static String _unescape(String value) => value
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');

  static DateTime? _parseDate(String? value) {
    if (value == null) return null;
    // RFC 822: Sat, 26 Dec 2026 00:00:00 GMT
    final match = RegExp(
      r'(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\s+(\d{4})'
      r'(?:\s+(\d{2}):(\d{2}):(\d{2}))?',
    ).firstMatch(value);
    if (match == null) return DateTime.tryParse(value);
    const months = {
      'Jan': 1,
      'Feb': 2,
      'Mar': 3,
      'Apr': 4,
      'May': 5,
      'Jun': 6,
      'Jul': 7,
      'Aug': 8,
      'Sep': 9,
      'Oct': 10,
      'Nov': 11,
      'Dec': 12,
    };
    return DateTime.utc(
      int.parse(match.group(3)!),
      months[match.group(2)]!,
      int.parse(match.group(1)!),
      int.tryParse(match.group(4) ?? '') ?? 0,
      int.tryParse(match.group(5) ?? '') ?? 0,
      int.tryParse(match.group(6) ?? '') ?? 0,
    );
  }
}
