// Pure-Dart two-factor (TOTP) entities (wave 59).
//
// Shapes verified against the backend handler
// (`apps/api/src/features/mfa.rs` + `crates/api-contracts/src/auth.rs`):
// every management operation is `Authenticated` in rbac_guard — any
// signed-in account manages its own second factor, no workspace
// permission key. `GET /auth/mfa` is flat
// `{configured, enabled, pending, enabled_at,
// recovery_codes_remaining}`; `configured:false` means the server
// has no MFA encryption key and enrollment fails closed (503).
// Enroll needs a fresh step-up and returns the secret exactly once
// (10-minute pending window, nothing active until verify); verify
// and recovery-code regeneration return recovery codes exactly
// once; disable is 204. The secret, otpauth URI and recovery codes
// are never cached, logged or stored by the client.

/// The caller's MFA state, exactly as the server reports it.
final class MfaStatus {
  const MfaStatus({
    required this.configured,
    required this.enabled,
    required this.pending,
    required this.recoveryCodesRemaining,
    this.enabledAt,
  });

  /// False when the server cannot enroll anyone (no encryption
  /// key configured); enrollment then fails closed server-side.
  final bool configured;
  final bool enabled;

  /// An enrollment secret awaits verification (10-minute window).
  final bool pending;
  final DateTime? enabledAt;
  final int recoveryCodesRemaining;
}

/// Pending enrollment: [secret] and [otpauthUri] are shown once
/// for authenticator setup, then dropped. Nothing is active until
/// the code from the authenticator verifies before [expiresAt].
final class MfaEnrollment {
  const MfaEnrollment({
    required this.secret,
    required this.otpauthUri,
    required this.expiresAt,
  });

  /// Base32 secret for manual authenticator entry.
  final String secret;

  /// `otpauth://totp/...` URI (issuer LeadTend, 6 digits, 30s).
  final String otpauthUri;
  final DateTime? expiresAt;
}

/// Server code shapes, mirrored for form validation only — the
/// server re-validates and its refusal surfaces verbatim. TOTP is
/// exactly 6 digits; a recovery code is 10 base32 characters
/// (case/dash/space tolerant, shown as `XXXXX-XXXXX`).
abstract final class MfaRules {
  static final _totp = RegExp(r'^\d{6}$');
  static final _recovery = RegExp(r'^[A-Z2-7]{10}$');

  static bool isTotpCode(String value) => _totp.hasMatch(value.trim());

  static bool isRecoveryCode(String value) => _recovery.hasMatch(
    value.trim().replaceAll('-', '').replaceAll(' ', '').toUpperCase(),
  );

  /// A code the server could accept as a second factor.
  static bool isSecondFactorCode(String value) =>
      isTotpCode(value) || isRecoveryCode(value);

  static String? totpError(String value) => isTotpCode(value)
      ? null
      : 'Enter the 6-digit code from your authenticator app.';

  static String? secondFactorError(String value) => isSecondFactorCode(value)
      ? null
      : 'Enter the 6-digit authenticator code or a recovery code.';
}
