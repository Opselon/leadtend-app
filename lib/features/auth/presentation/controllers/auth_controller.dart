import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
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

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref),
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

final class AuthController extends StateNotifier<AuthState> {
  AuthController(this._ref) : super(const AuthUnknown()) {
    _ref.read(unauthorizedBusProvider).handler = () {
      if (state is AuthSignedIn) {
        state = const AuthSignedOut(
          message: 'Your session expired. Please sign in again.',
        );
      }
    };
    unawaited(restore());
  }

  final Ref _ref;

  Future<void> restore() async {
    final result = await RestoreSessionUseCase(
      _ref.read(authRepositoryProvider),
    )();
    state = result.fold(
      AuthSignedIn.new,
      (failure) => AuthSignedOut(
        message: failure is UnauthorizedFailure ? null : failure.message,
      ),
    );
  }

  /// Returns null on success, or the failure to display.
  Future<Failure?> login(String identifier, String password) async {
    final result = await LoginUseCase(_ref.read(authRepositoryProvider))(
      identifier,
      password,
    );
    return result.fold(
      (session) {
        state = AuthSignedIn(session);
        return null;
      },
      (failure) => failure,
    );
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
    final result = await _ref.read(authRepositoryProvider).register(
          email: email,
          password: password,
          displayName: displayName,
          workspaceName: workspaceName,
          acceptTerms: acceptTerms,
          acceptPrivacy: acceptPrivacy,
          acceptLicense: acceptLicense,
          acceptMarketing: acceptMarketing,
        );
    return result.fold(
      (outcome) {
        final session = outcome.session;
        if (session != null) state = AuthSignedIn(session);
        return (outcome: outcome, failure: null);
      },
      (failure) => (outcome: null, failure: failure),
    );
  }

  Future<void> logout() async {
    await LogoutUseCase(_ref.read(authRepositoryProvider))();
    state = const AuthSignedOut();
  }

  Future<Failure?> switchWorkspace(String workspaceId) async {
    final result =
        await _ref.read(authRepositoryProvider).switchWorkspace(workspaceId);
    return result.fold(
      (session) {
        state = AuthSignedIn(session);
        return null;
      },
      (failure) => failure,
    );
  }

  void signedOutLocally({String? message}) {
    state = AuthSignedOut(message: message);
  }
}
