import 'package:shared_preferences/shared_preferences.dart';

/// Non-sensitive preferences only. Session data never lives here; it is in
/// platform secure storage (see SecureCookieStore).
final class SettingsLocalDataSource {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String?> themeMode() async =>
      (await _prefs).getString('settings.theme_mode');

  Future<bool> biometricLock() async =>
      (await _prefs).getBool('settings.biometric_lock') ?? false;

  Future<void> save({
    required String themeMode,
    required bool biometricLock,
  }) async {
    final prefs = await _prefs;
    await prefs.setString('settings.theme_mode', themeMode);
    await prefs.setBool('settings.biometric_lock', biometricLock);
  }
}
