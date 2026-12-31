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

  /// Starts native Google sign-in: generates a PKCE pair, persists
  /// the verifier in secure storage (short expiry, survives a cold
  /// start from the deep link), and returns the backend start URL
  /// to open in the system browser.
  Future<Result<Uri>> beginGoogleSignIn();

  /// Exchanges the deep-link one-time code using the pending PKCE
  /// verifier. Fails without any network call when no pending flow
  /// exists (spoofed/stale link). The pending verifier is cleared
  /// before the attempt: the code is single-use, so a retry always
  /// starts a fresh flow. Google is only the first factor —
  /// [LoginMfaRequired] still completes via [completeMfaLogin].
  Future<Result<LoginOutcome>> exchangeGoogleCode(String code);

  /// Whether a Google flow started by this app is still pending.
  /// Deep links are only honored when this is true.
  Future<bool> hasPendingGoogleSignIn();

  /// Drops any pending Google flow (error deep link, browser could
  /// not open, password sign-in won the race).
  Future<void> discardPendingGoogleSignIn();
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

  /// Create a new workspace; the caller becomes its owner
  /// (`workspace.create`). The session stays in the current
  /// workspace until [switchWorkspace] is called. [slug] is
  /// optional: the server derives it from [name] when omitted.
  Future<Result<Workspace>> createWorkspace({
    required String name,
    String? slug,
  });
  Future<Result<Session>> switchWorkspace(String workspaceId);
}
