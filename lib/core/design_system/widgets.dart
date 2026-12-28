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
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: Listener(
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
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
            Text(
              'LeadTend',
              style: TextStyle(
                fontSize: height * 0.52,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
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
  });
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
            ),
          ),
          for (var i = 0; i < actions.length; i++) ...[
            SizedBox(width: i == 0 ? 16 : 12),
            actions[i],
          ],
        ],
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
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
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
                ?trailing,
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon,
    this.onTap,
  });
  final String label;
  final String value;
  final String? hint;
  final IconData? icon;

  /// Optional drill-down. When set the card is a real button for
  /// assistive tech and shows a chevron; when null it stays a plain
  /// read-only figure (never a fake affordance).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(LtRadius.sm),
                  ),
                  child: Icon(icon, size: 18, color: theme.colorScheme.primary),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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
            // Tabular figures: KPI values align and never jitter when
            // a live figure updates digit by digit.
            style: theme.textTheme.headlineSmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            overflow: TextOverflow.ellipsis,
          ),
          if (hint != null) ...[
            const SizedBox(height: 2),
            Text(
              hint!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
    final card = Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
    return Semantics(
      button: onTap != null,
      label: '$label: $value${hint == null ? '' : ', $hint'}',
      child: onTap == null ? card : LtPressable(child: card),
    );
  }
}

/// Responsive KPI band: 2 columns on phone, 4 on desktop.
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
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: constraints.maxWidth >= 560 ? 1.9 : 1.45,
          children: cards,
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
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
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

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.secondaryAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final Widget? secondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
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
                child: Icon(icon, size: 34, color: theme.colorScheme.primary),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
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
                mainAxisExtent: textScaledExtent(context, 214),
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
    return TextField(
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
    return Column(
      children: [
        for (final (label, value) in visible)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 150,
                  child: Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(child: SelectableText(value!)),
              ],
            ),
          ),
      ],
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
            const Icon(Icons.cloud_off_outlined, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(messageFor(fetchedAt))),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
