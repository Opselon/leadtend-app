/// Runtime configuration. The API base URL is public information; it can be
/// overridden for self-hosted LeadTend backends:
///   flutter run --dart-define=LEADTEND_API_BASE_URL=https://example.com
///
/// Certificate pinning is opt-in only (see docs/SECURITY-ARCHITECTURE.md):
///   --dart-define=LEADTEND_CERT_SHA256=base64-SPKI-sha256
/// Pinning by default would brick the app on certificate rotation and break
/// self-hosters, so it is never silently enabled.
abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'LEADTEND_API_BASE_URL',
    defaultValue: 'https://leadtend.tech',
  );
  static const String certSha256Pin = String.fromEnvironment(
    'LEADTEND_CERT_SHA256',
  );
  static const String appName = 'LeadTend';
  static const String appVersion = '0.112.0';
  static const String repositoryUrl = 'https://github.com/Opselon/leadtend-app';
  static const String websiteUrl = 'https://leadtend.tech';
}
