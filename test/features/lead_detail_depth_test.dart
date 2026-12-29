// Wave 48: lead detail depth — contact points CRUD, media
// references, provenance, analysis job detail. Payload-contract
// tests capture exact method/path/body; widget tests prove
// permission gating (zero fetch without the view key, customer
// zero-fetch), CRUD flows and honesty copy.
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
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/repositories/leads_repository_impl.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_detail_depth.dart';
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

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(baseUrl: 'https://leadtend.tech', validateStatus: (_) => true),
  );
  dio.httpClientAdapter = adapter;
  return ApiClient(dio: dio, cookieStore: SecureCookieStore());
}

const _pointJson = <String, Object?>{
  'id': 'point-1',
  'workspace_id': 'w1',
  'lead_id': 'lead-1',
  'channel': 'whatsapp',
  'value_raw': '+1 512 555 0100',
  'value_normalized': '+15125550100',
  'is_primary': true,
  'is_verified': false,
  'do_not_contact': false,
  'source': 'manual',
  'provenance': <String, Object?>{},
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T00:00:00Z',
};

const _mediaJson = <String, Object?>{
  'id': 'media-1',
  'lead_id': 'lead-1',
  'media_kind': 'photo',
  'url': 'https://example.com/storefront.jpg',
  'source': 'public_website',
  'caption': 'Storefront',
  'captured_at': null,
  'provenance': {'page_url': 'https://example.com'},
  'created_at': '2026-12-29T00:00:00Z',
};

final class _FakeLeads extends Fake implements LeadsRepository {
  int contactCalls = 0;
  int mediaCalls = 0;
  int provenanceCalls = 0;
  int jobCalls = 0;
  int totalCalls = 0;
  (String, String, bool)? createdPoint;
  (String, bool?)? patchedPoint;
  String? deletedPoint;
  (String, String, String)? createdMedia;
  String? deletedMedia;

  List<LeadContactPoint> points = [
    const LeadContactPoint(JsonRecord(_pointJson)),
  ];
  List<LeadMediaReference> media = [
    const LeadMediaReference(JsonRecord(_mediaJson)),
  ];

  @override
  Future<Result<List<LeadContactPoint>>> leadContactPoints(String id) async {
    contactCalls++;
    totalCalls++;
    return Ok(points);
  }

  @override
  Future<Result<LeadContactPoint>> createLeadContactPoint(
    String id, {
    required String channel,
    required String value,
    bool? isPrimary,
    bool? isVerified,
    bool? doNotContact,
  }) async {
    totalCalls++;
    createdPoint = (channel, value, isPrimary ?? false);
    final json = <String, Object?>{
      ..._pointJson,
      'id': 'point-2',
      'value_raw': 'new@x.com',
    };
    final point = LeadContactPoint(JsonRecord(json));
    points = [...points, point];
    return Ok(point);
  }

  @override
  Future<Result<LeadContactPoint>> patchLeadContactPoint(
    String id,
    String pointId, {
    String? value,
    bool? isPrimary,
    bool? isVerified,
    bool? doNotContact,
  }) async {
    totalCalls++;
    patchedPoint = (pointId, isPrimary);
    return Ok(points.first);
  }

  @override
  Future<Result<void>> deleteLeadContactPoint(String id, String pointId) async {
    totalCalls++;
    deletedPoint = pointId;
    points = points.where((p) => p.id != pointId).toList();
    return const Ok(null);
  }

  @override
  Future<Result<List<LeadMediaReference>>> leadMedia(String id) async {
    mediaCalls++;
    totalCalls++;
    return Ok(media);
  }

  @override
  Future<Result<LeadMediaReference>> createLeadMedia(
    String id, {
    required String mediaKind,
    required String url,
    required String source,
    String? caption,
  }) async {
    totalCalls++;
    createdMedia = (mediaKind, url, source);
    return Ok(media.first);
  }

  @override
  Future<Result<void>> deleteLeadMedia(String id, String mediaId) async {
    totalCalls++;
    deletedMedia = mediaId;
    media = const [];
    return const Ok(null);
  }

  @override
  Future<Result<List<LeadProvenanceEntry>>> leadProvenance(String id) async {
    provenanceCalls++;
    totalCalls++;
    return const Ok([
      LeadProvenanceEntry({
        'attribute': 'phone',
        'source': 'google_places',
        'verification_state': 'unverified',
        'confidence': 80,
        'method': 'provider_sync',
        'collected_at': '2026-12-28T00:00:00Z',
      }),
    ]);
  }

