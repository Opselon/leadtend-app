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
    final loaded = await _ref.read(settingsRepositoryProvider).load();
    // Never let a slow initial load undo a welcome dismissal that
    // happened while preferences were still being read.
    state = loaded.copyWith(
      onboardingSeen: loaded.onboardingSeen || state.onboardingSeen,
    );
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _ref.read(settingsRepositoryProvider).save(state);
  }

  Future<void> markOnboardingSeen() async {
    if (state.onboardingSeen) return;
    state = state.copyWith(onboardingSeen: true, loaded: true);
    await _ref.read(settingsRepositoryProvider).save(state);
  }

  Future<void> setTextScale(double scale) async {
    state = state.copyWith(textScale: scale);
    await _ref.read(settingsRepositoryProvider).save(state);
  }

  Future<void> setBiometricLock(bool enabled) async {
    state = state.copyWith(biometricLockEnabled: enabled);
    await _ref.read(settingsRepositoryProvider).save(state);
  }
}
