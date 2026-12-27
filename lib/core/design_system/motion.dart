import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Motion + spacing + radius tokens. Every animation in the app uses these
/// durations/curves so movement feels like one product, and every screen
/// respects the platform "reduce motion" setting.
abstract final class LtMotion {
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 320);
  static const Duration slow = Duration(milliseconds: 520);
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve standard = Curves.easeInOutCubic;

  /// True when the user asked the platform to reduce motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

abstract final class LtSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
  static const double page = 20;
}

abstract final class LtRadius {
  static const double control = 14;
  static const double card = 18;
  static const double sheet = 24;
  static const double pill = 999;
}

/// Subtle entrance: fade + 12px rise, staggered by [index]. Disabled
/// entirely under reduced motion. Used on public screens and lists;
/// never blocks interaction (content is tappable while animating).
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = LtMotion.medium,
  });
  final Widget child;
  final int index;
  final Duration duration;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: LtMotion.enter,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.04),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: LtMotion.enter));

  Timer? _startTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LtMotion.reduced(context)) {
      _startTimer?.cancel();
      _controller.value = 1;
    } else if (_controller.status == AnimationStatus.dismissed &&
        _startTimer == null) {
      final delay = Duration(milliseconds: 45 * widget.index.clamp(0, 8));
      _startTimer = Timer(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Opacity/transform only, isolated in its own layer so the entrance
    // never repaints siblings.
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _fade,
        child: SlideTransition(position: _slide, child: widget.child),
      ),
    );
  }
}

/// Page transition for the whole app: gentle fade + rise, no zoom/scale
/// theatrics. Applied via ThemeData.pageTransitionsTheme.
class LtPageTransitionsBuilder extends PageTransitionsBuilder {
  const LtPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (LtMotion.reduced(context)) return child;
    final curved = CurvedAnimation(parent: animation, curve: LtMotion.enter);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
