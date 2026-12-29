@Tags(['golden'])
library;

// Golden screenshots of the wave 51 tags & media page with
// fixture data (tests only).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_library/domain/entities/library.dart';
import 'package:leadtend_app/features/crm_library/domain/repositories/library_repository.dart';
import 'package:leadtend_app/features/crm_library/presentation/pages/library_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _FakeRepo implements LibraryRepository {
  @override
  Future<Result<TagPage>> listTags({int limit = 50, int offset = 0}) async =>
      const Ok(
        TagPage({
          'items': [
            {
              'id': 'tag-1',
              'name': 'Hot lead',
              'color': '#2563EB',
              'lead_count': 7,
              'created_at': '2026-12-29T00:00:00Z',
              'updated_at': '2026-12-29T01:00:00Z',
            },
            {
              'id': 'tag-2',
              'name': 'Follow up in January',
              'color': '#059669',
              'lead_count': 12,
              'created_at': '2026-12-28T00:00:00Z',
              'updated_at': '2026-12-28T01:00:00Z',
            },
            {
              'id': 'tag-3',
              'name': 'No website',
              'color': null,
              'lead_count': 31,
              'created_at': '2026-12-27T00:00:00Z',
              'updated_at': '2026-12-27T01:00:00Z',
            },
          ],
          'total': 3,
          'limit': 50,
          'offset': 0,
        }),
      );

  @override
  Future<Result<WorkspaceTag>> getTag(String id) async =>
      const Ok(WorkspaceTag({'id': 'tag-1', 'name': 'Hot lead'}));

  @override
  Future<Result<WorkspaceTag>> patchTag(
    String id, {
    String? name,
    String? color,
  }) async => const Ok(WorkspaceTag({'id': 'tag-1', 'name': 'Hot lead'}));

  @override
  Future<Result<void>> deleteTag(String id) async => const Ok(null);

  @override
  Future<Result<MediaPage>> listMedia({
    int limit = 50,
    int offset = 0,
    String? status,
    String? leadId,
    String? accountId,
  }) async => Ok(
    MediaPage(
      const {
        'items': [
          {
            'id': 'media-1',
            'lead_id': 'lead-1',
            'media_kind': 'photo',
            'url': 'https://example.com/storefront.jpg',
            'title': 'Alpha Bakery storefront',
            'caption': 'Front entrance from the street',
            'source': 'public_website',
            'source_url': 'https://example.com/about',
            'license_status': 'unknown',
            'created_at': '2026-12-29T00:00:00Z',
          },
          {
            'id': 'media-2',
            'media_kind': 'document',
            'url': 'https://example.com/menu.pdf',
            'title': 'Menu PDF',
            'source': 'manual',
            'license_status': 'permission_granted',
            'license_notes': 'Owner sent it by email',
            'created_at': '2026-12-28T00:00:00Z',
          },
        ],
        'total': 2,
      },
      limit: limit,
      offset: offset,
    ),
  );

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
  }) async => const Ok(MediaAsset({'id': 'media-3'}));
}

Widget _harness({required bool light}) {
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      libraryRepositoryProvider.overrideWithValue(_FakeRepo()),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.tagsView, scope: 'all'),
            GrantedPermission(key: Perm.tagsManage, scope: 'all'),
            GrantedPermission(key: Perm.mediaView, scope: 'all'),
            GrantedPermission(key: Perm.mediaManage, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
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

void main() {
  setUpAll(loadGoldenFonts);

  Future<void> shot(
    WidgetTester tester,
    String name, {
    required Size size,
    required bool light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(light: light));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('Tags & media'), findsOneWidget);
    expect(find.text('Hot lead'), findsOneWidget);
    expect(find.text('Alpha Bakery storefront'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('tags & media light mobile', (tester) async {
    await shot(
      tester,
      'library-mobile-light',
      size: const Size(430, 1000),
      light: true,
    );
  });
  testWidgets('tags & media dark desktop', (tester) async {
    await shot(
      tester,
      'library-desktop',
      size: const Size(1280, 900),
      light: false,
    );
  });
}
