// Wave 25: outreach planner (9 backend operations, previously
// 0/9 in the OpenAPI audit of 333 operations / 253 paths).
// Payload-contract tests capture the exact method/path/body the
// real repository emits; widget tests prove the page fetches
// nothing without outreach.view and write actions render only
// with outreach.manage. Planning never sends.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_outreach/data/datasources/outreach_remote_datasource.dart';
import 'package:leadtend_app/features/crm_outreach/data/repositories/outreach_repository_impl.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';
import 'package:leadtend_app/features/crm_outreach/domain/repositories/outreach_repository.dart';
import 'package:leadtend_app/features/crm_outreach/presentation/pages/outreach_page.dart';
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

OutreachRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return OutreachRepositoryImpl(
    OutreachRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _itemJson = <String, Object?>{
  'id': 'q1',
  'workspace_id': 'w1',
  'lead_id': 'l1',
  'business_name': 'Dental One',
  'channel': 'email',
  'country_code': 'DE',
  'planned_date': '2026-12-29',
  'planned_at': '2026-12-29T08:00:00Z',
  'timezone': 'Europe/Berlin',
  'window_start': '09:00:00',
  'window_end': '17:00:00',
  'status': 'planned',
  'priority': 5,
  'reason': 'No website, strong reviews',
  'message_draft_id': 'd1',
  'sender_identity_id': null,
  'created_by': 'u1',
  'created_at': '2026-12-28T00:00:00Z',
  'updated_at': '2026-12-28T00:00:00Z',
  'sent': false,
};

const _settingsJson = <String, Object?>{
  'workspace_id': 'w1',
  'daily_cap': 3,
  'window_start': '09:00:00',
  'window_end': '17:00:00',
  'persisted': false,
  'updated_by': null,
  'updated_at': '2026-12-28T00:00:00Z',
};

const _suppressionJson = <String, Object?>{
  'id': 's1',
  'workspace_id': 'w1',
  'lead_id': 'l1',
  'channel': null,
  'reason': 'Asked not to be contacted',
  'source': 'manual',
  'created_by': 'u1',
  'created_at': '2026-12-28T00:00:00Z',
};

void main() {
  group('payload contract (9 operations)', () {
    test('queue list/enqueue/patch + first batch', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_itemJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
          'daily_cap': 3,
        };
      final repo = _repo(adapter);
      final page = await repo.queue(status: 'planned');
      expect(page.valueOrNull!.items.single.businessName, 'Dental One');
      expect(page.valueOrNull!.items.single.isPlanned, isTrue);
      expect(page.valueOrNull!.dailyCap, 3);
      expect(adapter.calls.last.$1, 'GET');
      expect(adapter.calls.last.$2, contains('/api/v1/outreach/queue'));
      expect(adapter.calls.last.$2, contains('status=planned'));

      adapter.responseBody = _itemJson;
      await repo.enqueue(
        const EnqueueDraft(
          leadId: 'l1',
          channel: 'whatsapp',
          reason: '  Warm lead  ',
        ),
      );
      expect(adapter.calls.last.$1, 'POST');
      expect(adapter.calls.last.$2, endsWith('/api/v1/outreach/queue'));
      // Optional fields omitted when absent; reason trimmed.
      expect(adapter.calls.last.$3, {
        'lead_id': 'l1',
        'channel': 'whatsapp',
        'reason': 'Warm lead',
      });

      await repo.setItemStatus('q1', 'done');
      expect(adapter.calls.last.$1, 'PATCH');
      expect(adapter.calls.last.$2, endsWith('/outreach/queue/q1'));
      expect(adapter.calls.last.$3, {'status': 'done'});

      adapter.responseBody = {
        'items': [
          {
            'lead_id': 'l2',
            'business_name': 'Bakery Two',
            'segment': 'no_website',
            'status': 'new',
            'has_approved_draft': true,
            'timezone': 'Europe/Berlin',
            'timezone_known': true,
            'reasons': ['Strong rating'],
            'city': 'Berlin',
            'country_code': 'DE',
            'industry_group': 'food',
            'contactability': 80,
            'priority_rank': 1,
            'success_probability': 60,
          },
        ],
        'daily_cap': 4,
        'sent': false,
      };
      final batch = await repo.firstBatch();
      expect(adapter.calls.last.$2, endsWith('/outreach/first-batch'));
      expect(batch.valueOrNull!.items.single.hasApprovedDraft, isTrue);
      expect(batch.valueOrNull!.dailyCap, 4);
    });

    test('settings get/put + suppressions list/create/delete', () async {
      final adapter = _CaptureAdapter()..responseBody = _settingsJson;
      final repo = _repo(adapter);
      final settings = await repo.settings();
      expect(adapter.calls.last.$2, endsWith('/outreach/settings'));
      expect(settings.valueOrNull!.persisted, isFalse);
      expect(settings.valueOrNull!.dailyCap, 3);

      await repo.updateSettings(
        dailyCap: 4,
        windowStart: '10:00:00',
        windowEnd: '16:00:00',
      );
      expect(adapter.calls.last.$1, 'PUT');
      expect(adapter.calls.last.$3, {
        'daily_cap': 4,
        'window_start': '10:00:00',
        'window_end': '16:00:00',
      });

      adapter.responseBody = {
        'items': [_suppressionJson],
        'total': 1,
        'limit': 50,
        'offset': 0,
      };
      final suppressions = await repo.suppressions();
      expect(adapter.calls.last.$2, contains('/outreach/suppressions'));
      expect(suppressions.valueOrNull!.items.single.channel, isNull);

      adapter.responseBody = _suppressionJson;
      await repo.createSuppression(
        const SuppressionDraft(leadId: 'l1', reason: 'Opted out'),
      );
      expect(adapter.calls.last.$1, 'POST');
      expect(adapter.calls.last.$3, {
        'lead_id': 'l1',
        'reason': 'Opted out',
        'channel': null,
        'source': 'manual',
      });

      adapter.responseBody = const <String, Object?>{};
      await repo.deleteSuppression('s1');
      expect(adapter.calls.last.$1, 'DELETE');
      expect(adapter.calls.last.$2, endsWith('/outreach/suppressions/s1'));
    });
  });

  group('permission gating', () {
    testWidgets('no outreach.view: honest no-access, zero fetches', (
      tester,
    ) async {
      final fake = _CountingRepository();
      await tester.pumpWidget(_harness(fake, const []));
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(fake.calls, 0);
    });

    testWidgets('view only: queue renders, no write actions', (tester) async {
      final fake = _CountingRepository();
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.outreachView, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nothing planned'), findsOneWidget);
      expect(find.text('Plan outreach'), findsNothing);
      expect(fake.calls, 1);
    });

    testWidgets('manage: candidate plan/suppress actions render', (
      tester,
    ) async {
      final fake = _CountingRepository(withCandidate: true);
      await tester.pumpWidget(
        _harness(fake, const [
          GrantedPermission(key: Perm.outreachView, scope: 'all'),
          GrantedPermission(key: Perm.outreachManage, scope: 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('First batch'));
      await tester.pumpAndSettle();
      expect(find.text('Bakery Two'), findsOneWidget);
      expect(find.text('Plan outreach'), findsOneWidget);
      expect(find.text('Suppress lead'), findsOneWidget);
      // Planning never sends: no send action anywhere.
      expect(find.textContaining('Send'), findsNothing);
    });
  });
}

Widget _harness(
  OutreachRepository repository,
  List<GrantedPermission> permissions,
) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      outreachRepositoryProvider.overrideWithValue(repository),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: permissions.isEmpty ? 'customer' : 'staff',
          roleName: 'Test',
          permissions: permissions,
        ),
      ),
    ],
    child: MaterialApp(
      theme: LtTheme.dark(),
      home: const Scaffold(body: OutreachPage()),
    ),
  );
}

