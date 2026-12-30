import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';

abstract interface class AuthRepository {
  Future<Result<AuthProviders>> providers();

  /// First factor. [LoginMfaRequired] when the account has
  /// two-factor enabled and no session exists yet.
  Future<Result<LoginOutcome>> login(String identifier, String password);

  /// Second factor: complete a challenged sign-in with an
  /// authenticator or recovery code (challenge cookie set by
  /// [login], 5-minute window, attempt-capped server-side).
  Future<Result<Session>> completeMfaLogin(String code);
  Future<Result<RegisterOutcome>> register({
    required String email,
    required String password,
    required String displayName,
    String? workspaceName,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  });

  /// Accept a workspace invitation. With a session for the invited
  /// email, name/password are ignored by the backend; without one a
  /// new account is created or the password proves ownership.
  Future<Result<Session>> acceptInvitation({
    required String token,
    String? displayName,
    String? password,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  });

  /// Current session + effective permissions, or Unauthorized when signed out.
  Future<Result<Session>> currentSession();
  Future<Result<void>> logout();
  Future<Result<void>> logoutAll();
  Future<Result<List<UserSessionInfo>>> sessions();
  Future<Result<void>> revokeSession(String id);
  Future<Result<void>> changePassword({
    String? currentPassword,
    required String newPassword,
  });
  Future<Result<void>> requestPasswordReset(String email);
  Future<Result<void>> resetPassword(String token, String newPassword);
  Future<Result<void>> verifyEmail(String token);
  Future<Result<void>> resendVerification(String email);
  Future<Result<List<Workspace>>> workspaces();
  Future<Result<Session>> switchWorkspace(String workspaceId);
}
