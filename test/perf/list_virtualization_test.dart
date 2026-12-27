// Perf regression guards (UI/UX + performance wave): long lists must
// build lazily — only the visible window (+ cache extent) may exist in
// the tree, never the whole dataset. Data is the dated real public
// capture (79 services / real articles), same as the golden tests.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/explore/presentation/controllers/explore_controller.dart';
import 'package:leadtend_app/features/explore/presentation/pages/content_pages.dart';
import 'package:leadtend_app/features/explore/presentation/widgets/explore_widgets.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/presentation/controllers/services_controller.dart';
import 'package:leadtend_app/features/services/presentation/pages/services_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../golden/real_public_data.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: LtTheme.dark(),
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('services catalog builds only the visible window', (
    tester,
  ) async {
    await _pump(
      tester,
      ProviderScope(
        overrides: [
          catalogProvider.overrideWith(
            (ref) async => Cached.fresh(
              Page<ServiceOffering>(
                items: realServices,
                total: realCatalogTotal,
                limit: 200,
                offset: 0,
              ),
            ),
          ),
        ],
        child: const ServicesPage(),
      ),
    );
    final built = find.byType(ServiceCard).evaluate().length;
    // ignore: avoid_print
    print('PERF services: $built of ${realServices.length} cards built');
    expect(realServices.length, greaterThan(50));
    expect(
      built,
      lessThan(20),
      reason:
          'catalog must virtualize: built $built of '
          '${realServices.length} cards for one phone viewport',
    );

    // Typing in search rebuilds only the visible window, not the
    // whole catalog.
    await tester.enterText(find.byType(TextField).first, 'website');
    await tester.pump();
    final afterSearch = find.byType(ServiceCard).evaluate().length;
    // ignore: avoid_print
    print('PERF services after search: $afterSearch cards built');
    expect(afterSearch, lessThan(20));
  });

  testWidgets('blog list builds only the visible window', (tester) async {
    await _pump(
      tester,
      ProviderScope(
        overrides: [articlesProvider.overrideWith((ref) async => realArticles)],
        child: const BlogPage(),
      ),
      // Small-phone height: the real capture has 6 articles, so a
      // virtualized list must build fewer than all of them here.
      size: const Size(390, 640),
    );
    final built = find.byType(ArticleCard).evaluate().length;
    // ignore: avoid_print
    print('PERF blog: $built of ${realArticles.length} cards built');
    expect(
      built,
      lessThan(realArticles.length),
      reason:
          'blog must virtualize: built $built of '
          '${realArticles.length} cards for one phone viewport',
    );
  });
}
