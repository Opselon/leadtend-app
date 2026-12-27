/// Local, non-sensitive app preferences.
enum AppThemeMode { system, dark, light }

final class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.dark,
    this.biometricLockEnabled = false,
    this.onboardingSeen = false,
    this.loaded = false,
  });
  final AppThemeMode themeMode;
  final bool biometricLockEnabled;

  /// First-run welcome was shown/dismissed; returning users skip it.
  final bool onboardingSeen;

  /// False until persisted preferences have been read once. Routing waits
  /// for this so returning users never flash the welcome screen.
  final bool loaded;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    bool? biometricLockEnabled,
    bool? onboardingSeen,
    bool? loaded,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
        onboardingSeen: onboardingSeen ?? this.onboardingSeen,
        loaded: loaded ?? this.loaded,
      );
}
