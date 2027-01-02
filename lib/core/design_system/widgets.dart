import 'package:flutter/services.dart';
import 'package:leadtend_app/core/design_system/charts.dart';
import 'package:leadtend_app/core/design_system/motion.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:material_ui/material_ui.dart';

/// Shared design-system widgets. Loading / empty / error states are
/// explicit everywhere; there is no fake or placeholder data.

/// Grid cell extent that grows with the user's text scale, so fixed
/// card grids do not overflow at large accessibility text sizes
/// (issue #15: services cards overflowed at 2.0x). Text itself is
/// never clamped — the container makes room for it.
double textScaledExtent(BuildContext context, double base) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  return base * (1 + (scale - 1).clamp(0, 2) * 0.8);
}

/// Whether a title-plus-actions header must stack its actions below
/// the title instead of beside it. Actions keep their natural width
/// (a button label is never squeezed), so on a narrow phone — or at
/// large accessibility text sizes, which widen every label — the
/// side-by-side row overflows (measured: the team members header
/// overflowed 18px at 1.3x and 94px at 2.0x text on a 360dp phone).
/// The comparison uses effective width: physical width divided by
/// the text scale, i.e. how much room the layout has in 1.0x-text
/// terms. Below 340 effective dp the title and its actions no
/// longer share a row honestly, so they stack.
bool headerActionsStack(BuildContext context, double maxWidth) {
  if (!maxWidth.isFinite) return false;
  final scale = MediaQuery.textScalerOf(context).scale(1);
  return maxWidth / scale < 340;
}

