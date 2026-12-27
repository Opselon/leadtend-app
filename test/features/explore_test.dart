import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/features/explore/data/models/rss_parser.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';

void main() {
  group('RssParser (real leadtend.tech feed shape)', () {
    const feed = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel>
<title>LeadTend Articles</title>
<item>
<title>A Practical Website Checklist for Local Businesses</title>
<link>https://leadtend.tech/articles/local-business-website-checklist</link>
<description>What a local business website needs &amp; more.</description>
<category>Websites</category>
<pubDate>Sat, 26 Dec 2026 00:00:00 GMT</pubDate>
</item>
<item>
<title>CRM Follow-Up</title>
<link>https://leadtend.tech/articles/crm-lead-follow-up-process</link>
<description>Pipeline &lt;basics&gt;.</description>
<category>CRM</category>
<pubDate>Sun, 27 Dec 2026 00:00:00 GMT</pubDate>
</item>
<item><title>Broken item without link</title></item>
</channel></rss>''';

    test('parses articles, unescapes, sorts newest first, skips broken', () {
      final articles = RssParser.parseArticles(feed);
      expect(articles, hasLength(2));
      expect(articles.first.slug, 'crm-lead-follow-up-process');
      expect(articles.first.description, 'Pipeline <basics>.');
      expect(articles.last.description, contains('& more'));
      expect(articles.last.category, 'Websites');
      expect(articles.last.publishedAt, DateTime.utc(2026, 12, 26));
    });

    test('empty/garbage feed yields honest empty list', () {
      expect(RssParser.parseArticles(''), isEmpty);
      expect(RssParser.parseArticles('<html>nope</html>'), isEmpty);
    });
  });

  group('Bookmark', () {
    test('round-trips through JSON and rejects malformed entries', () {
      const bookmark = Bookmark(
        kind: 'article',
        id: 'x',
        title: 'Title',
        route: '/blog/x',
        subtitle: 'CRM',
      );
      final restored = Bookmark.fromJson(bookmark.toJson());
      expect(restored?.key, 'article:x');
      expect(restored?.subtitle, 'CRM');
      expect(Bookmark.fromJson({'kind': 'article'}), isNull);
    });
  });
}