  @override
  Future<Result<AnalysisJob>> analysisJob(String jobId) async {
    jobCalls++;
    totalCalls++;
    return Ok(
      AnalysisJob(
        JsonRecord({
          'id': jobId,
          'lead_id': 'lead-1',
          'status': 'succeeded',
          'prompt_version': 'v3',
          'attempts': 2,
          'max_attempts': 3,
          'model': 'deepseek-v4.1',
          'available_at': '2026-12-29T00:00:00Z',
          'created_at': '2026-12-29T00:00:00Z',
          'updated_at': '2026-12-29T01:00:00Z',
          'finished_at': '2026-12-29T01:00:00Z',
          'result': {'summary': 'x' * 3000, 'score': 7},
        }),
      ),
    );
  }
}

Capabilities _caps(List<String> keys, {String role = 'staff'}) => Capabilities(
  roleKey: role,
  roleName: role,
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Widget _harness(_FakeLeads repo, Capabilities caps) => ProviderScope(
  retry: noProviderRetry,
  overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: LtTheme.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: LeadDetailDepthSections(leadId: 'lead-1', capabilities: caps),
      ),
    ),
  ),
);

void main() {
  group('payload contracts', () {
    LeadsRepositoryImpl repo(_CaptureAdapter adapter) =>
        LeadsRepositoryImpl(LeadsRemoteDataSource(_api(adapter)));

    test('contact points list/create/patch/delete exact paths', () async {
      final list = _CaptureAdapter()
        ..responseBody = {
          'items': [_pointJson],
        };
      final points = await repo(list).leadContactPoints('lead-1');
      expect(points.fold((p) => p.single.isPrimary, (f) => throw f), isTrue);
      expect(list.calls.single.$1, 'GET');
      expect(
        list.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/contact-points',
      );

      final create = _CaptureAdapter()..responseBody = _pointJson;
      await repo(create).createLeadContactPoint(
        'lead-1',
        channel: 'email',
        value: 'a@b.com',
        isPrimary: true,
      );
      expect(create.calls.single.$1, 'POST');
      expect(create.calls.single.$3, {
        'channel': 'email',
        'value': 'a@b.com',
        'is_primary': true,
      });

      final patch = _CaptureAdapter()..responseBody = _pointJson;
      await repo(patch).patchLeadContactPoint(
        'lead-1',
        'point-1',
        isPrimary: true,
        doNotContact: false,
      );
      expect(patch.calls.single.$1, 'PATCH');
      expect(
        patch.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/contact-points/point-1',
      );
      expect(patch.calls.single.$3, {
        'is_primary': true,
        'do_not_contact': false,
      });

      final delete = _CaptureAdapter()..responseBody = const {};
      await repo(delete).deleteLeadContactPoint('lead-1', 'point-1');
      expect(delete.calls.single.$1, 'DELETE');
      expect(
        delete.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/contact-points/point-1',
      );
    });

    test('media list/create/delete exact paths and body', () async {
      final list = _CaptureAdapter()
        ..responseBody = {
          'items': [_mediaJson],
        };
      final items = await repo(list).leadMedia('lead-1');
      expect(items.fold((m) => m.single.mediaKind, (f) => throw f), 'photo');
      expect(
        list.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/media',
      );

      final create = _CaptureAdapter()..responseBody = _mediaJson;
      await repo(create).createLeadMedia(
        'lead-1',
        mediaKind: 'video',
        url: 'https://example.com/tour.mp4',
        source: 'manual',
      );
      expect(create.calls.single.$1, 'POST');
      expect(create.calls.single.$3, {
        'media_kind': 'video',
        'url': 'https://example.com/tour.mp4',
        'source': 'manual',
      });

      final delete = _CaptureAdapter()..responseBody = const {};
      await repo(delete).deleteLeadMedia('lead-1', 'media-1');
      expect(delete.calls.single.$1, 'DELETE');
      expect(
        delete.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/media/media-1',
      );
    });

    test('provenance parses documented row keys', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [
            {
              'attribute': 'website_url',
              'source': 'public_website',
              'source_url': 'https://example.com',
              'method': 'crawl',
              'verification_state': 'verified',
              'confidence': 95,
              'collected_at': '2026-12-28T00:00:00Z',
              'verified_at': '2026-12-28T01:00:00Z',
            },
          ],
          'total': 1,
        };
      final result = await repo(adapter).leadProvenance('lead-1');
      final entry = result.fold((items) => items.single, (f) => throw f);
      expect(entry.attribute, 'website_url');
      expect(entry.verificationState, 'verified');
      expect(entry.confidence, 95);
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/leads/lead-1/provenance',
      );
    });

    test('analysis job detail exact path and fields', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'id': 'job-1',
          'lead_id': 'lead-1',
          'status': 'failed',
          'prompt_version': 'v3',
          'attempts': 3,
          'max_attempts': 3,
          'available_at': '2026-12-29T00:00:00Z',
          'created_at': '2026-12-29T00:00:00Z',
          'updated_at': '2026-12-29T02:00:00Z',
          'last_error': 'provider timeout',
        };
      final result = await repo(adapter).analysisJob('job-1');
      final job = result.fold((j) => j, (f) => throw f);
      expect(job.status, 'failed');
      expect(job.lastError, 'provider timeout');
      expect(job.hasResult, isFalse);
      expect(
        adapter.calls.single.$2,
        'https://leadtend.tech/api/v1/analysis-jobs/job-1',
      );
    });
  });

  group('permission gating', () {
    testWidgets('customer fetches nothing and sees nothing', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(
        _harness(repo, _caps(const [], role: 'customer')),
      );
      await tester.pumpAndSettle();
      expect(repo.totalCalls, 0);
      expect(find.text('Contact points'), findsNothing);
      expect(find.text('Media references'), findsNothing);
      expect(find.text('Data provenance'), findsNothing);
    });

    testWidgets('write-only sessions fetch nothing but can add', (
      tester,
    ) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(
        _harness(repo, _caps([Perm.leadContactUpdate, Perm.mediaManage])),
      );
      await tester.pumpAndSettle();
      expect(repo.contactCalls, 0);
      expect(repo.mediaCalls, 0);
      expect(find.textContaining('hidden for your role'), findsNWidgets(2));
      expect(find.byKey(const Key('lead-contact-add')), findsOneWidget);
      expect(find.byKey(const Key('lead-media-add')), findsOneWidget);
    });

    testWidgets('view-only: values shown, no write actions', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(
        _harness(
          repo,
          _caps([
            Perm.leadContactView,
            Perm.mediaView,
            Perm.leadProvenanceView,
          ]),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.contactCalls, 1);
      expect(repo.mediaCalls, 1);
      expect(repo.provenanceCalls, 1);
      expect(find.text('+1 512 555 0100'), findsOneWidget);
      expect(find.text('https://example.com/storefront.jpg'), findsOneWidget);
      expect(
        find.textContaining('nothing is fetched or rendered'),
        findsOneWidget,
      );
      expect(find.text('Phone'), findsOneWidget);
      expect(find.textContaining('Confidence 80%'), findsOneWidget);
      expect(find.byKey(const Key('lead-contact-add')), findsNothing);
      expect(find.byKey(const Key('lead-media-add')), findsNothing);
      expect(find.byTooltip('Delete media reference'), findsNothing);
      expect(find.byTooltip('Contact point actions'), findsNothing);
    });
  });

  group('CRUD flows', () {
    const allKeys = [
      Perm.leadContactView,
      Perm.leadContactUpdate,
      Perm.mediaView,
      Perm.mediaManage,
    ];

    testWidgets('add contact point posts channel+value', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(_harness(repo, _caps(allKeys)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-contact-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('lead-contact-value')),
        'owner@example.com',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(repo.createdPoint, ('whatsapp', 'owner@example.com', false));
      expect(find.text('Contact point added.'), findsOneWidget);
    });

    testWidgets('delete contact point confirms then deletes', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(_harness(repo, _caps(allKeys)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Contact point actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete contact point?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(repo.deletedPoint, 'point-1');
      expect(find.text('No contact points for this lead yet.'), findsOneWidget);
    });

    testWidgets('add and delete media reference', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(_harness(repo, _caps(allKeys)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-media-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('lead-media-url')),
        'https://example.com/tour.mp4',
      );
      await tester.enterText(
        find.byKey(const Key('lead-media-source')),
        'manual',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(repo.createdMedia, (
        'photo',
        'https://example.com/tour.mp4',
        'manual',
      ));

      await tester.tap(find.byTooltip('Delete media reference'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(repo.deletedMedia, 'media-1');
      expect(
        find.text('No media references recorded for this lead.'),
        findsOneWidget,
      );
    });

    testWidgets('empty states are honest', (tester) async {
      final repo = _FakeLeads()
        ..points = const []
        ..media = const [];
      await tester.pumpWidget(_harness(repo, _caps(allKeys)));
      await tester.pumpAndSettle();
      expect(find.text('No contact points for this lead yet.'), findsOneWidget);
      expect(
        find.text('No media references recorded for this lead.'),
        findsOneWidget,
      );
    });
  });

  group('analysis job detail', () {
    testWidgets('fetches on open, caps result summary', (tester) async {
      final repo = _FakeLeads();
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          child: MaterialApp(
            theme: LtTheme.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => FilledButton(
                  onPressed: () =>
                      showAnalysisJobDetail(context, repo, 'job-1'),
                  child: const Text('Open job'),
                ),
              ),
            ),
          ),
        ),
      );
      expect(repo.jobCalls, 0);
      await tester.tap(find.text('Open job'));
      await tester.pumpAndSettle();
      expect(repo.jobCalls, 1);
      expect(find.text('Analysis job'), findsOneWidget);
      expect(find.text('2 of 3'), findsOneWidget);
      expect(find.textContaining('Fields: summary, score'), findsOneWidget);
      expect(find.textContaining('truncated'), findsOneWidget);
    });
  });
}
