/// Native Google sign-in deep-link contract (backend ADR 0064).
///
/// The app opens the backend start URL in the system browser with a
/// PKCE S256 challenge; the backend redirects back to
/// `tech.leadtend.app://auth` with either a one-time `code` (64 hex
/// chars, 2-minute expiry, single-use) or a stable `error` code. No
/// PII or tokens ever travel in the deep link. Pure Dart: parsing and
/// user-facing messages live here, crypto/storage in the data layer.
abstract final class GoogleDeepLinkContract {
  static const scheme = 'tech.leadtend.app';
  static const host = 'auth';
}

/// Stable backend error codes for the Google deep link.
enum GoogleSignInError {
  linkRequired,
  cancelled,
  failed,
  disabled,
  emailUnverified,
  registrationClosed,
  noWorkspace,
}

sealed class GoogleDeepLink {
  const GoogleDeepLink();
}

/// One-time code to exchange (with the pending PKCE verifier).
final class GoogleDeepLinkCode extends GoogleDeepLink {
  const GoogleDeepLinkCode(this.code);
  final String code;
}

/// The backend reported a known, stable failure.
final class GoogleDeepLinkError extends GoogleDeepLink {
  const GoogleDeepLinkError(this.error);
  final GoogleSignInError error;
}

/// Addressed to this app but malformed: both/neither parameter, a
/// code that is not 64 hex chars, or an unknown error value. Never
/// exchanged, never trusted.
final class GoogleDeepLinkInvalid extends GoogleDeepLink {
  const GoogleDeepLinkInvalid();
}

final _codePattern = RegExp(r'^[0-9a-fA-F]{64}$');

const _errorsByCode = <String, GoogleSignInError>{
  'link_required': GoogleSignInError.linkRequired,
  'google_cancelled': GoogleSignInError.cancelled,
  'google_failed': GoogleSignInError.failed,
  'google_disabled': GoogleSignInError.disabled,
  'email_unverified': GoogleSignInError.emailUnverified,
  'registration_closed': GoogleSignInError.registrationClosed,
  'no_workspace': GoogleSignInError.noWorkspace,
};

/// Parses [uri]. Returns null when the link is not addressed to the
/// Google auth callback at all (other scheme/host) so unrelated deep
/// links are ignored silently.
GoogleDeepLink? parseGoogleDeepLink(Uri uri) {
  if (uri.scheme != GoogleDeepLinkContract.scheme ||
      uri.host != GoogleDeepLinkContract.host) {
    return null;
  }
  if (uri.path.isNotEmpty && uri.path != '/') {
    return const GoogleDeepLinkInvalid();
  }
  final code = uri.queryParameters['code'];
  final error = uri.queryParameters['error'];
  if ((code == null) == (error == null)) {
    return const GoogleDeepLinkInvalid();
  }
  if (code != null) {
    return _codePattern.hasMatch(code)
        ? GoogleDeepLinkCode(code)
        : const GoogleDeepLinkInvalid();
  }
  final known = _errorsByCode[error];
  return known == null
      ? const GoogleDeepLinkInvalid()
      : GoogleDeepLinkError(known);
}

/// Specific, actionable English message per stable error code.
String googleSignInErrorMessage(GoogleSignInError error) => switch (error) {
  GoogleSignInError.linkRequired =>
    'An account already exists with this email address. Sign in '
        'with your email and password, then link Google under '
        'Account & security.',
  GoogleSignInError.cancelled =>
    'Google sign-in was cancelled. You can try again, or sign in '
        'with your email and password.',
  GoogleSignInError.failed =>
    'Google sign-in could not be completed. Please try again, or '
        'sign in with your email and password.',
  GoogleSignInError.disabled =>
    'Google sign-in is not available right now. Please sign in '
        'with your email and password.',
  GoogleSignInError.emailUnverified =>
    'Your Google email address is not verified, so we cannot sign '
        'you in with Google. Verify it with Google, or sign in with '
        'your email and password.',
  GoogleSignInError.registrationClosed =>
    'New LeadTend accounts cannot be created with Google right '
        'now. If you already have an account, sign in with your '
        'email and password.',
  GoogleSignInError.noWorkspace =>
    'Your Google account is not part of a LeadTend workspace yet. '
        'Ask a workspace admin for an invitation, or sign in with '
        'your email and password.',
};

/// Shown when a callback arrives without a pending flow started by
/// this app (spoofed, stale, or already used): honest, and the code
/// is never exchanged without our PKCE verifier.
const googleSignInUnverifiedMessage =
    'Google sign-in could not be verified. Please tap Continue '
    'with Google and try again.';

/// Shown when the one-time code exchange is rejected (expired,
/// already used, or verifier mismatch — the backend answers a
/// generic 401 for all of these).
const googleSignInExpiredMessage =
    'That Google sign-in link has expired or was already used. '
    'Tap Continue with Google to try again.';
