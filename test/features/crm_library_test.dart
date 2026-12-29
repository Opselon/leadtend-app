// Wave 51: tag management & global media library (5 operations).
// Payload-contract tests capture the exact method/path/body the
// real repository emits (verified against the backend handlers,
// contracts and rbac_guard keys); widget tests prove permission
// gating (customer zero-fetch, view-only without manage actions,
// assigned-scope media never fetched), confirm steps, load-more
// and verbatim server errors.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_library/data/datasources/library_remote_datasource.dart';
import 'package:leadtend_app/features/crm_library/data/repositories/library_repository_impl.dart';
import 'package:leadtend_app/features/crm_library/domain/entities/library.dart';
import 'package:leadtend_app/features/crm_library/domain/repositories/library_repository.dart';
import 'package:leadtend_app/features/crm_library/presentation/pages/library_page.dart';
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
      statusCode == 204 ? '' : jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

LibraryRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return LibraryRepositoryImpl(
    LibraryRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _tagJson = <String, Object?>{
  'id': 'tag-1',
  'workspace_id': 'ws-1',
  'name': 'Hot lead',
  'color': '#2563EB',
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T01:00:00Z',
  'lead_count': 7,
};

const _mediaJson = <String, Object?>{
  'id': 'media-1',
  'workspace_id': 'ws-1',
  'lead_id': 'lead-1',
  'account_id': null,
  'media_kind': 'photo',
  'url': 'https://example.com/storefront.jpg',
  'title': 'Storefront',
  'caption': 'Front entrance',
  'source': 'public_website',
  'source_url': 'https://example.com/about',
  'license_status': 'unknown',
  'license_notes': null,
  'provenance': <String, Object?>{},
  'captured_at': null,
  'created_by': 'user-1',
  'created_at': '2026-12-29T00:00:00Z',
  'updated_at': '2026-12-29T00:00:00Z',
};

void main() {
  group('payload contract (5 operations + tag list)', () {
    test('list tags sends limit/offset, parses page', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_tagJson],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final result = await _repo(adapter).listTags();
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        endsWith('/api/v1/tags?limit=50&offset=0'),
      );
      final page = result.valueOrNull!;
      expect(page.items.single.name, 'Hot lead');
      expect(page.items.single.leadCount, 7);
      expect(page.hasMore, isFalse);
    });

    test('get tag by id parses TagResponse', () async {
      final adapter = _CaptureAdapter()..responseBody = _tagJson;
      final result = await _repo(adapter).getTag('tag-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, endsWith('/api/v1/tags/tag-1'));
      expect(result.valueOrNull!.color, '#2563EB');
    });

    test('patch tag sends only provided fields', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {..._tagJson, 'name': 'Warm lead', 'lead_count': null};
      final result = await _repo(adapter).patchTag('tag-1', name: 'Warm lead');
      expect(adapter.calls.single.$1, 'PATCH');
      expect(adapter.calls.single.$2, endsWith('/api/v1/tags/tag-1'));
      expect(adapter.calls.single.$3, {'name': 'Warm lead'});
      expect(result.valueOrNull!.name, 'Warm lead');
      // PATCH response carries no lead_count: null, never zero.
      expect(result.valueOrNull!.leadCount, isNull);
    });

    test('delete tag is DELETE, 204 ok', () async {
      final adapter = _CaptureAdapter()..statusCode = 204;
      final result = await _repo(adapter).deleteTag('tag-1');
      expect(adapter.calls.single.$1, 'DELETE');
      expect(adapter.calls.single.$2, endsWith('/api/v1/tags/tag-1'));
      expect(result.isOk, isTrue);
    });

    test('list media sends filters, parses Wave6 envelope', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_mediaJson],
          'total': 4,
        };
      final result = await _repo(adapter)
          .listMedia(limit: 2, offset: 2, status: 'photo', leadId: 'lead-1');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        endsWith('/api/v1/media?limit=2&offset=2&status=photo&lead_id=lead-1'),
      );
      final page = result.valueOrNull!;
      expect(page.items.single.title, 'Storefront');
      expect(page.items.single.licenseStatus, 'unknown');
      expect(page.total, 4);
      expect(page.hasMore, isTrue);
    });

    test('create media sends exact body, unwraps 201 data', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 201
        ..responseBody = {'data': _mediaJson};
      final result = await _repo(adapter).createMedia(
        mediaKind: 'photo',
        url: 'https://example.com/storefront.jpg',
        leadId: 'lead-1',
        title: 'Storefront',
        source: 'public_website',
        sourceUrl: 'https://example.com/about',
        licenseStatus: 'unknown',
        capturedAt: DateTime.utc(2026, 12, 29, 10),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(adapter.calls.single.$2, endsWith('/api/v1/media'));
      expect(adapter.calls.single.$3, {
        'media_kind': 'photo',
        'url': 'https://example.com/storefront.jpg',
        'lead_id': 'lead-1',
        'title': 'Storefront',
        'source': 'public_website',
        'source_url': 'https://example.com/about',
        'license_status': 'unknown',
        'captured_at': '2026-12-29T10:00:00.000Z',
      });
      expect(result.valueOrNull!.id, 'media-1');
    });

    test('409 duplicate name surfaces verbatim', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 409
        ..responseBody = {
          'error': {
            'code': 'duplicate',
            'message': 'Tag name already exists in this workspace',
          },
        };
      final result = await _repo(adapter).patchTag('tag-1', name: 'Hot lead');
      expect(
        result.failureOrNull!.message,
        'Tag name already exists in this workspace',
      );
    });
  });

  group('widget gating', () {
    testWidgets('customer sees no access and fetches nothing', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_harness(repo, const []));
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('view-only sees lists, no manage actions', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(
        _harness(repo, const [(Perm.tagsView, 'all'), (Perm.mediaView, 'all')]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hot lead'), findsOneWidget);
      expect(find.text('Storefront'), findsOneWidget);
      expect(find.byKey(const Key('library-media-add')), findsNothing);
      expect(repo.calls, ['listTags:0', 'listMedia:0:null']);
      // Detail fetches fresh and offers no edit/delete.
      await tester.tap(find.byKey(const Key('library-tag-tag-1')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('getTag:tag-1'));
      expect(find.byKey(const Key('library-tag-edit')), findsNothing);
      expect(find.byKey(const Key('library-tag-delete')), findsNothing);
      expect(find.text('7'), findsOneWidget);
    });

    testWidgets('assigned-scope media view fetches nothing', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(
        _harness(repo, const [(Perm.mediaView, 'assigned')]),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('per-lead media only'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('tags manage without view fetches nothing', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_harness(repo, const [(Perm.tagsManage, 'all')]));
      await tester.pumpAndSettle();
      expect(find.textContaining('cannot view them'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('media manage without view can add, fetches no list', (
      tester,
    ) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(
        _harness(repo, const [(Perm.mediaManage, 'all')]),
      );
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      await tester.tap(find.byKey(const Key('library-media-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('library-media-url')),
        'https://example.com/new.jpg',
      );
      await tester.tap(find.byKey(const Key('library-media-save')));
      await tester.pumpAndSettle();
      expect(repo.calls, ['createMedia:photo:https://example.com/new.jpg']);
    });

    testWidgets('invalid media URL is rejected without a fetch', (
      tester,
    ) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(
        _harness(repo, const [(Perm.mediaManage, 'all')]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-media-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('library-media-url')),
        'ftp://example.com/new.jpg',
      );
      await tester.tap(find.byKey(const Key('library-media-save')));
      await tester.pumpAndSettle();
      expect(
        find.text('URL must start with http:// or https://.'),
        findsOneWidget,
      );
      expect(repo.calls, isEmpty);
    });

    testWidgets('rename flow patches and updates the list', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(
        _harness(repo, const [
          (Perm.tagsView, 'all'),
          (Perm.tagsManage, 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-tag-tag-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-tag-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('library-tag-name')),
        'Warm lead',
      );
      await tester.tap(find.byKey(const Key('library-tag-save')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('patchTag:tag-1:Warm lead:#2563EB'));
      expect(find.text('Warm lead'), findsOneWidget);
      // Lead count survives the PATCH response (which omits it).
      expect(find.textContaining('7 lead(s)'), findsOneWidget);
    });

    testWidgets('409 on rename stays in dialog verbatim', (tester) async {
      final repo = _FakeRepo(
        patchFailure: const ValidationFailure(
          'Tag name already exists in this workspace',
        ),
      );
      await tester.pumpWidget(
        _harness(repo, const [
          (Perm.tagsView, 'all'),
          (Perm.tagsManage, 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-tag-tag-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-tag-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-tag-save')));
      await tester.pumpAndSettle();
      expect(
        find.text('Tag name already exists in this workspace'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('library-tag-save')), findsOneWidget);
    });

    testWidgets('delete needs confirm, then removes the tag', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(
        _harness(repo, const [
          (Perm.tagsView, 'all'),
          (Perm.tagsManage, 'all'),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-tag-tag-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-tag-delete')));
      await tester.pumpAndSettle();
      expect(find.text('Delete tag “Hot lead”?'), findsOneWidget);
      expect(repo.calls, isNot(contains('deleteTag:tag-1')));
      await tester.tap(find.widgetWithText(FilledButton, 'Delete tag'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('deleteTag:tag-1'));
      expect(find.byKey(const Key('library-tag-tag-1')), findsNothing);
    });

    testWidgets('media load-more pages by offset', (tester) async {
      final repo = _FakeRepo(mediaTotal: 51);
      await tester.pumpWidget(_harness(repo, const [(Perm.mediaView, 'all')]));
      await tester.pumpAndSettle();
      expect(repo.calls, ['listMedia:0:null']);
      await tester.ensureVisible(
        find.byKey(const Key('library-media-load-more')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library-media-load-more')));
      await tester.pumpAndSettle();
      expect(repo.calls, ['listMedia:0:null', 'listMedia:50:null']);
    });
  });
}

final class _FakeRepo implements LibraryRepository {
  _FakeRepo({this.patchFailure, this.mediaTotal = 1});

  final Failure? patchFailure;
  final int mediaTotal;
  final List<String> calls = [];

  @override
  Future<Result<TagPage>> listTags({int limit = 50, int offset = 0}) async {
    calls.add('listTags:$offset');
    return const Ok(
      TagPage({
        'items': [_tagJson],
        'total': 1,
        'limit': 50,
        'offset': 0,
      }),
    );
  }

  @override
  Future<Result<WorkspaceTag>> getTag(String id) async {
    calls.add('getTag:$id');
    return const Ok(WorkspaceTag(_tagJson));
  }

  @override
  Future<Result<WorkspaceTag>> patchTag(
    String id, {
    String? name,
    String? color,
  }) async {
    calls.add('patchTag:$id:$name:$color');
    if (patchFailure != null) return Err(patchFailure!);
    return Ok(WorkspaceTag({..._tagJson, 'name': name, 'lead_count': null}));
  }

  @override
  Future<Result<void>> deleteTag(String id) async {
    calls.add('deleteTag:$id');
    return const Ok(null);
  }

  @override
  Future<Result<MediaPage>> listMedia({
    int limit = 50,
    int offset = 0,
    String? status,
    String? leadId,
    String? accountId,
  }) async {
    calls.add('listMedia:$offset:$status');
    final count = offset == 0 && mediaTotal > limit ? limit : 1;
    return Ok(
      MediaPage(
        {
          'items': [
            for (var i = 0; i < count; i++)
              {..._mediaJson, 'id': 'media-${offset + i}'},
          ],
          'total': mediaTotal,
        },
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<MediaAsset>> createMedia({
    required String mediaKind,
    required String url,
    String? leadId,
    String? accountId,
    String? title,
    String? caption,
    String? source,
    String? sourceUrl,
    String? licenseStatus,
    String? licenseNotes,
    DateTime? capturedAt,
  }) async {
    calls.add('createMedia:$mediaKind:$url');
    return Ok(MediaAsset({..._mediaJson, 'url': url, 'title': null}));
  }
}

Widget _harness(_FakeRepo repo, List<(String, String)> permissions) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      libraryRepositoryProvider.overrideWithValue(repo),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: permissions.isEmpty ? 'customer' : 'staff',
          roleName: 'Test',
          permissions: [
            for (final (key, scope) in permissions)
              GrantedPermission(key: key, scope: scope),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: LtTheme.light(),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: LibraryPage()),
          ),
        ],
      ),
    ),
  );
}
