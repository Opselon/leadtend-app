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
    return Semantics(
      label: slices.map((s) => '${s.label} ${s.value.toInt()}').join(', '),
      child: Row(
        children: [
          SizedBox(
            width: size,
            height: size,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _DonutPainter(slices, total, palette),
                child: Center(
                  child: Text(
                    '${total.toInt()}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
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
                            color:
                                slices[i].color ?? palette[i % palette.length],
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            slices[i].label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${slices[i].value.toInt()} '
                          '(${(slices[i].value / total * 100).toStringAsFixed(0)}%)',
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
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
      ..strokeCap = StrokeCap.butt;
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
    return Semantics(
      label: points.map((p) => '${p.label} ${p.value}').join(', '),
      child: SizedBox(
        height: height,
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
                        style: theme.textTheme.labelSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: math.max(
                          4,
                          (height - 52) * (point.value / maxValue),
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.85,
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
    final theme = Theme.of(context);
    final palette = _palette(context);
    return Column(
      children: [
        for (var i = 0; i < slices.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 130,
                  child: Text(
                    slices[i].label,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: maxValue == 0 ? 0 : slices[i].value / maxValue,
                      minHeight: 14,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                      color: slices[i].color ?? palette[i % palette.length],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text('${slices[i].value.toInt()}'),
              ],
            ),
          ),
      ],
    );
  }
}
