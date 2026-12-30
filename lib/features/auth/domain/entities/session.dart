import 'package:leadtend_app/core/permissions/capabilities.dart';

/// Pure-Dart auth domain entities (no Flutter/package imports).
final class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    this.username,
    this.emailVerified = false,
    this.hasPassword = true,
    this.createdAt,
  });
  final String id;
  final String email;
  final String displayName;
  final String? username;
  final bool emailVerified;
  final bool hasPassword;
  final DateTime? createdAt;
}

final class Workspace {
  const Workspace({required this.id, required this.name, required this.slug});
  final String id;
  final String name;
  final String slug;
}

final class Session {
  const Session({
    required this.user,
    required this.workspace,
    required this.role,
    required this.roleKey,
    required this.roleName,
    required this.capabilities,
  });
  final AppUser user;
  final Workspace workspace;

  /// Legacy coarse role (`owner`/`admin`/`sales_member`).
  final String role;
  final String roleKey;
  final String roleName;
  final Capabilities capabilities;

  bool get isCustomer => capabilities.isCustomer || roleKey == 'customer';
}

final class AuthProviders {
  const AuthProviders({
    required this.passwordEnabled,
    required this.googleEnabled,
    this.googleStartUrl,
    required this.registrationEnabled,
    required this.emailVerificationRequired,
    required this.mailConfigured,
  });
  final bool passwordEnabled;
  final bool googleEnabled;
  final String? googleStartUrl;
  final bool registrationEnabled;
  final bool emailVerificationRequired;
  final bool mailConfigured;
}

final class RegisterOutcome {
  const RegisterOutcome({
    required this.verificationRequired,
    required this.emailDelivery,
    this.session,
  });
  final bool verificationRequired;
  final String emailDelivery;
  final Session? session;
}

final class UserSessionInfo {
  const UserSessionInfo({
    required this.id,
    required this.workspaceName,
    required this.createdAt,
    required this.expiresAt,
    required this.current,
    this.userAgent,
  });
  final String id;
  final String workspaceName;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final bool current;
  final String? userAgent;
}

/// Outcome of the first sign-in factor (wave 59). When the
/// account has two-factor enabled, the password alone creates no
/// session: the server sets a short-lived HttpOnly challenge
/// cookie and answers `mfa_required` with no identity fields.
/// The client collects an authenticator/recovery code and posts
/// it to `/auth/login/mfa` to complete sign-in.
sealed class LoginOutcome {
  const LoginOutcome();
}

final class LoginSignedIn extends LoginOutcome {
  const LoginSignedIn(this.session);
  final Session session;
}

final class LoginMfaRequired extends LoginOutcome {
  const LoginMfaRequired();
}
