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
}

abstract final class LtTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: LtColors.emerald,
      onPrimary: Color(0xFF04150E),
      secondary: LtColors.emerald,
      surface: LtColors.graphite800,
      onSurface: LtColors.mist100,
      onSurfaceVariant: LtColors.mist300,
      surfaceContainerHighest: LtColors.graphite600,
      // WCAG 1.4.11 non-text contrast: 3.69:1 on graphite800 surface
      // (graphite400 was 1.85:1). Verified in test/a11y.
      outline: Color(0xFF5F7180),
      outlineVariant: LtColors.graphite500,
      error: LtColors.red,
    );
    return _base(scheme, LtColors.graphite900);
  }

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: LtColors.emeraldDark,
      secondary: LtColors.emeraldDark,
      onSurface: Color(0xFF14201B),
      onSurfaceVariant: Color(0xFF3E554B),
      surfaceContainerHighest: Color(0xFFEAF1EE),
      // WCAG 1.4.11: 3.75:1 on white surface (was 2.20:1).
      outline: Color(0xFF6E8A7E),
      outlineVariant: Color(0xFFD5E2DC),
      error: Color(0xFFB91C1C),
    );
    return _base(scheme, const Color(0xFFF4F7F5));
  }

  static ThemeData _base(ColorScheme scheme, Color background) {
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      focusColor: scheme.primary.withValues(alpha: 0.14),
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
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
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
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          side: BorderSide(color: scheme.outline),
          selectedBackgroundColor: scheme.primary.withValues(alpha: 0.16),
          selectedForegroundColor: scheme.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? LtColors.graphite800 : Colors.white,
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
        height: 72,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: isDark ? LtColors.graphite800 : Colors.white,
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
        minWidth: 88,
        labelType: NavigationRailLabelType.all,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
      textTheme: const TextTheme(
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
