// Performance benchmark suite + non-flaky CI guards.
//
// Every surface is opened twice (cached/instant provider future and a
// 300 ms delayed provider future simulating network, injected only at
// the provider boundary), then scrolled and — where it has search —
// typed into, while the harness records:
//   * time/frames to first meaningful content (readyText visible),
//   * element census + built Card count (virtualization proof),
//   * per-frame host pump durations (avg/p50/p90/p95/worst, % over the
//     16.7 ms and 33.3 ms frame budgets) — a host proxy, NOT device FPS
//     (see docs/PERFORMANCE.md),
//   * dirty-rebuild counts during scroll/typing,
//   * real FrameTiming count (0 on host by design; real on device via
//     integration_test/perf_benchmark_test.dart).
//
// Results print as PERF_RESULT JSON lines (tool/benchmark.sh collects
// them). CI gates on counts/ratios only — built items and rebuild
// ceilings — never on absolute host milliseconds.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/golden_fonts.dart';
import 'benchmark_surfaces.dart';
import 'perf_harness.dart';

/// Built-item ceilings per surface (phone viewport 390x844). A surface
/// that virtualizes builds a window, not its dataset; these ceilings
/// sit well above the measured window and far below the dataset size,
/// so they fail only on a real structural regression.
const _cardCeilings = <String, int>{
  'explore': 12,
  'services': 8,
  'pricing': 12,
  'blog': 8,
  'search': 12,
  'updates': 12,
  'bookmarks': 16,
  'login': 4,
  'dashboard': 12,
  'notifications': 12,
  'my-services': 12,
  'leads': 12,
  'directory': 4,
  'pipeline': 4,
};

/// Built ListTile ceilings (directory/pipeline tiles are not Cards).
const _tileCeilings = <String, int>{
  'pricing': 12,
  'bookmarks': 16,
  'notifications': 12,
  'my-services': 12,
  'leads': 12,
  'directory': 16,
  'pipeline': 16,
};

/// Dirty-rebuild ceilings for the typing script. Measured after the
/// debounce fix (2026-12-27): services 1,188 / blog 1,319 / search
/// 559 true rebuilds for the whole script (mostly the one debounced
/// results update + entrance animations), vs 5,407 / 6,743 / 4,152
/// total dirty builds before. Ceilings sit ~35% above measured so a
/// return to per-keystroke page rebuilds fails CI.
const _typingRebuildCeilings = <String, int>{
  'services': 1600,
  'blog': 1800,
  'search': 800,
};

Future<({int frames, double wallMs})> _openUntilReady(
  WidgetTester tester,
  BenchmarkSurface surface, {
  required bool delayed,
}) async {
  // Unmount first: reusing the element tree would keep the previous
  // AsyncValue on screen and fake a zero-frame "network" open.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  final watch = Stopwatch()..start();
  await tester.pumpWidget(
    surface.build(delayed: delayed, fontFamily: 'Roboto'),
  );
  var frames = 1;
  while (find.textContaining(surface.readyText).evaluate().isEmpty &&
      frames < 90) {
    await tester.pump(const Duration(milliseconds: 16));
    frames++;
  }
  watch.stop();
  expect(
    find.textContaining(surface.readyText),
    findsWidgets,
    reason: '${surface.name}: meaningful content never rendered',
  );
  return (frames: frames, wallMs: watch.elapsedMicroseconds / 1000);
}

void main() {
  setUpAll(loadGoldenFonts);
  for (final surface in benchmarkSurfaces()) {
    testWidgets('benchmark ${surface.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final timings = FrameTimingCollector()..start();
      addTearDown(timings.stop);
      final rebuilds = RebuildCounter()..start();
      addTearDown(rebuilds.stop);

      // Cached path: provider future resolves immediately.
      final cached = await _openUntilReady(tester, surface, delayed: false);
      // Let entrance animations finish so scroll measures steady state.
      await tester.pump(const Duration(milliseconds: 700));
      final census = elementCensus(tester);
      final cards = find.byType(Card).evaluate().length;
      final tiles = find.byType(ListTile).evaluate().length;

      List<double> scrollFrames = const [];
      Map<String, Object?> scrollRebuilds = const {};
      if (surface.scrollable) {
        rebuilds.reset(tester);
        scrollFrames = await scrollScript(tester);
        scrollRebuilds = rebuilds.toJson();
      }

      List<double> typingFrames = const [];
      Map<String, Object?> typingRebuilds = const {};
      int? cardsAfterTyping;
      if (surface.typingText != null) {
        // Back to the top so the search field is reachable.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(
          surface.build(delayed: false, fontFamily: 'Roboto'),
        );
        await tester.pump(const Duration(milliseconds: 700));
        // Focus first so keyboard/focus warm-up is not billed to typing.
        await tester.tap(find.byType(TextField).first);
        await tester.pump(const Duration(milliseconds: 300));
        rebuilds.reset(tester);
        typingFrames = await typingScript(tester, surface.typingText!);
        // Debounced searches settle after the last keystroke.
        typingFrames.addAll(await pumpFrames(tester, 20));
        typingRebuilds = rebuilds.toJson();
        cardsAfterTyping = find.byType(Card).evaluate().length;
      }

      // Network-simulated path: 300 ms provider future.
      final network = await _openUntilReady(tester, surface, delayed: true);
      await tester.pump(const Duration(milliseconds: 700));

      emitResult(surface.name, {
        'fixture': surface.fixture,
        'viewport': '390x844@1x',
        'openCached': {
          'frames': cached.frames,
          'wallMs': (cached.wallMs * 100).round() / 100,
        },
        'openNetworkSim300ms': {
          'frames': network.frames,
          'wallMs': (network.wallMs * 100).round() / 100,
        },
        'elements': census,
        'cardsBuilt': cards,
        'tilesBuilt': tiles,
        'cardsAfterTyping': ?cardsAfterTyping,
        if (scrollFrames.isNotEmpty)
          'scrollPump': PerfStats(scrollFrames).toJson(),
        if (scrollRebuilds.isNotEmpty) 'scrollRebuilds': scrollRebuilds,
        if (typingFrames.isNotEmpty)
          'typingPump': PerfStats(typingFrames).toJson(),
        if (typingRebuilds.isNotEmpty) 'typingRebuilds': typingRebuilds,
        'frameTimings': timings.toJson(),
      });

      // --- CI guards: counts/ratios only, never host milliseconds. ---
      final ceiling = _cardCeilings[surface.name];
      if (ceiling != null) {
        expect(
          cards,
          lessThanOrEqualTo(ceiling),
          reason:
              '${surface.name} built $cards cards for one phone '
              'viewport (ceiling $ceiling) — list is not virtualized',
        );
      }
      final tileCeiling = _tileCeilings[surface.name];
      if (tileCeiling != null) {
        expect(
          tiles,
          lessThanOrEqualTo(tileCeiling),
          reason:
              '${surface.name} built $tiles tiles for one phone '
              'viewport (ceiling $tileCeiling) — list is not virtualized',
        );
      }
      final typingCeiling = _typingRebuildCeilings[surface.name];
      if (typingCeiling != null && typingRebuilds.isNotEmpty) {
        expect(
          typingRebuilds['total'] as int,
          lessThanOrEqualTo(typingCeiling),
          reason:
              '${surface.name} rebuilt ${typingRebuilds['total']} '
              'widgets while typing (ceiling $typingCeiling)',
        );
      }
    });
  }
}
