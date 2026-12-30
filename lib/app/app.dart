import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/router.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/motion.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/google_sign_in_controller.dart';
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
    // Activate the Google deep-link listener from the first frame so
    // a cold start from tech.leadtend.app://auth completes even
    // before the login page builds. MFA/error outcomes belong on
    // the login page; success lands via the router redirect.
    ref.watch(googleSignInControllerProvider);
    ref.listen(googleSignInControllerProvider, (_, next) {
      final needsLogin =
          next is GoogleSignInMfaRequired ||
          (next is GoogleSignInFailed && next.fromPendingFlow);
      if (!needsLogin) return;
      if (ref.read(authControllerProvider) is AuthSignedIn) return;
      if (router.state.matchedLocation != '/login') {
        router.go('/login');
      }
    });
    final themeMode = switch (settings.themeMode) {
      AppThemeMode.dark => ThemeMode.dark,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.system => ThemeMode.system,
    };
    // The builder context sits above MaterialApp's theme, so resolve
    // brightness from settings + platform instead of Theme.of(context)
    // (which would report the fallback light theme in dark mode).
    final brightness = switch (themeMode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: LtTheme.light(),
      darkTheme: LtTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        // The in-app text-size factor MULTIPLIES the Android/iOS
        // system scaler; replacing it discarded the user's system
        // font-size accessibility setting entirely.
        final media = MediaQuery.of(context);
        final scaled = MediaQuery(
          data: media.copyWith(
            textScaler: LtMultipliedTextScaler(
              media.textScaler,
              settings.textScale,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
        final framed = LtAppFrame(brightness: brightness, child: scaled);
        if (!_locked) return framed;
        return Stack(
          children: [
            framed,
            Positioned.fill(
              child: Material(
                color: brightness == Brightness.dark
                    ? LtColors.graphite900
                    : LtColors.paper,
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

/// Edge-to-edge app frame, applied once in MaterialApp's builder so
/// EVERY route, dialog and bottom sheet inherits it — no screen can
/// forget an inset again (the Explore header once sat under the
/// Android status bar because custom headers had no SafeArea).
///
/// - [AnnotatedRegion] keeps status/navigation bar icons readable
///   against the active theme over fully transparent bars.
/// - [SafeArea] reserves top + side insets (status bar, notch,
///   landscape cutout) and strips them from MediaQuery below, so
///   AppBar pages do not double-pad: AppBar reads the stripped
///   padding and adds nothing.
/// - Bottom is deliberately NOT reserved here: NavigationBar and
///   bottom sheets own the gesture-bar inset (they pad themselves),
///   and reserving it here would lift sheets off the screen edge and
///   double-pad the chat composer. Keyboard viewInsets are untouched.
class LtAppFrame extends StatelessWidget {
  const LtAppFrame({super.key, required this.brightness, required this.child});
  final Brightness brightness;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final background = brightness == Brightness.dark
        ? LtColors.graphite900
        : LtColors.paper;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: LtTheme.overlayStyle(brightness),
      // Paint the scaffold background behind the transparent bars so
      // the reserved inset area matches the page, light and dark.
      child: ColoredBox(
        color: background,
        child: SafeArea(bottom: false, child: child),
      ),
    );
  }
}
