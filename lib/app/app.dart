import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/router.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';
import 'package:leadtend_app/features/settings/presentation/controllers/settings_controller.dart';
import 'package:material_ui/material_ui.dart';

class LeadTendApp extends ConsumerStatefulWidget {
  const LeadTendApp({super.key});

  @override
  ConsumerState<LeadTendApp> createState() => _LeadTendAppState();
}

class _LeadTendAppState extends ConsumerState<LeadTendApp>
    with WidgetsBindingObserver {
  bool _locked = false;
  bool _authenticating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh the session on resume; a 401 signs out via ApiClient.
      final auth = ref.read(authControllerProvider);
      if (auth is AuthSignedIn) {
        unawaited(ref.read(authControllerProvider.notifier).restore());
      }
      final settings = ref.read(settingsControllerProvider);
      if (settings.biometricLockEnabled && auth is AuthSignedIn) {
        setState(() => _locked = true);
        unawaited(_unlock());
      }
    }
  }

  Future<void> _unlock() async {
    if (_authenticating) return;
    _authenticating = true;
    try {
      final ok = await ref
          .read(biometricGateProvider)
          .authenticate('Unlock LeadTend');
      if (ok && mounted) setState(() => _locked = false);
    } on Object {
      // Stay locked; the user can retry or sign out from the lock screen.
    } finally {
      _authenticating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsControllerProvider);
    final themeMode = switch (settings.themeMode) {
      AppThemeMode.dark => ThemeMode.dark,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.system => ThemeMode.system,
    };
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: LtTheme.light(),
      darkTheme: LtTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        final scaled = MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(settings.textScale)),
          child: child ?? const SizedBox.shrink(),
        );
        if (!_locked) return scaled;
        return Stack(
          children: [
            scaled,
            Positioned.fill(
              child: Material(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: SafeArea(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const LtLogo(height: 52),
                        const SizedBox(height: 20),
                        const Icon(Icons.lock_outline, size: 36),
                        const SizedBox(height: 12),
                        const Text('LeadTend is locked'),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: _unlock,
                          icon: const Icon(Icons.fingerprint),
                          label: const Text('Unlock'),
                        ),
                        TextButton(
                          onPressed: () async {
                            setState(() => _locked = false);
                            await ref
                                .read(authControllerProvider.notifier)
                                .logout();
                          },
                          child: const Text('Sign out instead'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
