import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// In-app text-size factor composed with the platform scaler.
/// Multiplying the platform's own curve (instead of sampling
/// scale(1) into a linear scaler) preserves Android 14+
/// nonlinear accessibility scaling at every font size.
final class LtMultipliedTextScaler extends TextScaler {
  const LtMultipliedTextScaler(this.base, this.factor) : assert(factor >= 0);
  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => base.scale(1) * factor;

  @override
  bool operator ==(Object other) =>
      other is LtMultipliedTextScaler &&
      other.base == base &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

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

  /// Press feedback: quick settle with a hint of overshoot. Never used
  /// for layout movement, only transform/opacity micro-interactions.
  static const Curve press = Curves.easeOutBack;

  /// Per-item delay for staggered entrances (capped in FadeSlideIn).
  static const Duration stagger = Duration(milliseconds: 45);

  /// True when the user asked the platform to reduce motion. Every
  /// animated component checks this and renders its final state.
  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// [duration] collapsed to zero under reduced motion.
  static Duration duration(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}

/// 4pt spacing scale. Page gutters stay [page] on phone; wide layouts
/// center content instead of stretching padding.
abstract final class LtSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
  static const double xxxl = 40;
  static const double page = 20;
  static const double cardPadding = 20;
  static const double sectionGap = 28;
}

abstract final class LtRadius {
  static const double sm = 10;
  static const double control = 14;
  static const double card = 18;
  static const double lg = 22;
  static const double sheet = 24;
  static const double pill = 999;
}

/// Elevation steps. Dark graphite surfaces separate by border + tint,
/// not shadow; light surfaces use one soft step. Values feed
/// Material elevation and the premium-card shadow helper.
abstract final class LtElevation {
  static const double flat = 0;
  static const double card = 1;
  static const double raised = 3;
  static const double overlay = 8;
}

/// Minimum interactive target (WCAG 2.5.8 / Material). Icon buttons,
/// chips and tiles pad their hit area to at least this, even when the
/// visual glyph is smaller.
abstract final class LtTouch {
  static const double minTarget = 48;
  static const double buttonHeight = 52;
}

/// Layout breakpoints shared by shell and page grids: phone gets the
/// bottom bar, [rail] the navigation rail, [wide] the sidebar.
abstract final class LtBreakpoints {
  static const double rail = 640;
  static const double wide = 900;
  static const double contentMax = 1180;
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