/// Small hero eyebrow chip. Text/icon use the high-contrast emerald
/// shade for the brightness (primary on its own tint is only
/// 3.07:1 dark / 3.45:1 light; these tokens pass 4.5:1 both ways).
class LtEyebrowChip extends StatelessWidget {
  const LtEyebrowChip({super.key, required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = theme.brightness == Brightness.dark
        ? LtColors.emeraldBright
        : LtColors.emeraldDeep;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(LtRadius.pill),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// Micro-interaction wrapper for tappable cards/tiles: a subtle press
/// scale (0.98) and desktop hover lift (1.01), transform-only so it
/// never triggers layout or repaint of siblings. It observes pointers
/// without consuming them — the child's own InkWell/button keeps
/// semantics, focus and splash. Static under reduced motion.
class LtPressable extends StatefulWidget {
  const LtPressable({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<LtPressable> createState() => _LtPressableState();
}

class _LtPressableState extends State<LtPressable> {
  bool _pressed = false;
  bool _hovered = false;

  /// Pointer/hover callbacks can still be dispatched while the widget
  /// is being unmounted (e.g. a tap that navigates away, then the
  /// pointer-up lands on the disposed state) — never setState then.
  void _update(VoidCallback change) {
    if (!mounted) return;
    setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final scale = !widget.enabled || LtMotion.reduced(context)
        ? 1.0
        : _pressed
        ? 0.98
        : _hovered
        ? 1.01
        : 1.0;
    return MouseRegion(
      onEnter: (_) => _update(() => _hovered = true),
      onExit: (_) => _update(() {
        _hovered = false;
        _pressed = false;
      }),
      child: Listener(
        onPointerDown: (_) => _update(() => _pressed = true),
        onPointerUp: (_) => _update(() => _pressed = false),
        onPointerCancel: (_) => _update(() => _pressed = false),
        child: AnimatedScale(
          scale: scale,
          duration: LtMotion.instant,
          curve: LtMotion.press,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Premium surface card: gradient lift + hairline border + soft light
/// shadow, optional tap with press feedback. Use for hero/featured
/// surfaces; plain [Card]/[SectionCard] stay for dense data.
class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(LtSpacing.cardPadding),
    this.hero = false,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  /// Emerald hero wash instead of the subtle card lift.
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(LtRadius.card);
    // DecoratedBox, not Ink: Ink paints on the nearest Material
    // ancestor, which on custom-header pages is far above the card
    // and the gradient silently never appears (golden-verified).
    final content = DecoratedBox(
      decoration: BoxDecoration(
        gradient: hero ? LtSurfaces.hero(context) : LtSurfaces.card(context),
        borderRadius: radius,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: LtSurfaces.cardShadow(context),
      ),
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                borderRadius: radius,
                // Tappable cards are keyboard stops on desktop: the
                // focus wash must be clearly visible, not a hint.
                focusColor: theme.colorScheme.primary.withValues(alpha: 0.28),
                hoverColor: theme.colorScheme.primary.withValues(alpha: 0.06),
                child: Padding(padding: padding, child: child),
              ),
            ),
    );
    return onTap == null ? content : LtPressable(child: content);
  }
}

class LtLogo extends StatelessWidget {
  const LtLogo({super.key, this.height = 36, this.showWordmark = true});
  final double height;

  /// False on narrow headers / large text scales, where the wordmark
  /// would crowd out actions; the mark alone still reads as LeadTend
  /// (semantics label unchanged).
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'LeadTend',
      image: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(height * 0.24),
            child: Image.asset(
              'assets/icon-512.png',
              height: height,
              width: height,
              // Decode at display size, not the full 512px asset:
              // the logo renders at 30-56dp everywhere.
              cacheWidth: (height * MediaQuery.devicePixelRatioOf(context))
                  .round(),
              cacheHeight: (height * MediaQuery.devicePixelRatioOf(context))
                  .round(),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(
                Icons.trending_up,
                size: height,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          if (showWordmark) ...[
            const SizedBox(width: 10),
            // Flexible so the wordmark wraps in full at large
            // accessibility text sizes instead of overflowing
            // its row on a narrow phone; never ellipsized.
            Flexible(
              child: Text(
                'LeadTend',
                style: TextStyle(
                  fontSize: height * 0.52,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.eyebrow,
  });
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Optional small caps kicker above the title (section identity,
  /// e.g. "Customer home"). Null keeps the classic header unchanged.
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null) ...[
          Text(
            eyebrow!.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 4),
        ],
        Text(title, style: theme.textTheme.headlineSmall),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (actions.isEmpty ||
              !headerActionsStack(context, constraints.maxWidth)) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: heading),
                for (var i = 0; i < actions.length; i++) ...[
                  SizedBox(width: i == 0 ? 16 : 12),
                  actions[i],
                ],
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              const SizedBox(height: 12),
              Wrap(spacing: 12, runSpacing: 8, children: actions),
            ],
          );
        },
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
    this.icon,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  /// Optional leading icon chip; null keeps the classic text header.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = Row(
      children: [
        if (icon != null) ...[
          IconChip(icon: icon!, size: 38),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacks =
                trailing != null &&
                headerActionsStack(context, constraints.maxWidth);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (stacks) ...[
                  heading,
                  const SizedBox(height: 12),
                  trailing!,
                ] else
                  Row(
                    children: [
                      Expanded(child: heading),
                      ?trailing,
                    ],
                  ),
                const SizedBox(height: 16),
                child,
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Direction of a real measured change. Callers compute it from data
/// they already hold (last month vs the month before, margin sign,
/// low-stock count) — never from a guess or a target.
enum DeltaDirection { up, down, flat }

/// A real delta shown on a KPI card: [label] is the measured change
/// in words/figures ("+12% vs last month"), [direction] its sign and
/// [goodWhenUp] whether up is good for this metric (revenue) or bad
/// (expenses, outstanding balance). Color follows good/bad, the
/// arrow follows direction, and semantics state both — color is
/// never the only signal.
final class KpiDelta {
  const KpiDelta({
    required this.label,
    required this.direction,
    this.goodWhenUp = true,
  });
  final String label;
  final DeltaDirection direction;
  final bool goodWhenUp;

  bool get isGood =>
      direction == DeltaDirection.flat ||
      (direction == DeltaDirection.up) == goodWhenUp;
}

/// Small pill rendering a [KpiDelta] (also usable standalone, e.g. a
/// low-stock warning beside a figure).
class DeltaChip extends StatelessWidget {
  const DeltaChip({super.key, required this.delta});
  final KpiDelta delta;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final flat = delta.direction == DeltaDirection.flat;
    final color = flat
        ? scheme.onSurfaceVariant
        : delta.isGood
        ? (dark ? LtColors.emerald : LtColors.emeraldDark)
        : (dark ? LtColors.red : LtColors.redDark);
    final icon = switch (delta.direction) {
      DeltaDirection.up => Icons.arrow_upward,
      DeltaDirection.down => Icons.arrow_downward,
      DeltaDirection.flat => Icons.remove,
    };
    return Semantics(
      label:
          '${delta.label}'
          '${flat
              ? ''
              : delta.isGood
              ? ', improving'
              : ', needs attention'}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(LtRadius.pill),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  delta.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Premium KPI card: gradient surface, icon chip, tabular value and
/// an optional real [delta], [sparkline] series or [footer] (e.g. a
/// completion meter). Everything optional renders only when the
/// caller holds real data for it — an absent delta stays absent.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon,
    this.onTap,
    this.delta,
    this.sparkline,
    this.sparklineLabel,
    this.footer,
  });
  final String label;
  final String value;
  final String? hint;
  final IconData? icon;

  /// Optional drill-down. When set the card is a real button for
  /// assistive tech and shows a chevron; when null it stays a plain
  /// read-only figure (never a fake affordance).
  final VoidCallback? onTap;

  /// Measured change, computed by the caller from real data.
  final KpiDelta? delta;

  /// Real series for the trend line (needs >= 2 points to render).
  final List<double>? sparkline;

  /// Words for the series, e.g. "Monthly order value, last 6 months".
  final String? sparklineLabel;

  /// Extra real-data row pinned to the card foot (progress meter…).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasSparkline = (sparkline?.length ?? 0) >= 2;
    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // In a fixed-extent grid the foot row pins to the bottom so
          // plain and rich cards align; standalone the card hugs its
          // content instead of stretching.
          final bounded = constraints.maxHeight.isFinite;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (icon != null) ...[
                    IconChip(icon: icon!, size: 30),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        letterSpacing: 0.2,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onTap != null)
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                // Tabular figures: KPI values align and never jitter
                // when a live figure updates digit by digit.
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                overflow: TextOverflow.ellipsis,
              ),
              if (hasSparkline) ...[
                const SizedBox(height: 8),
                Sparkline(
                  values: sparkline!,
                  semanticLabel: sparklineLabel ?? '$label trend',
                  height: 30,
                ),
              ],
              if (bounded) const Spacer(),
              if (delta != null || hint != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (delta != null) ...[
                      Flexible(child: DeltaChip(delta: delta!)),
                      if (hint != null) const SizedBox(width: 8),
                    ],
                    if (hint != null)
                      Expanded(
                        child: Text(
                          hint!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ],
              if (footer != null) ...[const SizedBox(height: 10), footer!],
            ],
          );
        },
      ),
    );
    final card = PremiumCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: content,
    );
    return Semantics(
      button: onTap != null,
      label:
          '$label: $value'
          '${delta == null ? '' : ', ${delta!.label}'}'
          '${hint == null ? '' : ', $hint'}'
          '${hasSparkline ? '. ${sparklineLabel ?? '$label trend'}' : ''}',
      // Children excluded: the composed label above is the one
      // announcement, not label + every inner text merged.
      child: ExcludeSemantics(child: card),
    );
  }
}

/// Responsive KPI band: 2 columns on phone, 4 on desktop. Fixed
/// text-scaled extent (not aspect ratio) so rich cards with a
/// sparkline/footer and plain cards share one aligned row height
/// and 2x text makes room instead of overflowing.
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.cards});
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 560
            ? 3
            : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: textScaledExtent(
              context,
              constraints.maxWidth >= 560 ? 176 : 172,
            ),
          ),
          itemCount: cards.length,
          itemBuilder: (_, i) => cards[i],
        );
      },
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});
  final String? status;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(LtRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Status dot: state reads at a glance, color is never the
          // only signal (the label text stays).
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              // Labels containing digits (versions, discounts) are shown
              // verbatim; only snake_case status words are humanized.
              (status ?? '').contains(RegExp(r'[0-9]'))
                  ? status!
                  : Fmt.humanize(status),
              style: TextStyle(
                // Tint-safe shade: base status colour on its own
                // 14% tint is below 4.5:1 for 12px text.
                color: statusTextColor(context, status),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Non-interactive label tag (API-key scopes, webhook event types).
/// Deliberately NOT a Chip: chips look tappable and pollute TalkBack
/// traversal with dead stops. Plain pill, text carries the meaning.
class LtTag extends StatelessWidget {
  const LtTag({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(LtRadius.pill),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.secondaryAction,
    this.compact = false,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final Widget? secondaryAction;

  /// True inside a card/section, where the full-page ring + padding
  /// would dwarf the surrounding content.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Scrollable: at large text on a phone-height viewport the
    // ring + title + message + actions exceed the available
    // height and must scroll instead of overflowing.
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: EdgeInsets.all(compact ? 20 : 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: compact ? 58 : 76,
                  height: compact ? 58 : 76,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.primary.withValues(alpha: 0.20),
                        theme.colorScheme.primary.withValues(alpha: 0.06),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: compact ? 27 : 34,
                    color: theme.colorScheme.primary,
                  ),
                ),
                SizedBox(height: compact ? 14 : 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: compact
                      ? theme.textTheme.titleMedium
                      : theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (action != null) ...[const SizedBox(height: 20), action!],
                if (secondaryAction != null) ...[
                  const SizedBox(height: 12),
                  secondaryAction!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.failure, this.onRetry});
  final Failure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isForbidden = failure is ForbiddenFailure;
    return EmptyState(
      icon: isForbidden ? Icons.lock_outline : Icons.cloud_off_outlined,
      title: isForbidden ? 'No access' : 'Could not load',
      message: failure.message,
      action: onRetry == null
          ? null
          : FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.label = 'Loading…'});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: label,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Animated shimmer sweep over a placeholder shape. Honest loading only:
/// it never renders invented content. Static under reduced motion.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LtMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHighest.withValues(alpha: 0.55);
    final highlight = scheme.onSurface.withValues(alpha: 0.10);
    // Isolated layer: the per-frame shader sweep repaints only the
    // skeleton, never the page around it.
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment(-1.5 + 3 * t, 0),
              end: Alignment(-0.5 + 3 * t, 0),
              colors: [base, highlight, base],
            ).createShader(bounds),
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = 8});
  final double height;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Skeleton placeholder rows while a list loads.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 5, this.shrinkWrap = false});
  final int rows;

  /// True when embedded in a card/column instead of filling the page.
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: Shimmer(
        child: ListView.builder(
          shrinkWrap: shrinkWrap,
          physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
          padding: shrinkWrap ? EdgeInsets.zero : const EdgeInsets.all(20),
          itemCount: rows,
          itemBuilder: (_, _) => const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: SkeletonBox(height: 76, radius: LtRadius.card),
          ),
        ),
      ),
    );
  }
}

