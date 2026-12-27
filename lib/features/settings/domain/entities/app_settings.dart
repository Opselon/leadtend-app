/// Local, non-sensitive app preferences.
enum AppThemeMode { system, dark, light }

final class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.dark,
    this.biometricLockEnabled = false,
  });
  final AppThemeMode themeMode;
  final bool biometricLockEnabled;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    bool? biometricLockEnabled,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
      );
}
