import 'package:leadtend_app/features/profile/domain/entities/profile.dart';

/// Profile form validation. Pure Dart; backend stays authoritative.
abstract final class ProfileRules {
  static String? websiteError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(
      trimmed.startsWith('http') ? trimmed : 'https://$trimmed',
    );
    if (uri == null || !uri.host.contains('.')) {
      return 'Enter a valid website.';
    }
    return null;
  }

  static String? phoneError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.length >= 7 ? null : 'Enter a valid phone number.';
  }
}

extension ProfileCompletionLabel on CustomerProfile {
  String get readinessLabel =>
      readyToOrder ? 'Ready to order' : 'Complete your profile to order';
}
