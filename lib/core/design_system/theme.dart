import 'package:flutter/services.dart';
import 'package:leadtend_app/core/design_system/motion.dart';
import 'package:material_ui/material_ui.dart';

/// LeadTend design tokens, matching leadtend.tech: dark graphite surfaces,
/// mist text, emerald accent. Widgets consume Theme.of(context) only.
abstract final class LtColors {
  static const graphite900 = Color(0xFF0A0C0E);
  static const graphite800 = Color(0xFF101315);
  static const graphite700 = Color(0xFF15191D);
  static const graphite600 = Color(0xFF1B2026);
  static const graphite500 = Color(0xFF262D35);
  static const graphite400 = Color(0xFF39434E);
  static const mist100 = Color(0xFFE8EDF1);
  static const mist300 = Color(0xFFB9C4CE);
  static const mist500 = Color(0xFF93A3B1);
  static const mist600 = Color(0xFF8496A5);
  static const emerald = Color(0xFF10B981);
  static const emeraldDark = Color(0xFF047857);
  // Emerald text ON an emerald tint (hero eyebrow chip): the base
  // emerald/emeraldDark on their own 0.14-alpha tint over the hero
  // wash measure only 3.07:1 (dark) / 3.45:1 (light). These shades
  // measure >=5.1:1 (dark) / >=4.8:1 (light) on that chip.
  static const emeraldBright = Color(0xFF6EE7B7);
  static const emeraldDeep = Color(0xFF065F46);
  static const amber = Color(0xFFF59E0B);
  static const red = Color(0xFFEF4444);
  static const blue = Color(0xFF38BDF8);
  static const violet = Color(0xFFA78BFA);
  // Light-theme counterparts: the bright tokens above are tuned for dark
  // surfaces and fail WCAG text contrast on white (amber 2.15:1). These
  // all pass >=4.5:1 on white; verified in test/a11y.
  static const amberDark = Color(0xFFB45309);
  static const redDark = Color(0xFFB91C1C);
  static const blueDark = Color(0xFF0369A1);
  static const violetDark = Color(0xFF6D28D9);
  // Tint-safe status text shades: status colour on a 14% tint of
  // itself measured 4.09-4.49:1 (below WCAG 4.5:1 for 12px chip
  // text). These pass >=4.5:1 on their tints; verified in test/a11y.
  static const amberBright = Color(0xFFFCD34D);
  static const redBright = Color(0xFFFCA5A5);
  static const blueBright = Color(0xFF7DD3FC);
  static const amberDeep = Color(0xFF92400E);
  static const redDeep = Color(0xFF991B1B);
  static const blueDeep = Color(0xFF075985);
  // Scaffold backgrounds (also painted behind the transparent
  // system bars by the app frame).
  static const paper = Color(0xFFF4F7F5);
}

/// Gradient surface helpers: the graphite/emerald brand depth used by
/// hero and premium cards. Colors always derive from the active
/// [ColorScheme], so light and dark stay readable by construction.
abstract final class LtSurfaces {
  /// Hero wash: emerald-tinted top-left settling into the card surface.
  static LinearGradient hero(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LinearGradient(
      colors: [
        scheme.primary.withValues(
          alpha: scheme.brightness == Brightness.dark ? 0.36 : 0.20,
        ),
        scheme.surface,
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0, 0.9],
    );
  }

  /// Subtle vertical lift for premium cards (barely-there top light).
  static LinearGradient card(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.cardTheme.color ?? theme.colorScheme.surface;
    return LinearGradient(
      colors: [
        Color.alphaBlend(
          theme.colorScheme.primary.withValues(alpha: 0.05),
          base,
        ),
        base,
      ],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
  }

  /// Soft shadow under a premium card; dark surfaces separate by
  /// border instead, so this is transparent there.
  static List<BoxShadow> cardShadow(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) return const [];
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.06),
        blurRadius: 18,
        offset: const Offset(0, 6),
      ),
    ];
  }
}

