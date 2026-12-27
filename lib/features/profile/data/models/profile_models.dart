import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';

abstract final class ProfileModels {
  static CustomerProfile profile(JsonMap json) => CustomerProfile(
    fields: json.nested('profile'),
    email: json.str('email') ?? '',
    emailVerified: json.boolean('email_verified') ?? false,
    phoneVerified: json.boolean('phone_verified') ?? false,
    phoneVerification: json.str('phone_verification') ?? 'unknown',
    verificationLevel: json.str('verification_level') ?? 'unknown',
    completionPercent: json.integer('completion_percent') ?? 0,
    missingEssentialFields: json.stringList('missing_essential_fields'),
    readyToOrder: json.boolean('ready_to_order') ?? false,
  );
}

abstract final class AccountSecurityModels {
  static IdentityList identities(JsonMap json) => IdentityList(
    identities: json
        .nestedList('identities')
        .map(
          (row) => LinkedIdentity(
            id: row.str('id') ?? '',
            provider: row.str('provider') ?? '',
            issuer: row.str('issuer') ?? '',
            email: row.str('email'),
            displayName: row.str('display_name'),
            createdAt: row.date('created_at'),
            lastLoginAt: row.date('last_login_at'),
          ),
        )
        .toList(growable: false),
    hasPassword: json.boolean('has_password') ?? false,
  );

  static ConsentStatus consent(JsonMap json) {
    final marketing = json.nested('marketing');
    return ConsentStatus(
      currentVersion: json.str('current_version'),
      mandatoryDocuments: json.stringList('mandatory_documents'),
      missing: json.stringList('missing'),
      consentCurrent: json.boolean('consent_current') ?? false,
      acceptances: json
          .nestedList('acceptances')
          .map(
            (row) => ConsentAcceptance(
              documentKey: row.str('document_key') ?? '',
              documentVersion: row.str('document_version'),
              source: row.str('source'),
              acceptedAt: row.date('accepted_at'),
            ),
          )
          .toList(growable: false),
      marketingGranted: marketing.boolean('granted') ?? false,
      marketingSource: marketing.str('source'),
      marketingUpdatedAt: marketing.date('updated_at'),
    );
  }
}
