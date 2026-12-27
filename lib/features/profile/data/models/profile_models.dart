import 'package:leadtend_app/core/domain/json_record.dart';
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