abstract final class LtTheme {
  /// Edge-to-edge system bars: fully transparent so the app surface
  /// shows through, with icon brightness flipped against the theme so
  /// clock/battery/gesture pill stay readable in light and dark.
  static SystemUiOverlayStyle overlayStyle(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: dark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );
  }

  static ThemeData dark() {
    // Every role is specified: unspecified roles fall back to
    // Material lavender/grey-purple defaults that clash with the
    // graphite/emerald brand (FABs, tonal buttons, snackbars,
    // badges, pickers all read container/inverse roles).
    const scheme = ColorScheme.dark(
      primary: LtColors.emerald,
      onPrimary: Color(0xFF04150E),
      primaryContainer: Color(0xFF064E3B),
      onPrimaryContainer: Color(0xFFA7F3D0),
      secondary: LtColors.emerald,
      onSecondary: Color(0xFF04150E),
      secondaryContainer: LtColors.graphite600,
      onSecondaryContainer: LtColors.mist100,
      tertiary: LtColors.violet,
      onTertiary: Color(0xFF1E1B4B),
      tertiaryContainer: Color(0xFF2E1065),
      onTertiaryContainer: Color(0xFFDDD6FE),
      error: LtColors.red,
      errorContainer: Color(0xFF7F1D1D),
      onErrorContainer: Color(0xFFFECACA),
      surface: LtColors.graphite800,
      onSurface: LtColors.mist100,
      onSurfaceVariant: LtColors.mist300,
      surfaceContainerLowest: LtColors.graphite900,
      surfaceContainerLow: LtColors.graphite800,
      surfaceContainer: LtColors.graphite700,
      surfaceContainerHigh: LtColors.graphite600,
      surfaceContainerHighest: LtColors.graphite500,
      inverseSurface: LtColors.mist100,
      onInverseSurface: LtColors.graphite800,
      inversePrimary: LtColors.emeraldDark,
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: LtColors.emerald,
      // WCAG 1.4.11 non-text contrast: 3.69:1 on graphite800 surface
      // (graphite400 was 1.85:1). Verified in test/a11y.
      outline: Color(0xFF5F7180),
      outlineVariant: LtColors.graphite500,
    );
    return _base(scheme, LtColors.graphite900);
  }

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: LtColors.emeraldDark,
      primaryContainer: Color(0xFFD1FAE5),
      onPrimaryContainer: Color(0xFF064E3B),
      secondary: LtColors.emeraldDark,
      secondaryContainer: Color(0xFFEAF1EE),
      onSecondaryContainer: Color(0xFF14201B),
      tertiary: LtColors.violetDark,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFEDE9FE),
      onTertiaryContainer: Color(0xFF4C1D95),
      error: Color(0xFFB91C1C),
      errorContainer: Color(0xFFFEE2E2),
      onErrorContainer: Color(0xFF7F1D1D),
      onSurface: Color(0xFF14201B),
      onSurfaceVariant: Color(0xFF3E554B),
      surfaceContainerLow: Color(0xFFF8FAF9),
      surfaceContainer: LtColors.paper,
      surfaceContainerHigh: Color(0xFFEEF3F0),
      surfaceContainerHighest: Color(0xFFEAF1EE),
      inverseSurface: Color(0xFF14201B),
      onInverseSurface: LtColors.paper,
      inversePrimary: LtColors.emeraldBright,
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: LtColors.emeraldDark,
      // WCAG 1.4.11: 3.75:1 on white surface (was 2.20:1).
      outline: Color(0xFF6E8A7E),
      outlineVariant: Color(0xFFD5E2DC),
    );
    return _base(scheme, LtColors.paper);
  }

  static ThemeData _base(ColorScheme scheme, Color background) {
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      // Standard density on every platform: adaptive desktop
      // density shrinks buttons below the 48dp tap-target
      // minimum (measured 40/44dp on Windows), so touch and
      // keyboard users get the same target size everywhere.
      visualDensity: VisualDensity.standard,
      // Keyboard focus wash for InkWell/ListTile/chip/navigation
      // surfaces, which paint no outline of their own: 0.28 alpha
      // blends to a clearly visible step on every surface (the old
      // 0.14 measured only 1.22:1, effectively invisible on desktop).
      // Button classes additionally resolve a solid focused outline
      // below (>= 3:1, WCAG 1.4.11 / 2.4.7).
      focusColor: scheme.primary.withValues(alpha: 0.28),
      hoverColor: scheme.primary.withValues(alpha: 0.06),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: LtPageTransitionsBuilder(),
          TargetPlatform.iOS: LtPageTransitionsBuilder(),
          TargetPlatform.windows: LtPageTransitionsBuilder(),
          TargetPlatform.macOS: LtPageTransitionsBuilder(),
          TargetPlatform.linux: LtPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 60,
        // AppBar pages announce the same edge-to-edge overlay style as
        // the app frame, so pushing a route never flips bar icons.
        systemOverlayStyle: overlayStyle(scheme.brightness),
        // Breathing room between trailing icon actions and the edge;
        // adjacent actions themselves are 48dp targets (iconButtonTheme).
        actionsPadding: const EdgeInsets.only(right: 12),
      ),
      listTileTheme: ListTileThemeData(
        minTileHeight: 56,
        horizontalTitleGap: 16,
        minVerticalPadding: 10,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style:
            IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? BorderSide(color: scheme.primary, width: 2)
                    : BorderSide.none,
              ),
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? scheme.primary.withValues(alpha: 0.16)
                    : null,
              ),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style:
            TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? BorderSide(color: scheme.primary, width: 2)
                    : BorderSide.none,
              ),
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? scheme.primary.withValues(alpha: 0.12)
                    : null,
              ),
            ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          scheme.onSurfaceVariant.withValues(alpha: 0.45),
        ),
        radius: const Radius.circular(999),
        thickness: const WidgetStatePropertyAll(6),
      ),
      cardTheme: CardThemeData(
        color: isDark ? LtColors.graphite700 : Colors.white,
        elevation: isDark ? 0 : 1,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0 : 0.08),
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? LtColors.graphite600 : const Color(0xFFEEF3F0),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        // Input boundaries identify the control, so they use `outline`
        // (>=3:1, WCAG 1.4.11), not the decorative outlineVariant.
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              minimumSize: const Size(0, LtTouch.buttonHeight),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LtRadius.control),
              ),
            ).copyWith(
              // Windows/keyboard affordances: visible hover + focus
              // wash, firmer press. Interaction-only, no layout shift.
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.pressed)
                    ? scheme.onPrimary.withValues(alpha: 0.16)
                    : states.contains(WidgetState.hovered) ||
                          states.contains(WidgetState.focused)
                    ? scheme.onPrimary.withValues(alpha: 0.10)
                    : null,
              ),
              // Solid ring at the button edge, readable against the
              // surrounding surface (primary is >= 5:1 there).
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? BorderSide(color: scheme.primary, width: 2.5)
                    : BorderSide.none,
              ),
            ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              minimumSize: const Size(0, LtTouch.buttonHeight),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              side: BorderSide(color: scheme.outline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LtRadius.control),
              ),
            ).copyWith(
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.pressed)
                    ? scheme.primary.withValues(alpha: 0.14)
                    : states.contains(WidgetState.hovered) ||
                          states.contains(WidgetState.focused)
                    ? scheme.primary.withValues(alpha: 0.08)
                    : null,
              ),
              side: WidgetStateProperty.resolveWith(
                (states) => BorderSide(
                  color: states.contains(WidgetState.focused)
                      ? scheme.primary
                      : scheme.outline,
                  width: states.contains(WidgetState.focused) ? 2 : 1,
                ),
              ),
            ),
      ),
      // Chips are primary filter actions: real padding so the visual
      // target is ~40dp tall (tap target padded to 48dp) instead of the
      // cramped Material default, with a clear selected state.
      chipTheme: ChipThemeData(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        // No labelStyle: chips inherit textTheme.labelLarge so the
        // font family always matches the rest of the UI.
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: isDark
            ? LtColors.graphite700
            : const Color(0xFFEEF3F0),
        // Solid emerald selected state: a translucent tint left the
        // default dark selected-label color unreadable on graphite.
        selectedColor: scheme.primary,
        checkmarkColor: scheme.onPrimary,
        // Selected chip label sits on solid primary: onPrimary
        // text (the default label colour measured 2.15:1 there).
        secondaryLabelStyle: TextStyle(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style:
            SegmentedButton.styleFrom(
              minimumSize: const Size(0, 52),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              side: BorderSide(color: scheme.outline),
              selectedBackgroundColor: scheme.primary.withValues(alpha: 0.16),
              selectedForegroundColor: isDark
                  ? LtColors.emeraldBright
                  : LtColors.emeraldDeep,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? BorderSide(color: scheme.primary, width: 2)
                    : BorderSide(color: scheme.outline),
              ),
            ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? LtColors.graphite800 : Colors.white,
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LtRadius.pill),
        ),
        height: 72,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: isDark ? LtColors.graphite800 : Colors.white,
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LtRadius.pill),
        ),
        minWidth: 88,
        labelType: NavigationRailLabelType.all,
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(
          color: scheme.onInverseSurface,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: scheme.inversePrimary,
        closeIconColor: scheme.onInverseSurface,
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      // FABs are the primary create action on Android: solid emerald
      // (the default primaryContainer read as Material lavender).
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        extendedPadding: const EdgeInsets.symmetric(horizontal: 20),
        extendedTextStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: scheme.error,
        textColor: scheme.onError,
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: TextStyle(color: scheme.onInverseSurface, fontSize: 12.5),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        waitDuration: const Duration(milliseconds: 400),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        // Real gap between dialog actions instead of buttons touching.
        actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? LtColors.graphite800 : Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.5),
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        position: PopupMenuPosition.under,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        dividerColor: scheme.outlineVariant,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : Colors.transparent,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: scheme.outline, width: 1.6),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
      // Full scale defined (not just the steps in use) so new surfaces
      // never fall back to Material defaults that clash with the brand.
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 48,
          fontWeight: FontWeight.w800,
          height: 1.08,
          letterSpacing: -0.8,
        ),
        displayMedium: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w800,
          height: 1.1,
          letterSpacing: -0.6,
        ),
        displaySmall: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          height: 1.12,
          letterSpacing: -0.5,
        ),
        headlineMedium: TextStyle(
          fontSize: 27,
          fontWeight: FontWeight.w800,
          height: 1.15,
          letterSpacing: -0.4,
        ),
        headlineSmall: TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w700,
          height: 1.18,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(fontSize: 16, height: 1.45),
        bodyMedium: TextStyle(fontSize: 14.5, height: 1.45),
        bodySmall: TextStyle(fontSize: 12.5, height: 1.4),
        labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        labelMedium: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        labelSmall: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Status -> color mapping shared by chips and charts.
