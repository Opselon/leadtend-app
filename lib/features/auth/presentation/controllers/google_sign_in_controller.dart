import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/platform/platform_info.dart';
import 'package:leadtend_app/features/auth/domain/entities/google_sign_in.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';

/// Native Google sign-in flow state (wave 64). The login page
/// renders these; the app shell navigates to /login when a cold
/// start lands in [GoogleSignInMfaRequired] or a flow-owned
/// [GoogleSignInFailed].
sealed class GoogleSignInState {
  const GoogleSignInState();
}

final class GoogleSignInIdle extends GoogleSignInState {
  const GoogleSignInIdle();
}

/// Browser opened; waiting for the deep-link callback.
final class GoogleSignInWaiting extends GoogleSignInState {
  const GoogleSignInWaiting();
}

/// Callback received; exchanging the one-time code.
final class GoogleSignInExchanging extends GoogleSignInState {
  const GoogleSignInExchanging();
}

/// Google proved the first factor; the existing MFA step finishes.
final class GoogleSignInMfaRequired extends GoogleSignInState {
  const GoogleSignInMfaRequired();
}

final class GoogleSignInFailed extends GoogleSignInState {
  const GoogleSignInFailed(this.message, {this.fromPendingFlow = true});
  final String message;

  /// False for spoofed/stale links with no pending flow: the login
  /// page still shows the honest error, but the app shell does not
  /// yank the user to /login for a link we never started.
  final bool fromPendingFlow;
}

final googleSignInControllerProvider =
    NotifierProvider<GoogleSignInController, GoogleSignInState>(
      GoogleSignInController.new,
    );

final class GoogleSignInController extends Notifier<GoogleSignInState> {
  StreamSubscription<Uri>? _subscription;
  String? _lastHandledLink;
  DateTime? _lastHandledAt;
  bool _handling = false;

  @override
  GoogleSignInState build() {
    // Deep-link completion is an Android/iOS flow. Desktop/web keep
    // the honest website fallback and never start a flow that
    // cannot return.
    if (PlatformInfo.isAndroid || PlatformInfo.isIOS) {
      ref.onDispose(() => unawaited(_subscription?.cancel()));
      unawaited(_activate());
    }
    return const GoogleSignInIdle();
  }

  /// Probes the plugin via the initial link first: event-channel
  /// activation errors are reported through FlutterError and cannot
  /// be caught, so subscribing where no platform implementation
  /// exists (widget tests) would fail unrelated tests. On device
  /// the probe succeeds and the stream is subscribed immediately;
  /// the cold-start link itself is then handled.
  Future<void> _activate() async {
    final source = ref.read(googleDeepLinkSourceProvider);
    final Uri? initial;
    try {
      initial = await source.initialLink();
    } on Object {
      return; // No platform implementation: nothing to complete.
    }
    if (!ref.mounted) return;
    _subscription = source.links.listen(
      (uri) => unawaited(handleUri(uri)),
      // A broken platform channel must not crash sign-in; the
      // password path stays available.
      onError: (Object _) {},
    );
    if (initial != null) await handleUri(initial);
  }

  /// Starts the flow: persist PKCE verifier, open the backend start
  /// URL in the system browser. Tapping again regenerates the
  /// verifier, invalidating any earlier attempt.
  Future<void> start() async {
    _lastHandledLink = null;
    _lastHandledAt = null;
    final auth = ref.read(authControllerProvider.notifier);
    final begun = await auth.beginGoogleSignIn();
    if (!ref.mounted) return;
    final uri = begun.uri;
    if (uri == null) {
      state = GoogleSignInFailed(humanizeAuthFailure(begun.failure!));
      return;
    }
    var opened = false;
    try {
      opened = await ref.read(externalUrlLauncherProvider)(uri);
    } on Object {
      opened = false;
    }
    if (!ref.mounted) return;
    if (!opened) {
      await auth.discardPendingGoogleSignIn();
      if (!ref.mounted) return;
      state = const GoogleSignInFailed(
        'Could not open your browser for Google sign-in. Please '
        'try again, or sign in with your email and password.',
      );
      return;
    }
    state = const GoogleSignInWaiting();
  }

  void reset() => state = const GoogleSignInIdle();

  /// Handles one incoming deep link. Only links addressed to the
  /// Google callback are considered, and only when a flow started
  /// by this app is pending; anything else is shown as an honest
  /// unverified error and never exchanged.
  Future<void> handleUri(Uri uri) async {
    final link = parseGoogleDeepLink(uri);
    if (link == null) return;
    // app_links may deliver the cold-start link via both the
    // initial link and the stream; the code is single-use, so an
    // exact repeat moments later is the same delivery.
    final now = DateTime.now();
    if (_lastHandledLink == uri.toString() &&
        _lastHandledAt != null &&
        now.difference(_lastHandledAt!) < const Duration(seconds: 15)) {
      return;
    }
    if (_handling) return;
    _handling = true;
    _lastHandledLink = uri.toString();
    _lastHandledAt = now;
    try {
      await _handle(link);
    } finally {
      _handling = false;
    }
  }

  Future<void> _handle(GoogleDeepLink link) async {
    final auth = ref.read(authControllerProvider.notifier);
    if (ref.read(authControllerProvider) is AuthSignedIn) {
      // Already signed in: a stray callback must not switch the
      // account or disturb the session.
      await auth.discardPendingGoogleSignIn();
      if (ref.mounted) state = const GoogleSignInIdle();
      return;
    }
    final pending = await auth.hasPendingGoogleSignIn();
    if (!ref.mounted) return;
    switch (link) {
      case GoogleDeepLinkCode(:final code):
        if (!pending) {
          state = const GoogleSignInFailed(
            googleSignInUnverifiedMessage,
            fromPendingFlow: false,
          );
          return;
        }
        state = const GoogleSignInExchanging();
        final outcome = await auth.exchangeGoogleCode(code);
        if (!ref.mounted) return;
        if (outcome.mfaRequired) {
          state = const GoogleSignInMfaRequired();
        } else if (outcome.failure != null) {
          state = GoogleSignInFailed(_exchangeMessage(outcome.failure!));
        } else {
          // Signed in: the router redirect lands on /home.
          state = const GoogleSignInIdle();
        }
      case GoogleDeepLinkError(:final error):
        await auth.discardPendingGoogleSignIn();
        if (!ref.mounted) return;
        state = pending
            ? GoogleSignInFailed(googleSignInErrorMessage(error))
            : const GoogleSignInFailed(
                googleSignInUnverifiedMessage,
                fromPendingFlow: false,
              );
      case GoogleDeepLinkInvalid():
        await auth.discardPendingGoogleSignIn();
        if (!ref.mounted) return;
        state = GoogleSignInFailed(
          googleSignInUnverifiedMessage,
          fromPendingFlow: pending,
        );
    }
  }

  String _exchangeMessage(Failure failure) => switch (failure) {
    UnauthorizedFailure() => googleSignInExpiredMessage,
    ValidationFailure() => googleSignInUnverifiedMessage,
    _ => humanizeAuthFailure(failure),
  };
}
