// Wave 77: duplicate-review queue — payload contracts for
// reviews/scan/dismiss/merge plus widget gating (view-only sees
// no decisions, manage-only never opens/fetches), confirmation
// dialogs, step-up retry once, verbatim refusals, stale refresh.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/pages/leads_page.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/duplicate_review_queue.dart';
import 'package:material_ui/material_ui.dart';

const _reviewId = '99999999-9999-9999-9999-999999999999';
const _leadA = '11111111-1111-1111-1111-111111111111';
const _leadB = '22222222-2222-2222-2222-222222222222';

const _reviewJson = <String, Object?>{
  'id': _reviewId,
  'score': 90,
  'match_reasons': ['same_domain', 'same_phone'],
  'status': 'pending',
  'kept_lead_id': null,
  'merged_lead_id': null,
  'decided_by': null,
  'decided_at': null,
  'decision_note': null,
  'first_seen_at': '2026-12-30T00:00:00Z',
  'last_seen_at': '2026-12-31T00:00:00Z',
  'seen_count': 2,
  'lead_a': {
    'id': _leadA,
    'business_name': 'Alpha Bakery',
    'city': 'Berlin',
    'country_code': 'DE',
    'category': 'Bakery',
    'phone': '+49 30 111',
    'website_url': 'https://alpha.example',
    'status': 'new',
    'deleted_at': null,
  },
  'lead_b': {
    'id': _leadB,
    'business_name': 'Alpha Bakery GmbH',
    'city': 'Berlin',
    'country_code': 'DE',
    'category': null,
    'phone': '+49 30 111',
    'website_url': 'https://alpha.example',
    'status': 'contacted',
    'deleted_at': null,
  },
};

const _qualityJson = <String, Object?>{
  'pending': 1,
  'merged': 0,
  'dismissed': 0,
  'decided': 0,
  'precision': null,
  'basis': 'precision = merged / (merged + dismissed)',
};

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

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(baseUrl: 'https://leadtend.tech', validateStatus: (_) => true),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(dio: dio, cookieStore: SecureCookieStore());
}

final class _FakeLeads extends Fake implements LeadsRepository {
  int reviewCalls = 0;
  int scanCalls = 0;
  int dismissCalls = 0;
  int mergeCalls = 0;
  int stepUpCalls = 0;
  String? dismissedNote;
  String? mergeKeepId;
  Failure? reviewFailure;
  Failure? mergeFailure;
  bool mergeNeedsStepUpFirst = false;
  bool queueEmptyAfterDecision = false;
  bool _decided = false;

  @override
  Future<Result<DuplicateReviewQueue>> duplicateReviews({
    String? status,
    int limit = 100,
  }) async {
    reviewCalls++;
    final failure = reviewFailure;
    if (failure != null) return Err(failure);
    return Ok(
      DuplicateReviewQueue({
        'items': (_decided && queueEmptyAfterDecision)
            ? const <Object?>[]
            : [_reviewJson],
        'quality': _qualityJson,
      }),
    );
  }

  @override
  Future<Result<DuplicateScanResult>> scanDuplicates() async {
    scanCalls++;
    return const Ok(
      DuplicateScanResult({
        'scan': {
          'leads_scanned': 120,
          'leads_total': 120,
          'truncated': false,
          'candidates_found': 1,
          'new_pairs': 1,
          'refreshed_pairs': 0,
          'already_decided_pairs': 0,
          'basis': 'same domain (+50)',
        },
        'items': [_reviewJson],
        'quality': _qualityJson,
      }),
    );
  }

  @override
  Future<Result<DuplicateDecisionResult>> dismissDuplicate(
    String reviewId, {
    String? note,
  }) async {
    dismissCalls++;
    dismissedNote = note;
    _decided = true;
    return const Ok(
      DuplicateDecisionResult({'item': _reviewJson, 'quality': _qualityJson}),
    );
  }

