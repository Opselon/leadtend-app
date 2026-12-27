// Performance benchmark harness shared by the host benchmark suite
// (test/perf/benchmark_surfaces_test.dart, runs in CI) and the on-device
// benchmark (integration_test/perf_benchmark_test.dart, profile mode).
//
// Honesty rules (see docs/PERFORMANCE.md):
//  * Host `flutter test` has no GPU/raster thread and no real vsync, so
//    FrameTiming callbacks do not fire there. Host numbers are proxies:
//    wall-clock duration of each tester.pump() (build+layout+paint of the
//    frame on the host CPU, debug build), element census, built-item
//    counts and dirty-rebuild counts. They are comparable run-to-run on
//    the same machine and catch structural regressions; they are NOT
//    device FPS.
//  * On a real device (integration_test, --profile) the same scripts
//    additionally collect real FrameTiming build/raster durations via
//    SchedulerBinding.addTimingsCallback.
//  * CI gates only on counts/ratios (built items, rebuild ceilings),
//    never on absolute host milliseconds (shared runners are noisy).
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Summary statistics over a list of millisecond samples.
final class PerfStats {
  PerfStats(List<double> samples)
    : samples = List.unmodifiable(samples),
      sorted = [...samples]..sort();

  final List<double> samples;
  final List<double> sorted;

  int get count => samples.length;
  double get avg => count == 0 ? 0 : samples.reduce((a, b) => a + b) / count;
  double get worst => count == 0 ? 0 : sorted.last;

  double percentile(double p) {
    if (count == 0) return 0;
    final index = (p / 100 * (count - 1)).round().clamp(0, count - 1);
    return sorted[index];
  }

  double get p50 => percentile(50);
  double get p90 => percentile(90);
  double get p95 => percentile(95);

  /// Percentage of samples strictly over [ms] (e.g. 16.7 / 33.3 frame
  /// budgets at 60 Hz).
  double pctOver(double ms) =>
      count == 0 ? 0 : samples.where((s) => s > ms).length / count * 100;

  Map<String, Object?> toJson() => {
    'n': count,
    'avgMs': _round(avg),
    'p50Ms': _round(p50),
    'p90Ms': _round(p90),
    'p95Ms': _round(p95),
    'worstMs': _round(worst),
    'pctOver16_7': _round(pctOver(16.7)),
    'pctOver33_3': _round(pctOver(33.3)),
  };

  static double _round(double v) => (v * 100).round() / 100;
}

/// Counts dirty-widget rebuilds (debug builds only — host tests and
/// profile-mode device runs both qualify; release does not).
final class RebuildCounter {
  final Map<String, int> byType = {};
  int total = 0;

  /// First builds of newly mounted elements (e.g. list items entering
  /// the viewport) — build cost, but not a rebuild storm. Tracked by
  /// element identity: the framework's builtOnce flag is only
  /// maintained when debugPrintRebuildDirtyWidgets is on.
  int firstBuilds = 0;
  final Set<Element> _seen = {};
  RebuildDirtyWidgetCallback? _previous;

  void start() {
    _previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      if (!_seen.add(element)) {
        total++;
      } else {
        firstBuilds++;
        _previous?.call(element, builtOnce);
        return;
      }
      final type = element.widget.runtimeType.toString();
      byType[type] = (byType[type] ?? 0) + 1;
      _previous?.call(element, builtOnce);
    };
  }

  void stop() => debugOnRebuildDirtyWidget = _previous;

  /// Zeroes counters and primes the seen-set with the current tree, so
  /// elements already mounted count as rebuilds when they go dirty.
  void reset([WidgetTester? tester]) {
    byType.clear();
    total = 0;
    firstBuilds = 0;
    _seen.clear();
    final root = tester?.binding.rootElement;
    if (root != null) {
      void visit(Element element) {
        _seen.add(element);
        element.visitChildren(visit);
      }

      visit(root);
    }
  }

  int of(String type) => byType[type] ?? 0;

  Map<String, Object?> toJson({int top = 8}) {
    final entries = byType.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {
      'total': total,
      'firstBuilds': firstBuilds,
      'top': {for (final e in entries.take(top)) e.key: e.value},
    };
  }
}