final class _CountingRepository implements OutreachRepository {
  _CountingRepository({this.withCandidate = false});
  final bool withCandidate;
  int calls = 0;

  @override
  Future<Result<OutreachQueuePage>> queue({
    String? status,
    String? plannedDate,
    int limit = 50,
    int offset = 0,
  }) async {
    calls++;
    return const Ok(OutreachQueuePage(items: [], total: 0, dailyCap: 3));
  }

  @override
  Future<Result<FirstBatch>> firstBatch() async {
    calls++;
    return Ok(
      FirstBatch(
        dailyCap: 3,
        items: withCandidate
            ? const [
                FirstBatchCandidate(
                  leadId: 'l2',
                  businessName: 'Bakery Two',
                  segment: 'no_website',
                  status: 'new',
                  hasApprovedDraft: true,
                  timezone: 'Europe/Berlin',
                  timezoneKnown: true,
                  reasons: ['Strong rating'],
                  priorityRank: 1,
                ),
              ]
            : const [],
      ),
    );
  }

  @override
  Future<Result<OutreachSettings>> settings() async {
    calls++;
    return const Ok(
      OutreachSettings(
        dailyCap: 3,
        windowStart: '09:00:00',
        windowEnd: '17:00:00',
        persisted: false,
      ),
    );
  }

  @override
  Future<Result<Page<Suppression>>> suppressions({
    String? leadId,
    int limit = 50,
    int offset = 0,
  }) async {
    calls++;
    return const Ok(Page(items: [], total: 0, limit: 50, offset: 0));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
