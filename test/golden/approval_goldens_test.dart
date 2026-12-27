@Tags(['golden'])
library;

// Golden screenshots of the approval center in its honest empty state.
// There is no captured real approval data to show: queue items are
// authenticated customer drafts, so screenshots must never invent them.
// Generated locally with
// `flutter test --update-goldens --tags golden test/golden/approval_goldens_test.dart`
// and excluded from CI (--exclude-tags golden).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_operations_repository.dart';

Future<void> _loadRealFonts() async {
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/workspace/.tools/flutter';
  final fonts = <String, List<String>>{
    'Roboto': [
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf',
    ],
    'MaterialIcons': [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    var added = false;
    for (final path in entry.value) {
      final file = File(path);
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
        added = true;
      }
    }
    if (added) await loader.load();
  }
}

Widget _harness({required bool light}) {
  final router = GoRouter(
    initialLocation: '/crm/operations',
    routes: [
      GoRoute(
        path: '/crm/operations',
        builder: (_, _) => const Scaffold(body: OperationsPage()),
      ),
    ],
  );
  final theme = light ? LtTheme.light() : LtTheme.dark();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(
        FakeOperationsRepository(),
      ),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: 'approvals.view', scope: 'all'),
            GrantedPermission(key: 'approvals.decide', scope: 'all'),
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
  setUpAll(_loadRealFonts);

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
    expect(find.text('Approval queue is empty'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('approvals empty dark mobile', (tester) async {
    await shot(
      tester,
      'approvals-empty-mobile',
      size: const Size(430, 932),
      light: false,
    );
  });
  testWidgets('approvals empty light mobile', (tester) async {
    await shot(
      tester,
      'approvals-empty-mobile-light',
      size: const Size(430, 932),
      light: true,
    );
  });
  testWidgets('approvals empty dark desktop', (tester) async {
    await shot(
      tester,
      'approvals-empty-desktop',
      size: const Size(1280, 820),
      light: false,
    );
  });
  testWidgets('approvals empty light desktop', (tester) async {
    await shot(
      tester,
      'approvals-empty-desktop-light',
      size: const Size(1280, 820),
      light: true,
    );
  });
}
