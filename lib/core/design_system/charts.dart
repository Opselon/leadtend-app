import 'dart:math' as math;

import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Charts drawn with CustomPainter from real backend data only.

final class ChartSlice {
  const ChartSlice({required this.label, required this.value, this.color});
  final String label;
  final double value;
  final Color? color;
}

const _paletteDark = [
  LtColors.emerald,
  LtColors.blue,
  LtColors.amber,
  LtColors.violet,
  LtColors.red,
  Color(0xFF2DD4BF),
  Color(0xFFF472B6),
];

/// Light-surface palette: bright tokens fail 3:1 graphical contrast on
/// white, so light theme uses the dark counterparts (test/a11y).
const _paletteLight = [
  LtColors.emeraldDark,
  LtColors.blueDark,
  LtColors.amberDark,
  LtColors.violetDark,
  LtColors.redDark,
  Color(0xFF0F766E),
  Color(0xFFBE185D),
];

List<Color> _palette(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? _paletteDark
    : _paletteLight;

class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.slices, this.size = 150});
  final List<ChartSlice> slices;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) {
      return const Text('No data yet.');
    }
    final theme = Theme.of(context);
    final chart = SizedBox(
      width: size,
      height: size,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _DonutPainter(slices, total, palette),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${total.toInt()}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  'total',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < slices.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: slices[i].color ?? palette[i % palette.length],
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(slices[i].label, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${slices[i].value.toInt()} '
                    '(${(slices[i].value / total * 100).toStringAsFixed(0)}%)',
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    return Semantics(
      label: slices.map((s) => '${s.label} ${s.value.toInt()}').join(', '),
      // Narrow surfaces (360dp phones, large text) cannot fit the
      // fixed-size donut beside its legend: the legend value text
      // alone overflowed. Stack the legend under the chart instead
      // of shrinking or clamping any text.
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 410) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(child: chart),
                const SizedBox(height: 12),
                legend,
              ],
            );
          }
          return Row(
            children: [
              chart,
              const SizedBox(width: 16),
              Expanded(child: legend),
            ],
          );
        },
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.total, this.palette);
  final List<ChartSlice> slices;
  final double total;
  final List<Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.16;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      // Rounded segment ends read as one premium ring; the small
      // sweep gap below keeps adjacent slices distinguishable.
      ..strokeCap = StrokeCap.round;
    var start = -math.pi / 2;
    for (var i = 0; i < slices.length; i++) {
      final sweep = slices[i].value / total * math.pi * 2;
      paint.color = slices[i].color ?? palette[i % palette.length];
      canvas.drawArc(
        rect.deflate(stroke / 2),
        start,
        sweep - 0.02,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) {
    if (old.total != total || old.palette != palette) return true;
    if (old.slices.length != slices.length) return true;
    for (var i = 0; i < slices.length; i++) {
      final a = old.slices[i];
      final b = slices[i];
      if (a.label != b.label || a.value != b.value || a.color != b.color) {
        return true;
      }
    }
    return false;
  }
}

final class BarPoint {
  const BarPoint({required this.label, required this.value});
  final String label;
  final double value;
}

class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.points,
    this.height = 170,
    this.valueFormatter,
  });
  final List<BarPoint> points;
  final double height;
  final String Function(double value)? valueFormatter;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty || points.every((p) => p.value <= 0)) {
      return const Text('No data yet.');
    }
    final maxValue = points.map((p) => p.value).reduce(math.max);
    final theme = Theme.of(context);
    // The value and axis labels above/below each bar grow with the
    // accessibility text size while the bar area stays fixed, so
    // the chart box grows by the labels' extra height instead of
    // overflowing (measured 21px at 2.0x text).
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final effectiveHeight = height + 36 * (textScale - 1).clamp(0, 2);
    return Semantics(
      label: points.map((p) => '${p.label} ${p.value}').join(', '),
      child: SizedBox(
        height: effectiveHeight,
        child: Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final point in points)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              valueFormatter?.call(point.value) ??
                                  point.value.toInt().toString(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                // The peak month is the one figure a
                                // reader scans for; weight it, never
                                // recolor the data into a claim.
                                fontWeight: point.value == maxValue
                                    ? FontWeight.w700
                                    : null,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: math.max(
                                4,
                                (height - 56) * (point.value / maxValue),
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    theme.colorScheme.primary,
                                    theme.colorScheme.primary.withValues(
                                      alpha: point.value == maxValue
                                          ? 0.55
                                          : 0.35,
                                    ),
                                  ],
                                ),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(6),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              point.label,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Hairline baseline anchors the bars to their axis.
            Container(height: 1, color: theme.colorScheme.outlineVariant),
          ],
        ),
      ),
    );
  }
}