Color statusColor(BuildContext context, String? status) {
  final scheme = Theme.of(context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  return switch ((status ?? '').toLowerCase()) {
    'paid' ||
    'completed' ||
    'complete' ||
    'won' ||
    'approved' ||
    'active' ||
    'confirmed' ||
    'delivered' ||
    'accepted' => dark ? LtColors.emerald : LtColors.emeraldDark,
    'pending' ||
    'awaiting' ||
    'in_progress' ||
    'processing' ||
    'qualified' ||
    'contacted' ||
    'follow_up' ||
    'meeting' ||
    'proposal' ||
    'submitted' => dark ? LtColors.amber : LtColors.amberDark,
    'failed' ||
    'rejected' ||
    'cancelled' ||
    'canceled' ||
    'lost' ||
    'overdue' ||
    'void' ||
    'refunded' => dark ? LtColors.red : LtColors.redDark,
    'new' || 'draft' || 'open' => dark ? LtColors.blue : LtColors.blueDark,
    _ => scheme.onSurfaceVariant,
  };
}

/// Tint-safe text shade for [statusColor] on its own 14% tint
/// (StatusChip label). The base status colours measure
/// 4.09-4.49:1 on their tints; these pass >=4.5:1 in both themes.
Color statusTextColor(BuildContext context, String? status) {
  final scheme = Theme.of(context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  return switch ((status ?? '').toLowerCase()) {
    'paid' ||
    'completed' ||
    'complete' ||
    'won' ||
    'approved' ||
    'active' ||
    'confirmed' ||
    'delivered' ||
    'accepted' => dark ? LtColors.emeraldBright : LtColors.emeraldDeep,
    'pending' ||
    'awaiting' ||
    'in_progress' ||
    'processing' ||
    'qualified' ||
    'contacted' ||
    'follow_up' ||
    'meeting' ||
    'proposal' ||
    'submitted' => dark ? LtColors.amberBright : LtColors.amberDeep,
    'failed' ||
    'rejected' ||
    'cancelled' ||
    'canceled' ||
    'lost' ||
    'overdue' ||
    'void' ||
    'refunded' => dark ? LtColors.redBright : LtColors.redDeep,
    'new' ||
    'draft' ||
    'open' => dark ? LtColors.blueBright : LtColors.blueDeep,
    _ => scheme.onSurfaceVariant,
  };
}
