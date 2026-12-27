// On-device performance benchmark — the real frame-time numbers.
//
// Run on a physical phone in profile mode (one command):
//   tool/benchmark.sh device <device-id>
// which runs:
//   flutter drive --profile -d <device-id> \
//     --driver=test_driver/integration_test.dart \
//     --target=integration_test/perf_benchmark_test.dart
//
// Same surfaces/fixtures/scripts as the host suite
// (test/perf/benchmark_surfaces_test.dart), but here
// SchedulerBinding.addTimingsCallback delivers real engine
// FrameTiming build + raster durations, so the PERF_RESULT lines
// carry true avg/p50/p90/p95/worst frame times and % of frames over
// the 16.7 ms / 33.3 ms budgets. Data is injected only at the
// provider boundary (real public capture + labelled synthetic volume
// for staff/customer surfaces); nothing touches the network, so
// numbers measure rendering, not connectivity. The 300 ms delayed
// variant simulates network latency at the provider seam.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/perf/benchmark_surfaces.dart';
import '../test/perf/perf_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final surface in benchmarkSurfaces()) {
    testWidgets('device benchmark ${surface.name}', (tester) async {
      final timings = FrameTimingCollector()..start();
      addTearDown(timings.stop);
      final rebuilds = RebuildCounter()..start();
      addTearDown(rebuilds.stop);

      // Cached path: time to first meaningful content.
      var watch = Stopwatch()..start();
      await tester.pumpWidget(surface.build(delayed: false));
      var frames = 0;
      while (find.textContaining(surface.readyText).evaluate().isEmpty &&
          frames < 300) {
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
      }
      watch.stop();
      expect(find.textContaining(surface.readyText), findsWidgets);
      final cachedOpenMs = watch.elapsedMicroseconds / 1000;
      await tester.pump(const Duration(milliseconds: 700));
      final census = elementCensus(tester);
      final cards = find.byType(Card).evaluate().length;

      // Scroll/fling with real frame timings.
      Map<String, Object?> scrollTimings = const {};
      Map<String, Object?> scrollRebuilds = const {};
      if (surface.scrollable) {
        timings.reset();
        rebuilds.reset(tester);
        await scrollScript(tester, steps: 30, stepPx: 220);
        await flingScript(tester);
        await tester.pump(const Duration(milliseconds: 300));
        scrollTimings = timings.toJson();
        scrollRebuilds = rebuilds.toJson();
      }

      // Typing with real frame timings.
      Map<String, Object?> typingTimings = const {};
      Map<String, Object?> typingRebuilds = const {};
      if (surface.typingText != null) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(surface.build(delayed: false));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.tap(find.byType(TextField).first);
        await tester.pump(const Duration(milliseconds: 300));
        timings.reset();
        rebuilds.reset(tester);
        await typingScript(tester, surface.typingText!);
        await pumpFrames(tester, 30);
        typingTimings = timings.toJson();
        typingRebuilds = rebuilds.toJson();
      }

      // Network-simulated open (300 ms provider future).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      watch = Stopwatch()..start();
      await tester.pumpWidget(surface.build(delayed: true));
      frames = 0;
      while (find.textContaining(surface.readyText).evaluate().isEmpty &&
          frames < 300) {
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
      }
      watch.stop();

      emitResult(surface.name, {
        'mode': 'device-profile',
        'fixture': surface.fixture,
        'openCachedMs': (cachedOpenMs * 100).round() / 100,
        'openNetworkSim300msMs':
            (watch.elapsedMicroseconds / 1000 * 100).round() / 100,
        'elements': census,
        'cardsBuilt': cards,
        if (scrollTimings.isNotEmpty) 'scrollFrameTimings': scrollTimings,
        if (scrollRebuilds.isNotEmpty) 'scrollRebuilds': scrollRebuilds,
        if (typingTimings.isNotEmpty) 'typingFrameTimings': typingTimings,
        if (typingRebuilds.isNotEmpty) 'typingRebuilds': typingRebuilds,
      });
    });
  }
}
