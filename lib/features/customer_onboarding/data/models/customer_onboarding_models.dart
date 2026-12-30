import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/customer_onboarding/domain/entities/onboarding.dart';

/// JSON → entity mapping for customer onboarding (wave 63).
/// Missing fields stay null/empty; the UI shows honest states
/// instead of invented values.
abstract final class CustomerOnboardingModels {
  static OnboardingState state(JsonMap json) {
    final profile = json.nested('profile');
    final onboarding = json.nested('onboarding');
    final claim = json['claim'];
    return OnboardingState(
      email: json.str('email'),
      emailVerified: json.boolean('email_verified') ?? false,
      phone: profile.str('phone'),
      phoneVerifiedAt: profile.date('phone_verified_at'),
      phoneVerification: json.str('phone_verification') ?? 'not_configured',
      source: onboarding.str('source'),
      inviteReference: onboarding.str('invite_reference'),
      currentStep: onboarding.str('current_step'),
      goals: onboarding.stringList('goals'),
      needs: onboarding.stringList('needs'),
      timeframe: onboarding.str('timeframe'),
      completedAt: onboarding.date('completed_at'),
      claim: claim is Map ? _claim(asJsonMap(claim)) : null,
      engine: _engine(json.nested('engine')),
      fastTrack: json.boolean('fast_track') ?? false,
    );
  }

  static BusinessClaim _claim(JsonMap json) => BusinessClaim(
    id: json.str('id') ?? '',
    status: json.str('status') ?? 'unknown',
    leadId: json.str('lead_id'),
    businessId: json.str('business_id'),
    matchMethod: json.str('match_method'),
    matchedFields: json.stringList('matched_fields'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static OnboardingEngine _engine(JsonMap json) {
    final estimate = json['timeframe_estimate'];
    return OnboardingEngine(
      status: json.str('status') ?? 'in_progress',
      progressPercent: json.integer('progress_percent') ?? 0,
      steps: json
          .nestedList('steps')
          .map(
            (step) => EngineStep(
              key: step.str('key') ?? '',
              done: step.boolean('done') ?? false,
            ),
          )
          .toList(growable: false),
      nextActions: json.stringList('next_actions'),
      topNeeds: json.stringList('top_needs'),
      offers: json
          .nestedList('offers')
          .map(
            (offer) => OnboardingOffer(
              need: offer.str('need') ?? '',
              serviceSlug: offer.str('service_slug') ?? '',
              title: offer.str('title') ?? '',
              basis: offer.str('basis'),
              price: offer.str('price'),
            ),
          )
          .toList(growable: false),
      phoneVerified: json.boolean('phone_verified') ?? false,
      claimStatus: json.str('claim_status') ?? 'none',
      timeframeEstimate: estimate is Map
          ? TimeframeEstimate(
              basis: asJsonMap(estimate).str('basis'),
              estimatedDays: asJsonMap(estimate).integer('estimated_days'),
              label: asJsonMap(estimate).str('label'),
            )
          : null,
    );
  }

  static OtpRequestResult otpRequest(JsonMap json) => OtpRequestResult(
    status: json.str('status') ?? 'unknown',
    channel: json.str('channel'),
    delivery: json.str('delivery'),
    expiresInSeconds: json.integer('expires_in_seconds'),
    message: json.str('message'),
  );

  static OtpVerifyResult otpVerify(JsonMap json) =>
      OtpVerifyResult(status: json.str('status') ?? 'unknown');

  static PhoneUpdateResult phoneUpdate(JsonMap json) => PhoneUpdateResult(
    phone: json.str('phone') ?? '',
    phoneVerification: json.str('phone_verification') ?? 'not_configured',
  );

  static BusinessLookupResult lookup(JsonMap json) => BusinessLookupResult(
    found: json.boolean('found') ?? false,
    question: json.str('question'),
    candidates: json
        .nestedList('candidates')
        .map(
          (candidate) => BusinessCandidate(
            id: candidate.str('id') ?? '',
            businessName: candidate.str('business_name') ?? '',
            category: candidate.str('category'),
            industryGroup: candidate.str('industry_group'),
            city: candidate.str('city'),
            countryCode: candidate.str('country_code'),
            websiteUrl: candidate.str('website_url'),
            instagram: candidate.str('instagram'),
            facebook: candidate.str('facebook'),
            telegram: candidate.str('telegram'),
            rating: candidate.decimal('rating'),
            reviewCount: candidate.integer('review_count'),
            matchMethod: candidate.str('match_method'),
          ),
        )
        .toList(growable: false),
  );

  static ClaimResult claim(JsonMap json) => ClaimResult(
    claimId: json.str('claim_id') ?? '',
    businessId: json.str('business_id'),
    leadId: json.str('lead_id'),
    status: json.str('status') ?? 'unknown',
    nextStep: json.str('next_step'),
    message: json.str('message'),
  );
}
