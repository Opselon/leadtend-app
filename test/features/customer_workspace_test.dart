import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/customer_workspace/data/models/workspace_models.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/explore/data/datasources/explore_remote_datasource.dart';
import 'package:leadtend_app/features/explore/data/models/article_models.dart';
import 'package:leadtend_app/features/explore/data/repositories/explore_repository_impl.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/support/data/models/support_chat_models.dart';

void main() {
  group('money parsing (minor units, no floating point)', () {
    test('parses major amounts', () {
      expect(parseMoneyToMinor('12'), 1200);
      expect(parseMoneyToMinor('12.5'), 1250);
      expect(parseMoneyToMinor('12.50'), 1250);
      expect(parseMoneyToMinor('1,250.75'), 125075);
      expect(parseMoneyToMinor('0.01'), 1);
      expect(parseMoneyToMinor(' 42 '), 4200);
    });
    test('rejects invalid or negative amounts', () {
      expect(parseMoneyToMinor(''), isNull);
      expect(parseMoneyToMinor('-5'), isNull);
      expect(parseMoneyToMinor('12.345'), isNull);
      expect(parseMoneyToMinor('abc'), isNull);
      expect(parseMoneyToMinor('1.2.3'), isNull);
    });
    test('minorToInput round-trips', () {
      expect(minorToInput(125075), '1250.75');
      expect(minorToInput(1200), '12.00');
      expect(minorToInput(null), '');
      expect(wireDate(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  group('business parsing', () {
    test('null business with completion and missing fields', () {
      final state = WorkspaceModels.businessState({
        'business': null,
        'completion_percent': 0,
        'missing_fields': ['business_name', 'industry'],
      });
      expect(state.business, isNull);
      expect(state.completionPercent, 0);
      expect(state.missingFields, ['business_name', 'industry']);
    });
    test('social links and locations', () {
      final state = WorkspaceModels.businessState({
        'business': {
          'business_name': 'Acme Dental',
          'industry': 'Dental',
          'social_links': {'instagram': 'https://instagram.com/acme'},
          'locations': [
            {'name': 'Main', 'city': 'Urmia'},
          ],
        },
        'completion_percent': 72,
        'missing_fields': <String>[],
      });
      expect(state.business!.businessName, 'Acme Dental');
      expect(
        state.business!.socialLinks['instagram'],
        'https://instagram.com/acme',
      );
      expect(state.business!.socialLinks['facebook'], isNull);
      expect(state.business!.locations.single.city, 'Urmia');
      final body = WorkspaceModels.businessBody(state.business!);
      expect(body['business_name'], 'Acme Dental');
      expect((body['locations']! as List).length, 1);
    });
  });

  group('accounting summary shapes (defensive parsing)', () {
    test('contract shape: summaries list per currency', () {
      final summaries = WorkspaceModels.accountingSummaries({
        'summaries': [
          {
            'currency': 'USD',
            'total_income_minor': 100000,
            'total_expense_minor': 40000,
            'net_minor': 60000,
            'by_category': [
              {
                'kind': 'income',
                'category': 'Sales',
                'total_minor': 100000,
                'count': 3,
              },
            ],
            'by_month': [
              {
                'month': '2026-12',
                'income_minor': 100000,
                'expense_minor': 40000,
                'net_minor': 60000,
              },
            ],
          },
          {'currency': 'EUR', 'net_minor': 500},
        ],
      });
      expect(summaries.length, 2);
      expect(summaries.first.netMinor, 60000);
      expect(summaries.first.byCategory.single.category, 'Sales');
      expect(summaries.first.byMonth.single.month, '2026-12');
    });
    test('single-object shape is normalized', () {
      final summaries = WorkspaceModels.accountingSummaries({
        'currency': 'USD',
        'total_income_minor': 100,
        'total_expense_minor': 40,
        'net_minor': 60,
      });
      expect(summaries.single.netMinor, 60);
    });
    test('wrapped summary shape is normalized', () {
      final summaries = WorkspaceModels.accountingSummaries({
        'summary': {'currency': 'USD', 'net_minor': 7},
      });
      expect(summaries.single.netMinor, 7);
    });
    test('empty summary stays empty (honest)', () {
      expect(WorkspaceModels.accountingSummaries({}), isEmpty);
    });
  });

  group('inventory / marketing / kpis parsing', () {
    test('low-stock flag falls back to threshold comparison', () {
      final item = WorkspaceModels.item({
        'id': '1',
        'name': 'Gloves',
        'quantity': 3,
        'low_stock_threshold': 5,
      });
      expect(item.isLowStock, isTrue);
      final serverFlag = WorkspaceModels.item({
        'id': '2',
        'name': 'Masks',
        'quantity': 100,
        'low_stock_threshold': 5,
        'is_low_stock': true,
      });
      expect(serverFlag.isLowStock, isTrue);
    });
    test('campaign null CPL/ROI stay null (rendered as —)', () {
      final campaign = WorkspaceModels.campaign({
        'id': 'c1',
        'name': 'Spring ads',
        'spent_minor': 50000,
        'leads_count': 0,
        'cpl_minor': null,
        'conversion_rate': null,
        'roi_percent': null,
      });
      expect(campaign.cplMinor, isNull);
      expect(campaign.conversionRate, isNull);
      expect(campaign.roiPercent, isNull);
    });
    test('marketing summary aliases and by_channel', () {
      final summary = WorkspaceModels.marketingSummary({
        'total_spent_minor': 90000,
        'leads_count': 30,
        'by_channel': [
          {'channel': 'google_ads', 'spent_minor': 90000, 'leads': 30},
        ],
      });
      expect(summary.totalSpentMinor, 90000);
      expect(summary.totalLeads, 30);
      expect(summary.byChannel.single.channel, 'google_ads');
    });
    test('kpis nested groups and health breakdown', () {
      final kpis = WorkspaceModels.kpis({
        'currency': 'USD',
        'revenue_minor': 200000,
        'expenses_minor': 80000,
        'profit_minor': 120000,
        'profit_margin_percent': 60.0,
        'campaigns': {'active': 2, 'roi_percent': null},
        'orders': {'total': 5, 'active': 1, 'completed': 4},
        'bookings': {'upcoming': 1, 'total': 3},
        'health_score': 74,
        'health_breakdown': [
          {
            'key': 'profile',
            'label': 'Profile',
            'points': 18,
            'max_points': 25,
            'detail': 'Add social links',
          },
        ],
      });
      expect(kpis.profitMinor, 120000);
      expect(kpis.campaignsActive, 2);
      expect(kpis.campaignsRoiPercent, isNull);
      expect(kpis.ordersCompleted, 4);
      expect(kpis.healthScore, 74);
      expect(kpis.healthBreakdown.single.label, 'Profile');
    });
    test('list rows tolerate items/data/bare shapes', () {
      expect(
        WorkspaceModels.rows({
          'items': [
            {'id': '1'},
          ],
        }).length,
        1,
      );
      expect(
        WorkspaceModels.rows({
          'data': [
            {'id': '1'},
          ],
        }).length,
        1,
      );
      expect(
        WorkspaceModels.rows([
          {'id': '1'},
        ]).length,
        1,
      );
      expect(WorkspaceModels.rows({'items': <Object?>[]}), isEmpty);
    });
  });

  group('articles API parsing', () {
    test('list envelope', () {
      final articles = ArticleModels.articleList({
        'items': [
          {
            'slug': 'local-seo',
            'title': 'Local SEO',
            'excerpt': 'Guide',
            'category': 'SEO',
            'tags': ['seo'],
            'author': 'LeadTend Team',
            'reading_minutes': 6,
            'published_at': '2026-12-20T00:00:00Z',
          },
          {'title': 'No slug is skipped'},
        ],
        'total': 2,
        'limit': 100,
        'offset': 0,
      });
      expect(articles.single.slug, 'local-seo');
      expect(articles.single.fromApi, isTrue);
      expect(articles.single.readingMinutes, 6);
    });
    test('detail sections/faq/related/sources', () {
      final detail = ArticleModels.detail({
        'slug': 'local-seo',
        'title': 'Local SEO',
        'excerpt': 'Guide',
        'sections': [
          {
            'heading': 'Start',
            'paragraphs': ['First.'],
            'bullets': ['One'],
          },
        ],
        'key_takeaways': ['Do this'],
        'faqs': [
          {'question': 'Why?', 'answer': 'Because.'},
        ],
        'related_services': [
          {'slug': 'seo', 'label': 'SEO service'},
        ],
        'sources': [
          {'label': 'Google', 'url': 'https://example.com'},
        ],
      });
      expect(detail!.hasBody, isTrue);
      expect(detail.sections.single.bullets, ['One']);
      expect(detail.faqs.single.question, 'Why?');
      expect(detail.relatedServices.single.label, 'SEO service');
    });
  });

  group('articles API-first with RSS fallback only on failure', () {
    Article apiArticle() => const Article(
      title: 'From API',
      url: 'https://leadtend.tech/blog/a',
      description: 'api',
      fromApi: true,
    );
    Article rssArticle() => const Article(
      title: 'From RSS',
      url: 'https://leadtend.tech/blog/b',
      description: 'rss',
    );

    test('API success wins, RSS untouched', () async {
      final fake = _FakeExploreSource(
        api: Ok([apiArticle()]),
        rss: Ok([rssArticle()]),
      );
      final result = await ExploreRepositoryImpl(fake).articles();
      expect(result.valueOrNull!.single.title, 'From API');
      expect(fake.rssCalls, 0);
    });
    test('API empty list is truth, no fallback', () async {
      final fake = _FakeExploreSource(
        api: const Ok([]),
        rss: Ok([rssArticle()]),
      );
      final result = await ExploreRepositoryImpl(fake).articles();
      expect(result.valueOrNull, isEmpty);
      expect(fake.rssCalls, 0);
    });
    test('API 404 falls back to RSS', () async {
      final fake = _FakeExploreSource(
        api: const Err(NotFoundFailure('not deployed')),
        rss: Ok([rssArticle()]),
      );
      final result = await ExploreRepositoryImpl(fake).articles();
      expect(result.valueOrNull!.single.title, 'From RSS');
      expect(fake.rssCalls, 1);
    });
  });

  group('support chat parsing', () {
    test('conversation and message rows', () {
      final conversation = SupportChatModels.conversation({
        'id': '9',
        'subject': 'Billing question',
        'status': 'open',
        'unread_count': 2,
        'last_message_preview': 'Hello',
      });
      expect(conversation.unreadCount, 2);
      final message = SupportChatModels.message({
        'id': 'm1',
        'sender_role': 'staff',
        'body': 'Hi there',
      });
      expect(message.fromStaff, isTrue);
      expect(message.fromCustomer, isFalse);
    });
  });

  group('permission gating for navigation', () {
    test('customer sees My Business + support chat, not staff inbox', () {
      final paths = destinationsFor(
        const Capabilities(
          roleKey: 'customer',
          roleName: 'Customer',
          permissions: [],
        ),
      ).map((d) => d.path).toList();
      expect(paths, contains('/my-business'));
      expect(paths, contains('/support/chat'));
      expect(paths, isNot(contains('/support/inbox')));
    });
    test('staff inbox only with support.chat.view', () {
      final withPerm = destinationsFor(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.supportChatView, scope: 'all'),
          ],
        ),
      ).map((d) => d.path).toList();
      expect(withPerm, contains('/support/inbox'));
      final without = destinationsFor(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [],
        ),
      ).map((d) => d.path).toList();
      expect(without, isNot(contains('/support/inbox')));
      expect(without, isNot(contains('/my-business')));
    });
    test('signed-out visitors get no workspace destinations', () {
      final paths = destinationsFor(
        const Capabilities.none(),
        signedIn: false,
      ).map((d) => d.path).toList();
      expect(paths, isNot(contains('/my-business')));
      expect(paths, isNot(contains('/support/chat')));
    });
  });
}

final class _FakeExploreSource extends ExploreRemoteDataSource {
  _FakeExploreSource({required this.api, required this.rss})
    : super(ApiClient(cookieStore: SecureCookieStore()));
  final Result<List<Article>> api;
  final Result<List<Article>> rss;
  int rssCalls = 0;

  @override
  Future<Result<List<Article>>> articlesFromApi() async => api;

  @override
  Future<Result<List<Article>>> articlesFromRss() async {
    rssCalls++;
    return rss;
  }
}
