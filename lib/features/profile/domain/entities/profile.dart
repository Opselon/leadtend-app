import 'package:leadtend_app/core/domain/json_record.dart';

final class CustomerProfile {
  const CustomerProfile({
    required this.fields,
    required this.email,
    required this.emailVerified,
    required this.phoneVerified,
    required this.phoneVerification,
    required this.verificationLevel,
    required this.completionPercent,
    required this.missingEssentialFields,
    required this.readyToOrder,
  });

  /// Editable profile fields as returned by the backend.
  final JsonMap fields;
  final String email;
  final bool emailVerified;
  final bool phoneVerified;
  final String phoneVerification;
  final String verificationLevel;
  final int completionPercent;
  final List<String> missingEssentialFields;
  final bool readyToOrder;

  String? field(String key) => fields.str(key);
}

/// Editable profile input; null clears/omits per backend semantics.
final class ProfileInput {
  const ProfileInput({
    this.fullName,
    this.businessName,
    this.jobTitle,
    this.phone,
    this.website,
    this.businessAddress,
    this.billingAddress,
    this.city,
    this.country,
  });
  final String? fullName;
  final String? businessName;
  final String? jobTitle;
  final String? phone;
  final String? website;
  final String? businessAddress;
  final String? billingAddress;
  final String? city;
  final String? country;

  JsonMap toJson() => {
        'full_name': _clean(fullName),
        'business_name': _clean(businessName),
        'job_title': _clean(jobTitle),
        'phone': _clean(phone),
        'website': _clean(website),
        'business_address': _clean(businessAddress),
        'billing_address': _clean(billingAddress),
        'city': _clean(city),
        'country': _clean(country),
      };

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