/// Horizontal funnel / ranked bars.
class RankedBars extends StatelessWidget {
  const RankedBars({super.key, required this.slices});
  final List<ChartSlice> slices;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return const Text('No data yet.');
    final maxValue = slices.map((s) => s.value).reduce(math.max);
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);
    final theme = Theme.of(context);
    final palette = _palette(context);
    Widget bar(int i) => ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: maxValue == 0 ? 0 : slices[i].value / maxValue,
        minHeight: 14,
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        color: slices[i].color ?? palette[i % palette.length],
      ),
    );
    Widget valueText(int i) => Text(
      total <= 0
          ? '${slices[i].value.toInt()}'
          : '${slices[i].value.toInt()} '
                '(${(slices[i].value / total * 100).toStringAsFixed(0)}%)',
      textAlign: TextAlign.end,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Semantics(
      label: slices.map((s) => '${s.label} ${s.value.toInt()}').join(', '),
      // Narrow surfaces cannot fit the fixed label column, the bar
      // and the value side by side at large text sizes. Stack label
      // and value above a full-width bar instead of clamping text.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 400;
          return Column(
            children: [
              for (var i = 0; i < slices.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: narrow
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    slices[i].label,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(child: valueText(i)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            bar(i),
                          ],
                        )
                      : Row(
                          children: [
                            SizedBox(
                              width: 130,
                              child: Text(
                                slices[i].label,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            Expanded(child: bar(i)),
                            const SizedBox(width: 10),
                            Flexible(child: valueText(i)),
                          ],
                        ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Compact trend line for a KPI card, drawn only from a real series
/// the caller already holds (e.g. monthly spend). Fewer than two
/// points renders nothing — a single figure is not a trend, and the
/// card must not imply one. The area wash + end dot keep the latest
/// value findable at card size; [semanticLabel] states the series in
/// words for assistive tech (the painter itself is decorative).
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    required this.semanticLabel,
    this.height = 36,
    this.color,
  });
  final List<double> values;
  final String semanticLabel;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return const SizedBox.shrink();
    final line = color ?? Theme.of(context).colorScheme.primary;
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: RepaintBoundary(
            child: CustomPaint(painter: _SparklinePainter(values, line)),
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final range = maxValue - minValue;
    // Flat series: a centered line, not a fake slope. Padding keeps
    // the stroke and end dot inside the card at the extremes.
    const pad = 3.0;
    final usableHeight = size.height - pad * 2;
    Offset pointAt(int i) {
      final x = size.width * i / (values.length - 1);
      final t = range == 0 ? 0.5 : (values[i] - minValue) / range;
      return Offset(x, pad + usableHeight * (1 - t));
    }

    final points = [for (var i = 0; i < values.length; i++) pointAt(i)];
    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      linePath.lineTo(point.dx, point.dy);
    }
    final areaPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.28),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    // Latest value marker: filled dot with a surface-colored ring so
    // it stays legible where the line meets the area wash.
    canvas.drawCircle(points.last, 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) {
    if (old.color != color || old.values.length != values.length) {
      return true;
    }
    for (var i = 0; i < values.length; i++) {
      if (old.values[i] != values[i]) return true;
    }
    return false;
  }
}
