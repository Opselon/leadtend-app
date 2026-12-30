import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';

sealed class AuthState {
  const AuthState();
}

final class AuthUnknown extends AuthState {
  const AuthUnknown();
}

final class AuthSignedOut extends AuthState {
  const AuthSignedOut({this.message});
  final String? message;
}

final class AuthSignedIn extends AuthState {
  const AuthSignedIn(this.session);
  final Session session;
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

final sessionProvider = Provider<Session?>((ref) {
  final state = ref.watch(authControllerProvider);
  return state is AuthSignedIn ? state.session : null;
});

final capabilitiesProvider = Provider<Capabilities>((ref) {
  return ref.watch(sessionProvider)?.capabilities ?? const Capabilities.none();
});

final authProvidersProvider = FutureProvider<AuthProviders>((ref) async {
  final result = await ref.watch(authRepositoryProvider).providers();
  final providers = result.valueOrNull;
  if (providers == null) throw result.failureOrNull!;
  return providers;
});

final class AuthController extends Notifier<AuthState> {
  /// Keeps the offline-cache account scope in sync with the session.
  /// Signing in as a different account (or out) wipes every
  /// account-scoped cache entry first, so one account's last-known
  /// data can never surface under another (issue #14).
  void _signedIn(Session session) {
    ref.read(cacheAccountProvider).accountId = session.user.id;
    unawaited(
      ref
          .read(offlineCacheProvider)
          .clearOtherAccountScopes(CacheScope.account(session.user.id)),
    );
    state = AuthSignedIn(session);
  }

  void _signedOut({String? message, bool wipeCache = true}) {
    ref.read(cacheAccountProvider).accountId = null;
    if (wipeCache) {
      unawaited(ref.read(offlineCacheProvider).clearAccountScopes());
    }
    state = AuthSignedOut(message: message);
  }

  @override
  AuthState build() {
    ref.read(unauthorizedBusProvider).handler = () {
      if (state is AuthSignedIn) {
        _signedOut(message: 'Your session expired. Please sign in again.');
      }
    };
    unawaited(restore());
    return const AuthUnknown();
  }

  Future<void> restore() async {
    final result = await RestoreSessionUseCase(
      ref.read(authRepositoryProvider),
    )();
    if (!ref.mounted) return;
    result.fold(
      _signedIn,
      (failure) => _signedOut(
        message: failure is UnauthorizedFailure ? null : failure.message,
        // A 401 means the session is gone: wipe. A network failure may
        // be transient, so the returning account keeps its cache.
        wipeCache: failure is UnauthorizedFailure,
      ),
    );
  }

  /// First factor. `mfaRequired` is true when the account has
  /// two-factor enabled: no session exists yet and the caller
  /// must collect a code for [completeMfaLogin].
  Future<({bool mfaRequired, Failure? failure})> login(
    String identifier,
    String password,
  ) async {
    final result = await LoginUseCase(ref.read(authRepositoryProvider))(
      identifier,
      password,
    );
    return result.fold(
      (outcome) => switch (outcome) {
        LoginSignedIn(:final session) => () {
          _signedIn(session);
          return (mfaRequired: false, failure: null);
        }(),
        LoginMfaRequired() => (mfaRequired: true, failure: null),
      },
      (failure) => (mfaRequired: false, failure: failure),
    );
  }

  /// Second factor: returns null on success (now signed in), or
  /// the failure to display. A wrong/expired code does not end
  /// the challenge client-side; the server caps attempts.
  Future<Failure?> completeMfaLogin(String code) async {
    final result = await ref
        .read(authRepositoryProvider)
        .completeMfaLogin(code);
    return result.fold((session) {
      _signedIn(session);
      return null;
    }, (failure) => failure);
  }

  Future<({RegisterOutcome? outcome, Failure? failure})> register({
    required String email,
    required String password,
    required String displayName,
    String? workspaceName,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) async {
    final result = await ref
        .read(authRepositoryProvider)
        .register(
          email: email,
          password: password,
          displayName: displayName,
          workspaceName: workspaceName,
          acceptTerms: acceptTerms,
          acceptPrivacy: acceptPrivacy,
          acceptLicense: acceptLicense,
          acceptMarketing: acceptMarketing,
        );
    return result.fold((outcome) {
      final session = outcome.session;
      if (session != null) _signedIn(session);
      return (outcome: outcome, failure: null);
    }, (failure) => (outcome: null, failure: failure));
  }

  /// Returns null on success (now signed in to the joined workspace).
  Future<Failure?> acceptInvitation({
    required String token,
    String? displayName,
    String? password,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) async {
    final result = await ref
        .read(authRepositoryProvider)
        .acceptInvitation(
          token: token,
          displayName: displayName,
          password: password,
          acceptTerms: acceptTerms,
          acceptPrivacy: acceptPrivacy,
          acceptLicense: acceptLicense,
          acceptMarketing: acceptMarketing,
        );
    return result.fold((session) {
      _signedIn(session);
      return null;
    }, (failure) => failure);
  }

  Future<void> logout() async {
    await LogoutUseCase(ref.read(authRepositoryProvider))();
    _signedOut();
  }

  Future<Failure?> switchWorkspace(String workspaceId) async {
    final result = await ref
        .read(authRepositoryProvider)
        .switchWorkspace(workspaceId);
    return result.fold((session) {
      // Workspace switch: same user, different workspace data — wipe
      // account cache so the previous workspace never shows stale.
      unawaited(ref.read(offlineCacheProvider).clearAccountScopes());
      _signedIn(session);
      return null;
    }, (failure) => failure);
  }

  void signedOutLocally({String? message}) {
    _signedOut(message: message);
  }
}
