import 'package:shared_preferences/shared_preferences.dart';

/// Non-sensitive preferences only. Session data never lives here; it is in
/// platform secure storage (see SecureCookieStore).
final class SettingsLocalDataSource {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String?> themeMode() async =>
      (await _prefs).getString('settings.theme_mode');

  Future<bool> biometricLock() async =>
      (await _prefs).getBool('settings.biometric_lock') ?? false;

  Future<bool> onboardingSeen() async =>
      (await _prefs).getBool('settings.onboarding_seen') ?? false;

  Future<double> textScale() async =>
      (await _prefs).getDouble('settings.text_scale') ?? 1.0;

  Future<void> save({
    required String themeMode,
    required bool biometricLock,
    required bool onboardingSeen,
    double textScale = 1.0,
  }) async {
    final prefs = await _prefs;
    await prefs.setString('settings.theme_mode', themeMode);
    await prefs.setBool('settings.biometric_lock', biometricLock);
    await prefs.setBool('settings.onboarding_seen', onboardingSeen);
    await prefs.setDouble('settings.text_scale', textScale);
  }
}
