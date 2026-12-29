@Tags(['golden'])
library;

// Golden screenshots of the staff directory in its honest empty state.
// Directory rows are authenticated staff PII, so screenshots must never
// invent them; the fake repository returns real empty pages.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';
import 'package:leadtend_app/features/crm_directory/presentation/pages/directory_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyDirectoryRepository implements DirectoryRepository {
  @override
  Future<Result<Page<DirectoryContact>>> contacts({
    String? search,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<Page<DirectoryAccount>>> accounts({
    String? search,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  Future<Result<Page<DirectoryAccount>>> accountsByRelationship({
    required String relationshipType,
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/directory',
    routes: [
      GoRoute(
        path: '/crm/directory',
        builder: (_, _) => const Scaffold(body: DirectoryPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      directoryRepositoryProvider.overrideWithValue(
        _EmptyDirectoryRepository(),
      ),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.contactsView, scope: 'all'),
            GrantedPermission(key: Perm.contactsCreate, scope: 'all'),
            GrantedPermission(key: Perm.accountsView, scope: 'all'),
            GrantedPermission(key: Perm.accountsCreate, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      routerConfig: router,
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
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('No contacts'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('directory empty light mobile', (tester) async {
    await shot(
      tester,
      'directory-empty-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  Future<void> relationshipShot(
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
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Partner'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name layout exception');
    expect(find.text('No partner accounts'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('directory relationship empty light mobile', (tester) async {
    await relationshipShot(
      tester,
      'directory-relationship-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('directory relationship empty dark desktop', (tester) async {
    await relationshipShot(
      tester,
      'directory-relationship-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });

  testWidgets('directory empty dark desktop', (tester) async {
    await shot(
      tester,
      'directory-empty-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
}
