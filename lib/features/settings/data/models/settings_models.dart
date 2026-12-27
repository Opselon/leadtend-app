import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';
import 'package:leadtend_app/features/settings/domain/usecases/settings_usecases.dart';

abstract final class SettingsModels {
  static AppSettings fromStored(
    String? themeMode,
    bool biometricLock, {
    bool onboardingSeen = false,
    double textScale = 1.0,
  }) =>
      AppSettings(
        themeMode: themeModeFromName(themeMode),
        biometricLockEnabled: biometricLock,
        onboardingSeen: onboardingSeen,
        loaded: true,
        textScale: textScale,
      );
}
