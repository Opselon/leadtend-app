/// Local, non-sensitive app preferences.
enum AppThemeMode { system, dark, light }

final class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.dark,
    this.biometricLockEnabled = false,
    this.onboardingSeen = false,
    this.loaded = false,
    this.textScale = 1.0,
  });
  final AppThemeMode themeMode;
  final bool biometricLockEnabled;

  /// First-run welcome was shown/dismissed; returning users skip it.
  final bool onboardingSeen;

  /// False until persisted preferences have been read once. Routing waits
  /// for this so returning users never flash the welcome screen.
  final bool loaded;

  /// Accessibility text-size multiplier (0.9 / 1.0 / 1.15 / 1.3).
  final double textScale;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    bool? biometricLockEnabled,
    bool? onboardingSeen,
    bool? loaded,
    double? textScale,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
        onboardingSeen: onboardingSeen ?? this.onboardingSeen,
        loaded: loaded ?? this.loaded,
        textScale: textScale ?? this.textScale,
      );
}