/// Skeleton card grid matching the services catalog layout.
class SkeletonCardGrid extends StatelessWidget {
  const SkeletonCardGrid({super.key, this.cards = 6});
  final int cards;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: Shimmer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1000
                ? 3
                : constraints.maxWidth >= 640
                ? 2
                : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                mainAxisExtent: textScaledExtent(context, 228),
              ),
              itemCount: cards,
              itemBuilder: (_, _) => const Padding(
                padding: EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(height: 14, width: 90),
                    SizedBox(height: 14),
                    SkeletonBox(height: 20),
                    SizedBox(height: 8),
                    SkeletonBox(height: 14),
                    SizedBox(height: 8),
                    SkeletonBox(height: 14, width: 160),
                    Spacer(),
                    SkeletonBox(height: 22, width: 110),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Inline notice (info / error / success) used by auth and public screens.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    required this.message,
    this.isError = false,
    this.isSuccess = false,
  });
  final String message;
  final bool isError;
  final bool isSuccess;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isError ? scheme.error : scheme.primary;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(LtRadius.control),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError
                  ? Icons.error_outline
                  : isSuccess
                  ? Icons.check_circle_outline
                  : Icons.info_outline,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}

/// Password strength meter: 4 segments + label. [score] is 0..4 from the
/// auth domain rules; color comes from status tokens, never raw values.
class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({
    super.key,
    required this.score,
    required this.label,
  });
  final int score;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final color = switch (score) {
      0 || 1 => dark ? LtColors.red : LtColors.redDark,
      2 => dark ? LtColors.amber : LtColors.amberDark,
      _ => scheme.primary,
    };
    return Semantics(
      label: 'Password strength: $label',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                Expanded(
                  child: AnimatedContainer(
                    duration: LtMotion.fast,
                    height: 5,
                    decoration: BoxDecoration(
                      color: i < score ? color : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(LtRadius.pill),
                    ),
                  ),
                ),
                if (i < 3) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
  });
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(_sync);
  }

  void _sync() {
    final has = _controller.text.isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
  }

  @override
  void dispose() {
    _controller.removeListener(_sync);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      // Esc clears a non-empty search (desktop convention) and keeps
      // focus in the field; with no text it propagates so a dialog or
      // sheet around the field can still dismiss on Esc.
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape &&
            _controller.text.isNotEmpty) {
          _controller.clear();
          widget.onChanged('');
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TextField(
        controller: _controller,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: const Icon(Icons.search),
          isDense: true,
          constraints: const BoxConstraints(minHeight: 52),
          suffixIcon: _hasText
              ? IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () {
                    _controller.clear();
                    widget.onChanged('');
                  },
                )
              : null,
        ),
      ),
    );
  }
}

