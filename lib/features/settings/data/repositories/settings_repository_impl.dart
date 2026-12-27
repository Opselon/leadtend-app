import 'package:leadtend_app/features/settings/data/datasources/settings_local_datasource.dart';
import 'package:leadtend_app/features/settings/data/models/settings_models.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';
import 'package:leadtend_app/features/settings/domain/repositories/settings_repository.dart';

final class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl([SettingsLocalDataSource? local])
      : _local = local ?? SettingsLocalDataSource();
  final SettingsLocalDataSource _local;

  @override
  Future<AppSettings> load() async => SettingsModels.fromStored(
        await _local.themeMode(),
        await _local.biometricLock(),
        onboardingSeen: await _local.onboardingSeen(),
        textScale: await _local.textScale(),
      );

  @override
  Future<void> save(AppSettings settings) => _local.save(
        themeMode: settings.themeMode.name,
        biometricLock: settings.biometricLockEnabled,
        onboardingSeen: settings.onboardingSeen,
        textScale: settings.textScale,
      );
}
