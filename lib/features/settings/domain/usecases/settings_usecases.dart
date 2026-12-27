import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';

AppThemeMode themeModeFromName(String? name) => switch (name) {
      'light' => AppThemeMode.light,
      'system' => AppThemeMode.system,
      _ => AppThemeMode.dark,
    };