/// Key/value detail rows; null values are omitted, never invented.
class DetailRows extends StatelessWidget {
  const DetailRows({super.key, required this.rows});
  final List<(String, String?)> rows;

  @override
  Widget build(BuildContext context) {
    final visible = rows
        .where((r) => r.$2 != null && r.$2!.isNotEmpty)
        .toList();
    if (visible.isEmpty) {
      return const Text('No details available.');
    }
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // The fixed 150dp label column leaves too little room for
        // the value on a narrow phone at large text sizes; stack
        // label above value there instead of squeezing both.
        final stacks = headerActionsStack(context, constraints.maxWidth);
        // SelectionArea keeps values copyable without each value
        // becoming its own read-only text field: a SelectableText
        // value like "Yes" is a 34x27dp tap target, below the 48dp
        // accessibility guideline (measured on the profile page).
        return SelectionArea(
          child: Column(
            children: [
              for (var i = 0; i < visible.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, color: theme.colorScheme.outlineVariant),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: stacks
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              visible[i].$1,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              visible[i].$2!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 150,
                              child: Text(
                                visible[i].$1,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                visible[i].$2!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Centered, max-width page body for desktop readability.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child, this.maxWidth = 1180});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Honest staleness label for offline-cached data (issue #14). Shown
/// whenever a screen renders last-known data instead of a live fetch;
/// cached data is never presented as live.
class StaleDataBanner extends StatelessWidget {
  const StaleDataBanner({super.key, required this.fetchedAt, this.onRetry});

  final DateTime fetchedAt;
  final VoidCallback? onRetry;

  /// e.g. "Offline — showing data from Dec 27, 2026 2:30 PM (3 hours ago)".
  static String messageFor(DateTime fetchedAt, {DateTime? now}) {
    final age = (now ?? DateTime.now()).difference(fetchedAt);
    final String ageLabel;
    if (age.inMinutes < 1) {
      ageLabel = 'just now';
    } else if (age.inMinutes < 60) {
      ageLabel = '${age.inMinutes} min ago';
    } else if (age.inHours < 24) {
      ageLabel = age.inHours == 1 ? '1 hour ago' : '${age.inHours} hours ago';
    } else {
      ageLabel = age.inDays == 1 ? '1 day ago' : '${age.inDays} days ago';
    }
    return 'Offline — showing data from ${Fmt.dateTime(fetchedAt)} '
        '($ageLabel). It may be out of date.';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(LtRadius.control),
        ),
        child: Row(
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 20,
              color: Theme.of(context).colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                messageFor(fetchedAt),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

/// Gradient icon chip: the one leading-icon treatment for KPI cards,
/// list cards, hub tiles and section headers, so every surface scans
/// as the same product. Decorative — the adjacent label carries the
/// meaning for assistive tech.
class IconChip extends StatelessWidget {
  const IconChip({super.key, required this.icon, this.size = 42, this.color});
  final IconData icon;
  final double size;

  /// Accent override (status-colored rows); defaults to brand primary.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.primary;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.22),
              accent.withValues(alpha: 0.08),
            ],
          ),
          borderRadius: BorderRadius.circular(size * 0.32),
          border: Border.all(color: accent.withValues(alpha: 0.30)),
        ),
        child: Icon(icon, color: accent, size: size * 0.52),
      ),
    );
  }
}

/// Section heading outside a card: emerald accent tick, title,
/// optional subtitle and trailing action. The rhythm unit between
/// card groups on dashboard/hub/list pages.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.eyebrow,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Optional small-caps kicker above the title.
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 4,
          height: eyebrow == null ? 26 : 38,
          margin: const EdgeInsets.only(right: 12, top: 2),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(LtRadius.pill),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null)
                Text(
                  eyebrow!.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              Text(title, style: theme.textTheme.titleLarge),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    if (trailing == null) return heading;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!headerActionsStack(context, constraints.maxWidth)) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: heading),
              trailing!,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading,
            const SizedBox(height: 12),
            Padding(padding: const EdgeInsets.only(left: 16), child: trailing!),
          ],
        );
      },
    );
  }
}