/// Collects real engine frame timings. Fires on device; stays empty in
/// the host test binding (reported as such, never faked).
final class FrameTimingCollector {
  final List<ui.FrameTiming> timings = [];

  void _onTimings(List<ui.FrameTiming> batch) => timings.addAll(batch);

  void start() => SchedulerBinding.instance.addTimingsCallback(_onTimings);
  void stop() => SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  void reset() => timings.clear();

  PerfStats get buildStats => PerfStats([
    for (final t in timings) t.buildDuration.inMicroseconds / 1000,
  ]);
  PerfStats get rasterStats => PerfStats([
    for (final t in timings) t.rasterDuration.inMicroseconds / 1000,
  ]);
  PerfStats get totalStats =>
      PerfStats([for (final t in timings) t.totalSpan.inMicroseconds / 1000]);

  Map<String, Object?> toJson() => {
    'frames': timings.length,
    if (timings.isNotEmpty) 'build': buildStats.toJson(),
    if (timings.isNotEmpty) 'raster': rasterStats.toJson(),
    if (timings.isNotEmpty) 'totalSpan': totalStats.toJson(),
  };
}

/// Total element census of the current tree (structural cost proxy).
int elementCensus(WidgetTester tester) {
  var count = 0;
  void visit(Element element) {
    count++;
    element.visitChildren(visit);
  }

  final root = tester.binding.rootElement;
  if (root != null) visit(root);
  return count;
}

/// One timed pump: wall-clock ms for build+layout+paint of the frame.
Future<double> timedPump(
  WidgetTester tester, [
  Duration step = const Duration(milliseconds: 16),
]) async {
  final watch = Stopwatch()..start();
  await tester.pump(step);
  watch.stop();
  return watch.elapsedMicroseconds / 1000;
}

/// Pumps [frames] 16 ms frames, returning per-frame wall durations.
Future<List<double>> pumpFrames(WidgetTester tester, int frames) async {
  final durations = <double>[];
  for (var i = 0; i < frames; i++) {
    durations.add(await timedPump(tester));
  }
  return durations;
}

/// Scripted scroll: drag the first vertical Scrollable up in steps,
/// pumping one frame per step. Returns per-frame wall durations.
Future<List<double>> scrollScript(
  WidgetTester tester, {
  int steps = 24,
  double stepPx = 240,
}) async {
  final scrollable = _verticalScrollable();
  final durations = <double>[];
  final gesture = await tester.startGesture(tester.getCenter(scrollable));
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(Offset(0, -stepPx));
    durations.add(await timedPump(tester));
  }
  await gesture.up();
  durations.addAll(await pumpFrames(tester, 10));
  return durations;
}

/// Scripted fling + settle frames.
Future<List<double>> flingScript(WidgetTester tester) async {
  final scrollable = _verticalScrollable();
  await tester.fling(scrollable, const Offset(0, -600), 2400);
  return pumpFrames(tester, 40);
}

/// First vertical Scrollable (chip rows are horizontal Scrollables and
/// must not be mistaken for the page list).
Finder _verticalScrollable() => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .first;

/// Types [text] into the first TextField one prefix at a time (each
/// keystroke = one frame), returning per-frame wall durations.
Future<List<double>> typingScript(WidgetTester tester, String text) async {
  final field = find.byType(TextField).first;
  final durations = <double>[];
  for (var i = 1; i <= text.length; i++) {
    await tester.enterText(field, text.substring(0, i));
    durations.add(await timedPump(tester));
  }
  return durations;
}

/// Emits one machine-readable result line. CI/tooling greps PERF_RESULT.
void emitResult(String surface, Map<String, Object?> metrics) {
  // ignore: avoid_print
  print('PERF_RESULT ${jsonEncode({'surface': surface, ...metrics})}');
}
