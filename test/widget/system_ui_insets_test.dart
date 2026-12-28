// Edge-to-edge regression tests (2026-12-28 screenshot: Android
// status bar overlapped the Explore header). The app frame reserves
// top/side system insets once for every route/dialog/sheet; these
// tests simulate a 47dp status bar + 34dp gesture bar and prove no
// header, AppBar, dialog or sheet content sits underneath them, and
// AppBar pages do not double-pad.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/app.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/bookmarks/bookmarks.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/explore/domain/repositories/explore_repository.dart';
import 'package:leadtend_app/features/explore/presentation/pages/explore_home_page.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/repositories/services_repository.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

const _insets = EdgeInsets.only(top: 47, bottom: 34);

/// MaterialApp wired exactly like LeadTendApp's builder, with the OS
/// insets simulated through MediaQuery padding/viewPadding.
Widget _framed(Widget home, {Brightness brightness = Brightness.dark}) {
  return MaterialApp(
    theme: LtTheme.light(),
    darkTheme: LtTheme.dark(),
    themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(padding: _insets, viewPadding: _insets),
      child: LtAppFrame(
        brightness: brightness,
        child: child ?? const SizedBox.shrink(),
      ),
    ),
    home: home,
  );
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

final class _FakeExplore implements ExploreRepository {
  @override
  Future<Result<List<Article>>> articles() async => const Ok([]);
  @override
  Future<Result<ArticleDetail>> articleDetail(String slug) async =>
      const Err(NotFoundFailure('none'));
  @override
  Future<Result<List<AppRelease>>> releases() async => const Ok([]);
  @override
  Future<Result<List<RoadmapItem>>> roadmap() async => const Ok([]);
  @override
  Future<Result<List<HealthProbe>>> health() async => const Ok([]);
  @override
  Future<List<Bookmark>> bookmarks() async => const [];
  @override
  Future<void> saveBookmarks(List<Bookmark> bookmarks) async {}
  @override
  Future<List<String>> recentSearches() async => const [];
  @override
  Future<void> saveRecentSearches(List<String> searches) async {}
  @override
  Future<String?> seenWhatsNewVersion() async => null;
  @override
  Future<void> markWhatsNewSeen(String version) async {}
}

final class _FakeServices implements ServicesRepository {
  @override
  Future<Result<Cached<Page<ServiceOffering>>>> catalog({
    int limit = 200,
    int offset = 0,
  }) async => Ok(
    Cached.fresh(
      const Page(
        items: [
          ServiceOffering(
            JsonRecord({
              'service_code': 'website-design-development',
              'service_name': 'Website Design & Development',
              'service_group': 'presence',
              'price_label': 'From \$590',
              'billing_period': 'one_time',
              'effective_price_usd': 590,
            }),
          ),
        ],
        total: 1,
        limit: 200,
        offset: 0,
      ),
    ),
  );
  @override
  Future<Result<Cached<ServicePlans>>> plans(String serviceCode) async => Ok(
    Cached.fresh(
      ServicePlans(
        serviceCode: serviceCode,
        tiers: const [],
        addons: const [],
        customizationFields: const [],
      ),
    ),
  );
}

final class _FakeSupport implements SupportRepository {
  @override
  Future<Result<SupportChannels>> channels() async =>
      const Ok(SupportChannels(<String, Object?>{}));
  @override
  Future<Result<ContactSubmissionReceipt>> submitContact(
    ContactMessage message,
  ) async => const Err(ValidationFailure('not used'));
  @override
  Future<Result<({String version, List<LegalDocumentSummary> documents})>>
  legalDocuments() async =>
      const Ok((version: '1', documents: <LegalDocumentSummary>[]));
  @override
  Future<Result<LegalDocument>> legalDocument(String key) async =>
      const Err(NotFoundFailure('not used'));
}

final class _MemoryBookmarkStore implements BookmarkStore {
  @override
  Future<List<Bookmark>> load() async => const [];
  @override
  Future<void> save(List<Bookmark> bookmarks) async {}
}

