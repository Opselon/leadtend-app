// Master wave: growth hub (contact triage 5 + saved segments 7 +
// sender profiles 4 = 16 backend operations). Payload-contract tests
// capture the exact method/path/body the real repository emits
// (verified OpenAPI schemas + backend rbac_guard keys); widget tests
// prove tabs/actions render and fetch only with their permission and
// sender profiles never claim a connected platform account.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_growth/data/datasources/growth_remote_datasource.dart';
import 'package:leadtend_app/features/crm_growth/data/repositories/growth_repository_impl.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/domain/repositories/growth_repository.dart';
import 'package:leadtend_app/features/crm_growth/domain/usecases/growth_usecases.dart';
import 'package:leadtend_app/features/crm_growth/presentation/pages/growth_detail_pages.dart';
import 'package:leadtend_app/features/crm_growth/presentation/pages/growth_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

GrowthRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return GrowthRepositoryImpl(
    GrowthRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _submissionJson = <String, Object?>{
  'id': 's1',
  'name': 'Ada Lovelace',
  'email': 'ada@example.test',
  'company': 'Analytical Engines',
  'message': 'We need a website.',
  'service_interest': 'website-upgrade-seo-audit',
  'source_page': '/contact',
  'status': 'new',
  'consent_given_at': '2026-12-27T00:00:00Z',
  'read_at': null,
  'archived_at': null,
  'converted_at': null,
  'converted_lead_id': null,
  'converted_workspace_id': null,
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

const _segmentJson = <String, Object?>{
  'id': 'g1',
  'workspace_id': 'w1',
  'name': 'Berlin no-website',
  'definition': <String, Object?>{
    'search': null,
    'category': 'Dental',
    'city': 'Berlin',
    'country_code': 'DE',
    'status': 'new',
    'segment': 'no_website',
    'has_channel': 'whatsapp',
    'min_rating': 4.0,
    'min_review_count': 10,
    'assigned_to': null,
    'tag_ids': <String>[],
  },
  'created_by': 'u1',
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

const _senderJson = <String, Object?>{
  'id': 'p1',
  'workspace_id': 'w1',
  'channel': 'whatsapp',
  'display_name': 'LeadTend',
  'handle_or_address': '+49 30 000',
  'profile_url': null,
  'signature': 'Team LeadTend',
  'is_default': true,
  'is_active': true,
  'created_by': 'u1',
  'created_at': '2026-12-27T00:00:00Z',
  'updated_at': '2026-12-27T00:00:00Z',
};

void main() {
  group('payload contract (16 operations)', () {
    test('triage list/get/read/archive/convert', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_submissionJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final repo = _repo(adapter);
      final page = await repo.submissions(status: 'new', search: 'ada');
      expect(page.valueOrNull!.items.single.name, 'Ada Lovelace');
      expect(page.valueOrNull!.items.single.isNew, isTrue);
      expect(adapter.calls.last.$1, 'GET');
      expect(adapter.calls.last.$2, contains('/api/v1/contact-submissions'));
      expect(adapter.calls.last.$2, contains('status=new'));
      expect(adapter.calls.last.$2, contains('search=ada'));

      adapter.responseBody = _submissionJson;
      await repo.submission('s1');
      expect(adapter.calls.last, (
        'GET',
        'https://api.example.test/api/v1/contact-submissions/s1',
        null,
      ));
      await repo.markSubmissionRead('s1');
      expect(adapter.calls.last.$1, 'POST');
      expect(adapter.calls.last.$2, endsWith('/s1/read'));
      await repo.archiveSubmission('s1');
      expect(adapter.calls.last.$2, endsWith('/s1/archive'));

      adapter.responseBody = {
        'submission': {..._submissionJson, 'converted_lead_id': 'l1'},
        'lead': {'id': 'l1', 'business_name': 'Analytical Engines'},
      };
      final converted = await repo.convertSubmission(
        's1',
        const ConvertDraft(businessName: '  Analytical Engines  ', city: ''),
      );
      expect(adapter.calls.last.$2, endsWith('/s1/convert'));
      // Empty fields omitted so backend defaults apply.
      expect(adapter.calls.last.$3, {'business_name': 'Analytical Engines'});
      expect(converted.valueOrNull!.leadId, 'l1');
      expect(converted.valueOrNull!.submission.isConverted, isTrue);
    });

    test('segments list/get/create/patch/delete/execute/apply', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_segmentJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final repo = _repo(adapter);
      final page = await repo.segments();
      expect(page.valueOrNull!.items.single.definition.city, 'Berlin');
      expect(adapter.calls.last.$2, contains('/api/v1/saved-segments'));

      adapter.responseBody = _segmentJson;
      await repo.segment('g1');
      expect(adapter.calls.last.$2, endsWith('/saved-segments/g1'));

      const draft = SegmentDraft(
        name: ' Berlin ',
        definition: SegmentDefinition(city: 'Berlin', countryCode: 'de'),
      );
      await repo.createSegment(draft);
      expect(adapter.calls.last.$1, 'POST');
      final body = adapter.calls.last.$3! as Map;
      expect(body['name'], 'Berlin');
      expect((body['definition'] as Map)['country_code'], 'DE');
      expect((body['definition'] as Map)['city'], 'Berlin');

      await repo.updateSegment('g1', draft);
      expect(adapter.calls.last.$1, 'PATCH');
      expect(adapter.calls.last.$2, endsWith('/saved-segments/g1'));

      adapter.responseBody = const <String, Object?>{};
      await repo.deleteSegment('g1');
      expect(adapter.calls.last.$1, 'DELETE');

      adapter.responseBody = {
        'segment_id': 'g1',
        'items': [
          {
            'id': 'l1',
            'business_name': 'Dental One',
            'category': 'Dental',
            'city': 'Berlin',
            'country_code': 'DE',
            'status': 'new',
            'segment': 'no_website',
            'rating': 4.5,
            'review_count': 21,
          },
        ],
        'total': 51,
        'limit': 50,
        'offset': 0,
      };
      final executed = await repo.executeSegment('g1');
      expect(adapter.calls.last.$2, contains('/g1/execute'));
      expect(adapter.calls.last.$2, contains('limit=50'));
      expect(executed.valueOrNull!.items.single.businessName, 'Dental One');
      expect(executed.valueOrNull!.hasMore, isTrue);

      await repo.applySegment('g1', offset: 50);
      expect(adapter.calls.last.$2, endsWith('/g1/apply'));
      expect(adapter.calls.last.$3, {'limit': 50, 'offset': 50});
    });

    test('sender profiles list/create/patch/delete', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_senderJson],
        };
      final repo = _repo(adapter);
      final items = await repo.senderProfiles(channel: 'whatsapp');
      expect(items.valueOrNull!.single.isDefault, isTrue);
      expect(adapter.calls.last.$2, contains('channel=whatsapp'));

      adapter.responseBody = _senderJson;
      await repo.createSenderProfile(
        const SenderProfileDraft(
          channel: 'email',
          displayName: 'LeadTend',
          handleOrAddress: 'hello@example.test',
          isDefault: true,
          isActive: true,
        ),
      );
      expect(adapter.calls.last.$1, 'POST');
      expect(adapter.calls.last.$3, {
        'channel': 'email',
        'display_name': 'LeadTend',
        'handle_or_address': 'hello@example.test',
        'profile_url': null,
        'signature': null,
        'is_default': true,
        'is_active': true,
      });

      await repo.updateSenderProfile(
        'p1',
        const SenderProfileDraft(
          channel: 'whatsapp',
          displayName: 'LeadTend',
          handleOrAddress: '+49 30 000',
        ),
      );
      expect(adapter.calls.last.$1, 'PATCH');
      expect(adapter.calls.last.$2, endsWith('/sender-profiles/p1'));

      adapter.responseBody = const <String, Object?>{};
      await repo.deleteSenderProfile('p1');
      expect(adapter.calls.last.$1, 'DELETE');
    });

    test('403 envelope surfaces as ForbiddenFailure, never empty', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 403
        ..responseBody = {
          'error': {'code': 'forbidden', 'message': 'Platform workspace only.'},
        };
      final result = await _repo(adapter).submissions();
      expect(result.failureOrNull, isA<ForbiddenFailure>());
      expect(result.failureOrNull!.message, 'Platform workspace only.');
    });
  });

  group('validation', () {
    test('segment draft guards mirror backend enums/ranges', () {
      expect(
        validateSegmentDraft(
          const SegmentDraft(name: ' ', definition: SegmentDefinition()),
        ),
        isNotNull,
      );
      expect(
        validateSegmentDraft(
          const SegmentDraft(
            name: 'x',
            definition: SegmentDefinition(minRating: 6),
          ),
        ),
        contains('0 and 5'),
      );
      expect(
        validateSegmentDraft(
          const SegmentDraft(
            name: 'x',
            definition: SegmentDefinition(status: 'bogus'),
          ),
        ),
        isNotNull,
      );
      expect(
        validateSegmentDraft(
          const SegmentDraft(
            name: 'x',
            definition: SegmentDefinition(city: 'Berlin'),
          ),
        ),
        isNull,
      );
    });

    test('sender profile guards: channel, email, URL', () {
      expect(
        validateSenderProfileDraft(
          const SenderProfileDraft(
            channel: 'telegram',
            displayName: 'x',
            handleOrAddress: '@x',
          ),
        ),
        isNotNull,
      );
      expect(
        validateSenderProfileDraft(
          const SenderProfileDraft(
            channel: 'email',
            displayName: 'x',
            handleOrAddress: 'not-an-email',
          ),
        ),
        contains('email'),
      );
      expect(
        validateSenderProfileDraft(
          const SenderProfileDraft(
            channel: 'instagram',
            displayName: 'x',
            handleOrAddress: '@x',
            profileUrl: 'ftp://x',
          ),
        ),
        contains('https'),
      );
    });

    test('filter labels only include set fields', () {
      expect(segmentFilterLabels(const SegmentDefinition(city: 'Berlin')), [
        'City: Berlin',
      ]);
      expect(segmentFilterLabels(const SegmentDefinition()), isEmpty);
    });
  });

  group('permissions + navigation', () {
    Capabilities caps(List<String> keys) => Capabilities(
      roleKey: 'staff',
      roleName: 'Staff',
      permissions: [
        for (final k in keys) GrantedPermission(key: k, scope: 'all'),
      ],
    );

    test('growth destination only with a growth view permission', () {
      expect(
        destinationsFor(caps(const [])).map((d) => d.path),
        isNot(contains('/crm/growth')),
      );
      expect(
        destinationsFor(caps(const [Perm.segmentsView])).map((d) => d.path),
        contains('/crm/growth'),
      );
      expect(caps(const [Perm.senderProfilesView]).hasGrowthAccess, isTrue);
      expect(caps(const [Perm.senderProfilesView]).hasCrmAccess, isTrue);
    });
  });

  group('widgets', () {
    Widget harness({
      required GrowthRepository repository,
      required List<String> permissions,
      Widget child = const GrowthPage(),
    }) {
      final router = GoRouter(
        initialLocation: '/crm/growth',
        routes: [
          GoRoute(
            path: '/crm/growth',
            builder: (_, _) => Scaffold(body: child),
          ),
          GoRoute(
            path: '/crm/growth/submissions/:id',
            builder: (_, state) => Scaffold(
              body: SubmissionDetailPage(
                submissionId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: '/crm/growth/segments/:id',
            builder: (_, state) => Scaffold(
              body: SegmentDetailPage(
                segmentId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: '/crm/leads/:id',
            builder: (_, _) => const Scaffold(body: Text('Lead detail')),
          ),
        ],
      );
      return ProviderScope(
        retry: noProviderRetry,
        overrides: [
          growthRepositoryProvider.overrideWithValue(repository),
          capabilitiesProvider.overrideWithValue(
            Capabilities(
              roleKey: 'staff',
              roleName: 'Staff',
              permissions: [
                for (final k in permissions)
                  GrantedPermission(key: k, scope: 'all'),
              ],
            ),
          ),
        ],
        child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
      );
    }

    testWidgets('no permission: honest no-access, nothing fetched', (
      tester,
    ) async {
      final repo = _FakeGrowthRepository();
      await tester.pumpWidget(harness(repository: repo, permissions: const []));
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('inbox empty state + status filters', (tester) async {
      final repo = _FakeGrowthRepository();
      await tester.pumpWidget(
        harness(
          repository: repo,
          permissions: const [Perm.contactSubmissionsView],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No submissions'), findsOneWidget);
      expect(find.text('New'), findsOneWidget);
      expect(repo.calls, contains('submissions'));
    });

    testWidgets('sender tab states identity-only, never connected', (
      tester,
    ) async {
      final repo = _FakeGrowthRepository();
      await tester.pumpWidget(
        harness(repository: repo, permissions: const [Perm.senderProfilesView]),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('do not connect'), findsOneWidget);
      expect(find.text('No sender profiles'), findsOneWidget);
      // No manage permission -> no create action.
      expect(find.text('New profile'), findsNothing);
    });

    testWidgets('segment preview executes and lists real matches', (
      tester,
    ) async {
      final repo = _FakeGrowthRepository();
      await tester.pumpWidget(
        harness(
          repository: repo,
          permissions: const [
            Perm.segmentsView,
            Perm.segmentsExecute,
            Perm.leadsView,
          ],
          child: const SegmentDetailPage(segmentId: 'g1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Berlin no-website'), findsOneWidget);
      await tester.tap(find.text('Preview matching leads'));
      await tester.pumpAndSettle();
      expect(find.text('Dental One'), findsOneWidget);
      expect(find.text('1 matching leads'), findsOneWidget);
      expect(repo.calls, contains('execute:g1'));
    });

    testWidgets('segment preview without execute permission is honest', (
      tester,
    ) async {
      final repo = _FakeGrowthRepository();
      await tester.pumpWidget(
        harness(
          repository: repo,
          permissions: const [Perm.segmentsView],
          child: const SegmentDetailPage(segmentId: 'g1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('execute permission'), findsOneWidget);
      expect(find.text('Preview matching leads'), findsNothing);
      expect(repo.calls, isNot(contains('execute:g1')));
    });
  });
}

final class _FakeGrowthRepository implements GrowthRepository {
  final List<String> calls = [];

  @override
  Future<Result<Page<ContactSubmission>>> submissions({
    String? status,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('submissions');
    return const Ok(Page(items: [], total: 0, limit: 50, offset: 0));
  }

  @override
  Future<Result<Page<SavedSegment>>> segments({
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('segments');
    return const Ok(Page(items: [], total: 0, limit: 50, offset: 0));
  }

  @override
  Future<Result<SavedSegment>> segment(String id) async {
    calls.add('segment:$id');
    return const Ok(
      SavedSegment(
        id: 'g1',
        name: 'Berlin no-website',
        definition: SegmentDefinition(city: 'Berlin', segment: 'no_website'),
      ),
    );
  }

  @override
  Future<Result<Page<SegmentLead>>> executeSegment(
    String id, {
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('execute:$id');
    return const Ok(
      Page(
        items: [
          SegmentLead(
            id: 'l1',
            businessName: 'Dental One',
            city: 'Berlin',
            status: 'new',
          ),
        ],
        total: 1,
        limit: 50,
        offset: 0,
      ),
    );
  }

  @override
  Future<Result<List<SenderProfile>>> senderProfiles({String? channel}) async {
    calls.add('senderProfiles');
    return const Ok([]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