  @override
  Future<Result<DuplicateDecisionResult>> mergeDuplicate(
    String reviewId, {
    required String keepLeadId,
  }) async {
    mergeCalls++;
    mergeKeepId = keepLeadId;
    if (mergeNeedsStepUpFirst && mergeCalls == 1) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    final failure = mergeFailure;
    if (failure != null) return Err(failure);
    _decided = true;
    return const Ok(
      DuplicateDecisionResult({
        'item': _reviewJson,
        'kept_lead_id': _leadA,
        'merged_lead_id': _leadB,
        'moved': {'activities': 2, 'tasks': 1},
        'quality': _qualityJson,
      }),
    );
  }

  Future<Result<void>> stepUp({String? password, String? code}) async {
    stepUpCalls++;
    return const Ok(null);
  }
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'staff',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _queueHarness(_FakeLeads repo, {required bool canManage}) => MaterialApp(
  theme: LtTheme.dark(),
  home: Scaffold(
    body: SingleChildScrollView(
      child: DuplicateReviewQueueSection(
        repository: repo,
        canManage: canManage,
        stepUp: repo.stepUp,
      ),
    ),
  ),
);

void main() {
  group('payload contracts', () {
    LeadsRepositoryImpl repo(_CaptureAdapter adapter) =>
        LeadsRepositoryImpl(LeadsRemoteDataSource(_api(adapter)));

    test('reviews GET with status+limit, envelope parsed', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'items': [_reviewJson],
            'quality': _qualityJson,
          },
        };
      final result = await repo(adapter)
          .duplicateReviews(status: 'pending', limit: 50);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/duplicates/reviews'
        '?limit=50&status=pending',
      );
      final queue = result.valueOrNull!;
      expect(queue.items.single.leadA.businessName, 'Alpha Bakery');
      expect(queue.items.single.isPending, isTrue);
      expect(queue.quality.precision, isNull);
    });

    test('scan POST no body, counters parsed', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'scan': {
              'leads_scanned': 2000,
              'leads_total': 2500,
              'truncated': true,
              'candidates_found': 3,
              'new_pairs': 2,
              'refreshed_pairs': 1,
              'already_decided_pairs': 4,
            },
            'items': [_reviewJson],
            'quality': _qualityJson,
          },
        };
      final result = await repo(adapter).scanDuplicates();
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/duplicates/scan',
      );
      expect(result.valueOrNull!.truncated, isTrue);
      expect(result.valueOrNull!.alreadyDecidedPairs, 4);
    });

    test('dismiss POST note body; blank note omitted', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {'item': _reviewJson, 'quality': _qualityJson},
        };
      await repo(adapter).dismissDuplicate(_reviewId, note: '  different  ');
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/duplicates/$_reviewId/dismiss',
      );
      expect(adapter.calls.single.$3, {'note': 'different'});
      await repo(adapter).dismissDuplicate(_reviewId, note: '   ');
      expect(adapter.calls.last.$3, <String, Object?>{});
    });

    test('merge POST keep_lead_id body, moved parsed', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'data': {
            'item': _reviewJson,
            'kept_lead_id': _leadA,
            'merged_lead_id': _leadB,
            'moved': {'activities': 2},
            'quality': _qualityJson,
          },
        };
      final result = await repo(adapter)
          .mergeDuplicate(_reviewId, keepLeadId: _leadA);
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/duplicates/$_reviewId/merge',
      );
      expect(adapter.calls.single.$3, {'keep_lead_id': _leadA});
      expect(result.valueOrNull!.moved['activities'], 2);
    });
  });

  group('widget gating and flows', () {
    testWidgets('view-only: queue loads, no scan/decision buttons', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(860, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(_queueHarness(repo, canManage: false));
      await tester.pumpAndSettle();
      expect(repo.reviewCalls, 1);
      expect(find.textContaining('Alpha Bakery'), findsWidgets);
      expect(find.textContaining('precision unknown'), findsOneWidget);
      expect(find.byKey(const Key('duplicate-review-scan')), findsNothing);
      expect(
        find.byKey(const Key('duplicate-review-merge-$_reviewId')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('duplicate-review-dismiss-$_reviewId')),
        findsNothing,
      );
    });

    testWidgets('manage-only on leads page: no button, zero fetch', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            leadsRepositoryProvider.overrideWithValue(repo),
            capabilitiesProvider.overrideWithValue(
              _caps([Perm.leadsDuplicatesManage]),
            ),
          ],
          child: MaterialApp(
            theme: LtTheme.dark(),
            home: const Scaffold(body: LeadsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('leads-duplicates-button')), findsNothing);
      expect(repo.reviewCalls, 0);
      expect(repo.scanCalls, 0);
    });

    testWidgets('scan refreshes queue after server confirmation', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(860, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(_queueHarness(repo, canManage: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('duplicate-review-scan')));
      await tester.pumpAndSettle();
      expect(repo.scanCalls, 1);
      expect(repo.reviewCalls, 2);
      expect(find.textContaining('Last scan: 120 of 120'), findsOneWidget);
    });

    testWidgets('dismiss requires confirmation, sends note, reloads', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(860, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads()..queueEmptyAfterDecision = true;
      await tester.pumpWidget(_queueHarness(repo, canManage: true));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('duplicate-review-dismiss-$_reviewId')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dismiss as not duplicates?'), findsOneWidget);
      expect(repo.dismissCalls, 0);
      await tester.enterText(
        find.byKey(const Key('duplicate-dismiss-note')),
        'Different branches',
      );
      await tester.tap(find.byKey(const Key('duplicate-dismiss-confirm')));
      await tester.pumpAndSettle();
      expect(repo.dismissCalls, 1);
      expect(repo.dismissedNote, 'Different branches');
      expect(repo.reviewCalls, 2);
      expect(find.textContaining('No pending duplicate pairs'), findsOneWidget);
    });

    testWidgets('merge: survivor choice, step-up retry once, reload', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(860, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads()
        ..mergeNeedsStepUpFirst = true
        ..queueEmptyAfterDecision = true;
      await tester.pumpWidget(_queueHarness(repo, canManage: true));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('duplicate-review-merge-$_reviewId')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Merge duplicate leads?'), findsOneWidget);
      // Confirm disabled until a survivor is chosen.
      final confirm = tester.widget<FilledButton>(
        find.byKey(const Key('duplicate-merge-confirm')),
      );
      expect(confirm.onPressed, isNull);
      await tester.tap(find.byKey(const Key('duplicate-merge-keep-a')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Survivor: Alpha Bakery'), findsOneWidget);
      await tester.tap(find.byKey(const Key('duplicate-merge-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('duplicate-stepup-password')),
        'proof',
      );
      await tester.tap(find.byKey(const Key('duplicate-stepup-confirm')));
      await tester.pumpAndSettle();
      expect(repo.stepUpCalls, 1);
      expect(repo.mergeCalls, 2);
      expect(repo.mergeKeepId, _leadA);
      expect(repo.reviewCalls, 2);
    });

    testWidgets('merge refusal verbatim and queue reloads', (tester) async {
      tester.view.physicalSize = const Size(860, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads()
        ..mergeFailure = const ValidationFailure(
          'duplicate pair already decided (dismissed)',
        );
      await tester.pumpWidget(_queueHarness(repo, canManage: true));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('duplicate-review-merge-$_reviewId')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('duplicate-merge-keep-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('duplicate-merge-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.text('duplicate pair already decided (dismissed)'),
        findsOneWidget,
      );
      expect(repo.reviewCalls, 2);
    });

    testWidgets('failed refresh marks stale and disables decisions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(860, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeLeads();
      await tester.pumpWidget(_queueHarness(repo, canManage: true));
      await tester.pumpAndSettle();
      repo.reviewFailure = const NetworkFailure('offline');
      await tester.tap(find.byKey(const Key('duplicate-review-refresh')));
      await tester.pumpAndSettle();
      expect(find.textContaining('showing stale data'), findsOneWidget);
      final merge = tester.widget<FilledButton>(
        find.byKey(const Key('duplicate-review-merge-$_reviewId')),
      );
      expect(merge.onPressed, isNull);
    });
  });
}