void main() {
  // Real Roboto metrics: the Ahem block font would overflow the real
  // Explore header row at phone width even though Roboto fits.
  setUpAll(loadGoldenFonts);

  testWidgets('custom header clears the status bar (Explore regression)', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _framed(
        const Scaffold(
          body: Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              key: Key('header'),
              children: [LtLogo(height: 34), Spacer(), Text('Sign in')],
            ),
          ),
        ),
      ),
    );
    final top = tester.getTopLeft(find.byKey(const Key('header'))).dy;
    expect(top, greaterThanOrEqualTo(47));
    // Frame inset + the header's own 16dp breathing room, nothing more.
    expect(top, 47 + 16);
  });

  testWidgets('real Explore header clears the status bar', (tester) async {
    _phone(tester);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: ExploreHomePage()),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          exploreRepositoryProvider.overrideWithValue(_FakeExplore()),
          supportRepositoryProvider.overrideWithValue(_FakeSupport()),
          bookmarkStoreProvider.overrideWithValue(_MemoryBookmarkStore()),
          servicesRepositoryProvider.overrideWithValue(_FakeServices()),
        ],
        child: MaterialApp.router(
          theme: LtTheme.dark(),
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(padding: _insets, viewPadding: _insets),
            child: LtAppFrame(
              brightness: Brightness.dark,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Logo and Sign in were the overlapped elements in the screenshot.
    expect(
      tester.getTopLeft(find.byType(LtLogo).first).dy,
      greaterThanOrEqualTo(47),
    );
    expect(
      tester.getTopLeft(find.text('Sign in')).dy,
      greaterThanOrEqualTo(47),
    );
  });

  testWidgets('AppBar page: no overlap, no double padding', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _framed(
        Scaffold(
          appBar: AppBar(title: const Text('Pricing')),
          body: const SizedBox(),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('Pricing')).dy,
      greaterThanOrEqualTo(47),
    );
    // Toolbar stays 60dp: SafeArea stripped the inset, AppBar added 0.
    expect(tester.getSize(find.byType(AppBar)).height, 60);
    expect(tester.getTopLeft(find.byType(AppBar)).dy, 47);
  });

  testWidgets('shell: header clears top, nav bar owns bottom inset', (
    tester,
  ) async {
    _phone(tester);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const AppShell(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Text('Explore', key: Key('shell-header')),
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        child: MaterialApp.router(
          theme: LtTheme.dark(),
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(padding: _insets, viewPadding: _insets),
            child: LtAppFrame(
              brightness: Brightness.dark,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const Key('shell-header'))).dy,
      greaterThanOrEqualTo(47),
    );
    // NavigationBar extends to the screen edge and pads its content
    // above the 34dp gesture bar itself.
    final bar = tester.getRect(find.byType(NavigationBar));
    expect(bar.bottom, 844);
    expect(bar.height, greaterThanOrEqualTo(72 + 34 - 1));
  });

  testWidgets('dialog and bottom sheet respect insets', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _framed(
        Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(
                      title: Text('Confirm', key: Key('dialog-title')),
                      content: Text('Body'),
                    ),
                  ),
                  child: const Text('Open dialog'),
                ),
                TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    builder: (_) => const SafeArea(
                      top: false,
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Sheet body', key: Key('sheet-body')),
                      ),
                    ),
                  ),
                  child: const Text('Open sheet'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const Key('dialog-title'))).dy,
      greaterThanOrEqualTo(47),
    );
    await tester.tapAt(const Offset(10, 60));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    // Sheet content clears the gesture bar; the sheet surface itself
    // still reaches the bottom edge (frame does not reserve bottom).
    expect(
      tester.getBottomLeft(find.byKey(const Key('sheet-body'))).dy,
      lessThanOrEqualTo(844 - 34),
    );
  });

  test('overlay style flips icon brightness with theme', () {
    final dark = LtTheme.overlayStyle(Brightness.dark);
    expect(dark.statusBarIconBrightness, Brightness.light);
    expect(dark.systemNavigationBarIconBrightness, Brightness.light);
    expect(dark.statusBarColor, Colors.transparent);
    expect(dark.systemNavigationBarColor, Colors.transparent);
    final light = LtTheme.overlayStyle(Brightness.light);
    expect(light.statusBarIconBrightness, Brightness.dark);
    expect(light.systemNavigationBarIconBrightness, Brightness.dark);
  });
}
