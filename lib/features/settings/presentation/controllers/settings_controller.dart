import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    unawaited(_load());
    return const AppSettings();
  }

  Future<void> _load() async {
    final loaded = await ref.read(settingsRepositoryProvider).load();
    if (!ref.mounted) return;
    // Never let a slow initial load undo a welcome dismissal that
    // happened while preferences were still being read.
    state = loaded.copyWith(
      onboardingSeen: loaded.onboardingSeen || state.onboardingSeen,
    );
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await ref.read(settingsRepositoryProvider).save(state);
  }

  Future<void> markOnboardingSeen() async {
    if (state.onboardingSeen) return;
    state = state.copyWith(onboardingSeen: true, loaded: true);
    await ref.read(settingsRepositoryProvider).save(state);
  }

  Future<void> setTextScale(double scale) async {
    state = state.copyWith(textScale: scale);
    await ref.read(settingsRepositoryProvider).save(state);
  }

  Future<void> setBiometricLock(bool enabled) async {
    state = state.copyWith(biometricLockEnabled: enabled);
    await ref.read(settingsRepositoryProvider).save(state);
  }
}
