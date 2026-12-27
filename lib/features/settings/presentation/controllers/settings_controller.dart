import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';

final settingsControllerProvider =
    StateNotifierProvider<SettingsController, AppSettings>(
  (ref) => SettingsController(ref),
);

final class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._ref) : super(const AppSettings()) {
    unawaited(_load());
  }
  final Ref _ref;

  Future<void> _load() async {
    state = await _ref.read(settingsRepositoryProvider).load();
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _ref.read(settingsRepositoryProvider).save(state);
  }

  Future<void> setBiometricLock(bool enabled) async {
    state = state.copyWith(biometricLockEnabled: enabled);
    await _ref.read(settingsRepositoryProvider).save(state);
  }
}
