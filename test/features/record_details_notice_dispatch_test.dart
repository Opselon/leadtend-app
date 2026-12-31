// Record details + billing-notice dispatch: payload-contract
// tests capture the exact method/path/body the real
// repositories emit for GET /content/articles/{id},
// GET /content/rss/feeds/{id}, GET /proposal-drafts/{id} and
// POST /payments/checkout/notices/dispatch (no body); widget
// tests prove no view key = zero detail fetch, fresh detail
// dialogs (never just the list row), refusals verbatim,
// view-only cannot dispatch, step-up prompts and retries
// once, and dispatch outcome counts including the honest
// not_configured state. Fixtures are labelled test data only.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/content_business/data/content_business_datasource.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/content_admin_page.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_subresource_sections.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/payments_admin_tab.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.path, options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

Capabilities _caps(List<String> permissions) => Capabilities(
  roleKey: 'staff',
  roleName: 'staff',
  permissions: [
    for (final key in permissions) GrantedPermission(key: key, scope: 'all'),
  ],
);

final class _ContentRepo extends Fake implements ContentBusinessRepository {
  int articleCalls = 0;
  int feedCalls = 0;
  Failure? articleFailure;

  @override
  Future<Result<JsonMap>> articles({
    String? q,
    String? status,
    String? moderationStatus,
  }) async => const Ok({
    'items': [
      {
        'id': 'article-1',
        'title': 'Fixture article',
        'category': 'Guides',
        'status': 'draft',
        'moderation_status': 'pending',
        'source': 'manual',
        'view_count': 3,
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> article(String id) async {
    articleCalls++;
    if (articleFailure != null) return Err(articleFailure!);
    return const Ok({
      'id': 'article-1',
      'title': 'Fixture article',
      'status': 'draft',
      'moderation_status': 'pending',
      'body': 'Fresh body only in the detail record',
      'excerpt': 'Fresh excerpt',
      'seo_title': 'Fresh SEO title',
      'tags': ['crm', 'leads'],
      'featured': true,
      'scheduled_at': '2027-01-02T09:00:00Z',
    });
  }

  @override
  Future<Result<JsonMap>> rssFeeds() async => const Ok({
    'items': [
      {
        'id': 'feed-1',
        'name': 'Fixture feed',
        'health_status': 'healthy',
        'article_count': 7,
        'consecutive_failures': 0,
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> rssFeed(String id) async {
    feedCalls++;
    return const Ok({
      'id': 'feed-1',
      'name': 'Fixture feed',
      'url': 'https://example.test/feed.xml',
      'health_status': 'healthy',
      'consecutive_failures': 2,
      'last_polled_at': '2026-12-31T10:00:00Z',
      'next_poll_at': '2026-12-31T11:00:00Z',
      'etag': 'fixture-etag',
    });
  }

  @override
  Future<Result<JsonMap>> contentStats() async => const Ok({});
}

ProposalDraft _draft({String title = 'Fixture proposal'}) => ProposalDraft(
  JsonRecord({
    'id': 'draft-1',
    'lead_id': 'lead-1',
    'title': title,
    'status': 'pending_approval',
    'version': 2,
    'pricing_note': 'Fixture pricing note',
    'model': 'fixture-model',
    'prompt_version': 'proposal-v3',
    'based_on': 'lead analysis fixture',
    'content': {
      'executive_summary': 'Fresh summary',
      'observed_needs': ['No website'],
      'services': [
        {
          'slug': 'website',
          'title': 'Website build',
          'pricing_text': 'From 490 USD',
          'evidence': 'No site found',
        },
      ],
      'unknowns': ['Budget unknown'],
      'evidence_citations': [
        {'label': 'Fixture citation'},
      ],
    },
    'created_at': '2026-12-31T10:00:00Z',
  }),
);

final class _LeadsRepo extends Fake implements LeadsRepository {
  int proposalListCalls = 0;
  int proposalDetailCalls = 0;

  @override
  Future<Result<List<ProposalDraft>>> proposals(String id) async {
    proposalListCalls++;
    return Ok([_draft()]);
  }

  @override
  Future<Result<ProposalDraft>> proposalDraft(String proposalId) async {
    proposalDetailCalls++;
    return Ok(_draft(title: 'Fresh fixture proposal'));
  }
}

final class _ProfileRepo extends Fake implements ProfileRepository {
  int stepUpCalls = 0;

  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    stepUpCalls++;
    return const Ok(null);
  }
}

Widget _contentHarness(_ContentRepo repo, List<String> permissions) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      contentBusinessRepositoryProvider.overrideWithValue(repo),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(_caps(permissions)),
    ],
    child: const MaterialApp(home: Scaffold(body: ContentAdminPage())),
  );
}

Widget _paymentsHarness(
  FakeOperationsRepository repo,
  _ProfileRepo profile,
  List<String> permissions,
) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(repo),
      profileRepositoryProvider.overrideWithValue(profile),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(_caps(permissions)),
    ],
    child: const MaterialApp(home: Scaffold(body: PaymentsAdminTab())),
  );
}

Future<void> _openCheckout(WidgetTester tester) async {
  await tester.tap(find.text('Checkout'));
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('article detail GET hits the single-record path', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'id': 'article-9',
          'title': 'Fixture',
          'body': 'Body',
          'seo_title': 'SEO',
        };
      final detail = (await ContentBusinessDataSource(
        _api(adapter),
      ).article('article-9')).valueOrNull!;
      expect(detail['body'], 'Body');
      expect(adapter.calls.single, (
        'GET',
        '/api/v1/content/articles/article-9',
        null,
      ));
    });

    test('rss feed detail GET hits the single-record path', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {'id': 'feed-9', 'health_status': 'failing'};
      final detail = (await ContentBusinessDataSource(
        _api(adapter),
      ).rssFeed('feed-9')).valueOrNull!;
      expect(detail['health_status'], 'failing');
      expect(adapter.calls.single, (
        'GET',
        '/api/v1/content/rss/feeds/feed-9',
        null,
      ));
    });

    test('proposal draft GET parses model/prompt/basis', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'id': 'draft-9',
          'title': 'Fixture',
          'model': 'fixture-model',
          'prompt_version': 'proposal-v3',
          'based_on': ['analysis', 'pricing'],
          'content': {
            'unknowns': ['Budget'],
          },
        };
      final repo = LeadsRepositoryImpl(LeadsRemoteDataSource(_api(adapter)));
      final draft = (await repo.proposalDraft('draft-9')).valueOrNull!;
      expect(draft.model, 'fixture-model');
      expect(draft.promptVersion, 'proposal-v3');
      expect(draft.basedOn, 'analysis, pricing');
      expect(draft.unknowns, ['Budget']);
      expect(adapter.calls.single, (
        'GET',
        '/api/v1/proposal-drafts/draft-9',
        null,
      ));
    });

    test('billing-notice dispatch POST sends no body', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'claimed': 4,
          'sent': 2,
          'failed': 1,
          'not_configured': 1,
          'dead': 0,
        };
      final repo = OperationsRepositoryImpl(
        OperationsRemoteDataSource(_api(adapter)),
      );
      final outcome = (await repo.dispatchBillingNotices()).valueOrNull!;
      expect(outcome.claimed, 4);
      expect(outcome.sent, 2);
      expect(outcome.notConfigured, 1);
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        '/api/v1/payments/checkout/notices/dispatch',
      );
      expect(adapter.calls.single.$3, isNull);
    });
  });

  group('content record details', () {
    testWidgets('tapping article and feed fetches fresh detail', (
      tester,
    ) async {
      final repo = _ContentRepo();
      await tester.pumpWidget(
        _contentHarness(repo, const [
          Perm.contentArticlesView,
          Perm.contentRssView,
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture article'));
      await tester.pumpAndSettle();
      expect(repo.articleCalls, 1);
      expect(
        find.textContaining('Fresh body only in the detail record'),
        findsOneWidget,
      );
      expect(find.textContaining('Fresh SEO title'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Fixture feed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture feed'));
      await tester.pumpAndSettle();
      expect(repo.feedCalls, 1);
      expect(find.textContaining('fixture-etag'), findsOneWidget);
      expect(find.textContaining('2026-12-31T11:00:00Z'), findsOneWidget);
    });

    testWidgets('no view keys: rows fetch no detail, feeds hidden', (
      tester,
    ) async {
      final repo = _ContentRepo();
      await tester.pumpWidget(
        _contentHarness(repo, const [Perm.contentArticlesManage]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fixture feed'), findsNothing);
      await tester.tap(find.text('Fixture article'));
      await tester.pumpAndSettle();
      expect(repo.articleCalls, 0);
      expect(repo.feedCalls, 0);
    });

    testWidgets('article detail refusal shows verbatim', (tester) async {
      final repo = _ContentRepo()
        ..articleFailure = const NotFoundFailure(
          'article not found in this workspace',
        );
      await tester.pumpWidget(
        _contentHarness(repo, const [Perm.contentArticlesView]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture article'));
      await tester.pumpAndSettle();
      expect(find.text('article not found in this workspace'), findsOneWidget);
    });
  });

  group('proposal draft detail', () {
    Widget harness(_LeadsRepo repo, List<String> permissions) {
      return ProviderScope(
        retry: noProviderRetry,
        overrides: [
          leadsRepositoryProvider.overrideWithValue(repo),
          sessionProvider.overrideWithValue(null),
          capabilitiesProvider.overrideWithValue(_caps(permissions)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LeadSubresourceSections(
                leadId: 'lead-1',
                capabilities: _caps(permissions),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('Refresh draft fetches and shows the fresh record', (
      tester,
    ) async {
      final repo = _LeadsRepo();
      await tester.pumpWidget(harness(repo, const [Perm.proposalsView]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture proposal'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Refresh draft'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refresh draft'));
      await tester.pumpAndSettle();
      expect(repo.proposalDetailCalls, 1);
      expect(find.text('Fresh fixture proposal'), findsOneWidget);
      expect(find.textContaining('proposal-v3'), findsOneWidget);
      expect(find.textContaining('Budget unknown'), findsWidgets);
    });

    testWidgets('no proposals.view: section and fetches absent', (
      tester,
    ) async {
      final repo = _LeadsRepo();
      await tester.pumpWidget(harness(repo, const []));
      await tester.pumpAndSettle();
      expect(find.text('Proposals'), findsNothing);
      expect(repo.proposalListCalls, 0);
      expect(repo.proposalDetailCalls, 0);
    });
  });

  group('billing-notice dispatch', () {
    testWidgets('view-only cannot dispatch', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _paymentsHarness(repo, _ProfileRepo(), const [Perm.paymentsView]),
      );
      await tester.pumpAndSettle();
      await _openCheckout(tester);
      await tester.ensureVisible(find.text('Billing notices'));
      await tester.pumpAndSettle();
      expect(find.text('Dispatch notices'), findsNothing);
      expect(find.textContaining('payments.manage'), findsWidgets);
      expect(repo.billingNoticeDispatchCalls, 0);
    });

    testWidgets('manage dispatches after confirm, counts verbatim', (
      tester,
    ) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _paymentsHarness(repo, _ProfileRepo(), const [
          Perm.paymentsView,
          Perm.paymentsManage,
        ]),
      );
      await tester.pumpAndSettle();
      await _openCheckout(tester);
      await tester.ensureVisible(find.text('Dispatch notices'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dispatch notices'));
      await tester.pumpAndSettle();
      expect(repo.billingNoticeDispatchCalls, 0);
      expect(find.textContaining('durable'), findsWidgets);
      expect(find.textContaining('not_configured'), findsWidgets);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Dispatch notices').last,
      );
      await tester.pumpAndSettle();
      expect(repo.billingNoticeDispatchCalls, 1);
      expect(
        find.textContaining(
          'claimed 3, sent 1, failed 1, not_configured 1, dead 0',
        ),
        findsWidgets,
      );
      expect(find.textContaining('stay queued'), findsWidgets);
    });

    testWidgets('step-up prompts and retries exactly once', (tester) async {
      final repo = FakeOperationsRepository()..billingNoticeStepUpOnce = true;
      final profile = _ProfileRepo();
      await tester.pumpWidget(
        _paymentsHarness(repo, profile, const [
          Perm.paymentsView,
          Perm.paymentsManage,
        ]),
      );
      await tester.pumpAndSettle();
      await _openCheckout(tester);
      await tester.ensureVisible(find.text('Dispatch notices'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dispatch notices'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Dispatch notices').last,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('stepup-password')),
        'fixture-password',
      );
      await tester.tap(find.byKey(const Key('stepup-confirm')));
      await tester.pumpAndSettle();
      expect(profile.stepUpCalls, 1);
      expect(repo.billingNoticeDispatchCalls, 2);
      expect(find.textContaining('not_configured 1'), findsWidgets);
    });

    testWidgets('dispatch refusal shows verbatim in dialog', (tester) async {
      final repo = FakeOperationsRepository()
        ..billingNoticeDispatchFailure = const ForbiddenFailure(
          'platform admin required for billing notices',
        );
      await tester.pumpWidget(
        _paymentsHarness(repo, _ProfileRepo(), const [
          Perm.paymentsView,
          Perm.paymentsManage,
        ]),
      );
      await tester.pumpAndSettle();
      await _openCheckout(tester);
      await tester.ensureVisible(find.text('Dispatch notices'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dispatch notices'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Dispatch notices').last,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('platform admin required for billing notices'),
        findsOneWidget,
      );
      expect(find.text('Dispatch billing notices'), findsOneWidget);
    });
  });
}