/// Premium tappable list row card: icon chip, title, subtitle and a
/// trailing slot (status chip, price, date) with press feedback.
/// One row treatment for orders, services, billing, bookings,
/// support channels, releases and recommendations. Minimum height
/// keeps the whole row a comfortable >=48dp target at any text size.
class LtListCard extends StatelessWidget {
  const LtListCard({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.trailing,
    this.onTap,
    this.semanticLabel,
    this.showChevron = true,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Overrides the composed "title. subtitle" button label.
  final String? semanticLabel;

  /// Chevron only when [onTap] is set; hide it when [trailing]
  /// already carries the affordance (external-link icon, price).
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          if (icon != null) ...[
            IconChip(icon: icon!, color: iconColor),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            // Flexible so a wide status chip / price column shrinks
            // (its text ellipsizes) instead of overflowing the row
            // at large text scales.
            Flexible(
              child: Align(alignment: Alignment.centerRight, child: trailing),
            ),
          ],
          if (onTap != null && showChevron) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );
    final card = PremiumCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      onTap: onTap,
      child: row,
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      label: semanticLabel ?? (subtitle == null ? title : '$title. $subtitle'),
      explicitChildNodes: true,
      child: card,
    );
  }
}

/// Quick-action tile for dashboard/hub grids: icon chip, label and a
/// one-line hint. A real button with press feedback; the grid cell
/// extent is the caller's (text-scaled) choice.
class LtActionTile extends StatelessWidget {
  const LtActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.hint,
  });
  final IconData icon;
  final String label;
  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: hint == null ? label : '$label. $hint',
      child: ExcludeSemantics(
        child: PremiumCard(
          padding: const EdgeInsets.all(14),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconChip(icon: icon, size: 38),
              const SizedBox(height: 10),
              Text(
                label,
                style: theme.textTheme.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (hint != null)
                Text(
                  hint!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Price presentation: tabular amount with an optional muted period
/// or qualifier ("per month", "from"). The amount string is exactly
/// what the backend published / the formatter produced — this widget
/// only styles it, it never computes a price.
class PriceText extends StatelessWidget {
  const PriceText({
    super.key,
    required this.amount,
    this.period,
    this.large = false,
  });
  final String amount;
  final String? period;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amountStyle =
        (large ? theme.textTheme.headlineSmall : theme.textTheme.titleMedium)
            ?.copyWith(
              color: theme.colorScheme.primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            );
    if (period == null || period!.isEmpty) {
      return Text(amount, style: amountStyle, overflow: TextOverflow.ellipsis);
    }
    return RichText(
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: amountStyle,
        children: [
          TextSpan(text: amount),
          TextSpan(
            text: '  $period',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Labeled progress meter with tabular percent: profile/business
/// completion and health-score breakdown rows. [percent] is the real
/// server figure; null renders an honest em dash and an empty track,
/// never a guessed fill.
class ProgressMeter extends StatelessWidget {
  const ProgressMeter({
    super.key,
    required this.label,
    required this.percent,
    this.caption,
    this.trailing,
  });
  final String label;
  final num? percent;
  final String? caption;

  /// Optional end-of-row figure (e.g. "8/10 points") replacing the %.
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = percent == null
        ? 0.0
        : (percent! / 100).clamp(0.0, 1.0).toDouble();
    return Semantics(
      label:
          '$label: ${percent == null ? 'unknown' : '${percent!.round()} percent'}'
          '${caption == null ? '' : '. $caption'}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  trailing ?? (percent == null ? '—' : '${percent!.round()}%'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: value,
              minHeight: 8,
              borderRadius: BorderRadius.circular(LtRadius.pill),
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
            if (caption != null) ...[
              const SizedBox(height: 4),
              Text(
                caption!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Skeleton KPI band matching [KpiGrid] geometry, so the dashboard
/// does not jump when figures land. Honest loading only.
class SkeletonKpiGrid extends StatelessWidget {
  const SkeletonKpiGrid({super.key, this.cards = 4});
  final int cards;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: Shimmer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 560
                ? 3
                : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: textScaledExtent(
                  context,
                  constraints.maxWidth >= 560 ? 176 : 172,
                ),
              ),
              itemCount: cards,
              itemBuilder: (_, _) => const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SkeletonBox(height: 30, width: 30, radius: 10),
                        SizedBox(width: 10),
                        SkeletonBox(height: 14, width: 80),
                      ],
                    ),
                    SizedBox(height: 14),
                    SkeletonBox(height: 26, width: 110),
                    Spacer(),
                    SkeletonBox(height: 14, width: 90),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Pull-to-refresh with the brand treatment and an explicit
/// semantics label, so every list page offers the same affordance
/// (and screen-reader users hear what the gesture does).
class LtRefresh extends StatelessWidget {
  const LtRefresh({super.key, required this.onRefresh, required this.child});
  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: scheme.primary,
      backgroundColor: scheme.surface,
      displacement: 28,
      semanticsLabel: 'Pull to refresh',
      child: child,
    );
  }
}

/// Bulk-edit outcome dialog: shows the server's exact
/// per-item verdicts. On a dry run nothing was written yet and
/// the dialog offers Apply (returns true); when validation
/// failed for any item the server applied nothing and only
/// Close is offered. Item messages are verbatim from the server.
Future<bool> showBulkEditOutcomeDialog(
  BuildContext context, {
  required String title,
  required int selectedCount,
  required bool dryRun,
  required bool applied,
  required int updated,
  required List<({String id, String status, String? message})> results,
  Map<String, String> labels = const {},
}) async {
  final errors = results.where((r) => r.status == 'error').toList();
  final canApply = dryRun && errors.isEmpty;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dryRun
                    ? errors.isEmpty
                          ? 'Preview only — nothing has changed yet. '
                                'All $selectedCount selected record(s) '
                                'can be updated.'
                          : 'Preview only — nothing has changed. '
                                '${errors.length} of $selectedCount '
                                'record(s) would fail, so the whole '
                                'edit would be refused.'
                    : applied
                    ? 'Updated $updated of $selectedCount record(s).'
                    : 'Nothing was changed: ${errors.length} of '
                          '$selectedCount record(s) failed validation, '
                          'so the server refused the whole edit.',
              ),
              if (errors.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final error in errors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '${labels[error.id] ?? error.id}: '
                      '${error.message ?? 'Validation failed.'}',
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(canApply ? 'Cancel' : 'Close'),
        ),
        if (canApply)
          FilledButton(
            key: const Key('bulk-edit-apply'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Apply changes'),
          ),
      ],
    ),
  );
  return confirmed ?? false;
}
