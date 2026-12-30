// Pure-Dart customer onboarding entities (wave 63): email OTP,
// phone capture, business lookup/claim, needs capture and the
// deterministic setup engine.
//
// Shapes verified against the backend handler
// (`apps/api/src/features/onboarding.rs`): flat JSON envelopes, no
// step-up. Reads need `customer.onboarding.view`; every mutation
// needs `customer.onboarding.manage`, enforced server-side. Email
// and phone are the caller's own PII: live-only, never cached or
// logged by the client. SMS delivery is never faked server-side —
// an unconfigured provider answers an honest status the UI shows
// verbatim.

/// One selectable business need from the server's closed catalog
/// (`NEED_SERVICES` in the backend). Unknown needs are rejected by
/// the server at save time.
final class OnboardingNeed {
  const OnboardingNeed(this.key, this.label);
  final String key;
  final String label;
}

const onboardingNeedCatalog = <OnboardingNeed>[
  OnboardingNeed('website', 'Website'),
  OnboardingNeed('crm', 'Customer CRM'),
  OnboardingNeed('online_booking', 'Online booking'),
  OnboardingNeed('lead_generation', 'Lead generation'),
  OnboardingNeed('support', 'Customer support'),
  OnboardingNeed('ecommerce', 'Online store'),
  OnboardingNeed('mobile_app', 'Mobile app'),
  OnboardingNeed('analytics', 'Analytics & KPIs'),
];

String onboardingNeedLabel(String key) {
  for (final need in onboardingNeedCatalog) {
    if (need.key == key) return need.label;
  }
  return key.replaceAll('_', ' ');
}

/// One selectable timeframe (server's closed set).
final class OnboardingTimeframe {
  const OnboardingTimeframe(this.key, this.label);
  final String key;
  final String label;
}

const onboardingTimeframes = <OnboardingTimeframe>[
  OnboardingTimeframe('immediate', 'Right away'),
  OnboardingTimeframe('30_days', 'Within 30 days'),
  OnboardingTimeframe('90_days', 'Within 90 days'),
  OnboardingTimeframe('exploring', 'Just exploring'),
];

/// Server bounds, mirrored for form validation only — the server
/// re-validates and its refusal surfaces verbatim.
abstract final class OnboardingRules {
  static const otpLength = 6;
  static const maxGoals = 8;
  static const maxGoalLength = 80;
  static const maxNeeds = 8;
  static const minPhoneDigits = 7;
  static const maxPhoneDigits = 15;

  /// Closed `source` set accepted by `PUT .../needs`. The client
  /// only ever echoes the stored value back so saving needs never
  /// clobbers a support-invite fast track.
  static const sources = <String>{
    'self_service',
    'support_invite',
    'google',
    'email',
  };
}

/// Human label for one engine step key; unknown keys degrade to
/// the raw key with underscores spaced, never invented meaning.
String onboardingStepLabel(String key) => switch (key) {
  'email_verified' => 'Verify your email',
  'phone_added' => 'Add your phone number',
  'business_claimed' => 'Claim your business',
  'needs_captured' => 'Tell us what you need',
  'ownership_verified' => 'Ownership verified',
  _ => key.replaceAll('_', ' '),
};

final class EngineStep {
  const EngineStep({required this.key, required this.done});
  final String key;
  final bool done;
  String get label => onboardingStepLabel(key);
}

/// One suggested service for a selected need. [price] is the
/// server's label only (today `see_pricing_api`); the client never
/// invents a price.
final class OnboardingOffer {
  const OnboardingOffer({
    required this.need,
    required this.serviceSlug,
    required this.title,
    this.basis,
    this.price,
  });
  final String need;
  final String serviceSlug;
  final String title;

  /// Why this offer exists, e.g. `selected_need`.
  final String? basis;

  /// Server price label, e.g. `see_pricing_api`.
  final String? price;
}

/// Remaining-setup estimate. Always labelled estimate-only by the
/// server; never a promise about business outcomes.
final class TimeframeEstimate {
  const TimeframeEstimate({this.basis, this.estimatedDays, this.label});
  final String? basis;
  final int? estimatedDays;

  /// Server label, e.g. `estimate_only`.
  final String? label;
}

/// Deterministic engine view over stored facts only.
final class OnboardingEngine {
  const OnboardingEngine({
    required this.status,
    required this.progressPercent,
    required this.steps,
    required this.nextActions,
    required this.topNeeds,
    required this.offers,
    required this.phoneVerified,
    required this.claimStatus,
    this.timeframeEstimate,
  });

  /// `in_progress` | `awaiting_ownership_verification` | `complete`.
  final String status;
  final int progressPercent;
  final List<EngineStep> steps;
  final List<String> nextActions;
  final List<String> topNeeds;
  final List<OnboardingOffer> offers;
  final bool phoneVerified;

  /// `none` | `pending` | `verified` | other server status.
  final String claimStatus;
  final TimeframeEstimate? timeframeEstimate;
}

/// The caller's latest business ownership claim. Stays `pending`
/// until the business-verification workflow decides.
final class BusinessClaim {
  const BusinessClaim({
    required this.id,
    required this.status,
    this.leadId,
    this.businessId,
    this.matchMethod,
    this.matchedFields = const [],
    this.createdAt,
    this.updatedAt,
  });
  final String id;

  /// `pending` | `verified` | other server status.
  final String status;
  final String? leadId;
  final String? businessId;

  /// `phone` | `website` | `name_city` | `manual`.
  final String? matchMethod;
  final List<String> matchedFields;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPending => status == 'pending';
  bool get isVerified => status == 'verified';
}

/// Full onboarding state (`GET /api/v1/customer/onboarding`, also
/// returned by `PUT .../needs`). [email] and [phone] are live-only
/// PII: render, never cache or log.
final class OnboardingState {
  const OnboardingState({
    required this.emailVerified,
    required this.phoneVerification,
    required this.goals,
    required this.needs,
    required this.engine,
    required this.fastTrack,
    this.email,
    this.phone,
    this.phoneVerifiedAt,
    this.source,
    this.inviteReference,
    this.currentStep,
    this.timeframe,
    this.completedAt,
    this.claim,
  });

  final String? email;
  final bool emailVerified;
  final String? phone;
  final DateTime? phoneVerifiedAt;

  /// `provider_configured` | `not_configured` (SMS provider state,
  /// honest server-side; a configured key alone still does not
  /// fake delivery — see [OtpRequestResult]).
  final String phoneVerification;

  /// Stored origin, e.g. `support_invite` (fast track).
  final String? source;
  final String? inviteReference;
  final String? currentStep;
  final List<String> goals;
  final List<String> needs;
  final String? timeframe;
  final DateTime? completedAt;
  final BusinessClaim? claim;
  final OnboardingEngine engine;
  final bool fastTrack;

  bool get phoneVerified => engine.phoneVerified || phoneVerifiedAt != null;
  bool get smsProviderConfigured => phoneVerification == 'provider_configured';
}

/// OTP request outcome. For email: `requested` (code emailed,
/// never returned) or `already_verified`. For phone the server
/// never fakes SMS: `not_configured` / `provider_not_integrated`
/// with `delivery: none` and an honest [message].
final class OtpRequestResult {
  const OtpRequestResult({
    required this.status,
    this.channel,
    this.delivery,
    this.expiresInSeconds,
    this.message,
  });
  final String status;
  final String? channel;
  final String? delivery;
  final int? expiresInSeconds;
  final String? message;

  bool get alreadyVerified => status == 'already_verified';
  bool get requested => status == 'requested';
  bool get smsUnavailable =>
      status == 'not_configured' || status == 'provider_not_integrated';
}

/// OTP verify outcome: `email_verified` | `phone_verified`.
final class OtpVerifyResult {
  const OtpVerifyResult({required this.status});
  final String status;
}

/// Phone save outcome: the normalized number plus the honest SMS
/// provider state.
final class PhoneUpdateResult {
  const PhoneUpdateResult({
    required this.phone,
    required this.phoneVerification,
  });
  final String phone;
  final String phoneVerification;
  bool get smsProviderConfigured => phoneVerification == 'provider_configured';
}

/// Business lookup query. The server requires phone OR website OR
/// business name + city.
final class BusinessLookupInput {
  const BusinessLookupInput({
    this.phone,
    this.website,
    this.businessName,
    this.city,
  });
  final String? phone;
  final String? website;
  final String? businessName;
  final String? city;

  /// Mirrors the server gate for form enablement only.
  bool get isSearchable {
    final digits = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= OnboardingRules.minPhoneDigits) return true;
    final site = (website ?? '').trim();
    if (site.contains('.') && !site.contains(' ')) return true;
    return (businessName ?? '').trim().length >= 2 &&
        (city ?? '').trim().isNotEmpty;
  }
}

/// One public-facts business candidate from lookup. No internal
/// lead data is exposed by the server.
final class BusinessCandidate {
  const BusinessCandidate({
    required this.id,
    required this.businessName,
    this.category,
    this.industryGroup,
    this.city,
    this.countryCode,
    this.websiteUrl,
    this.instagram,
    this.facebook,
    this.telegram,
    this.rating,
    this.reviewCount,
    this.matchMethod,
  });
  final String id;
  final String businessName;
  final String? category;
  final String? industryGroup;
  final String? city;
  final String? countryCode;
  final String? websiteUrl;
  final String? instagram;
  final String? facebook;
  final String? telegram;
  final double? rating;
  final int? reviewCount;

  /// How this candidate matched: `phone` | `website` | `name_city`.
  final String? matchMethod;
}

final class BusinessLookupResult {
  const BusinessLookupResult({
    required this.found,
    required this.candidates,
    this.question,
  });
  final bool found;

  /// Server question, e.g. `Is this your business?` (null when
  /// nothing matched).
  final String? question;
  final List<BusinessCandidate> candidates;
}

/// Claim input. With [leadId] the server re-matches phone /
/// website / name+city, so claiming a lookup candidate must resend
/// the matching lookup fields. Without [leadId] this is a manual
/// claim and [businessName] is required.
final class ClaimBusinessInput {
  const ClaimBusinessInput({
    this.leadId,
    this.businessName,
    this.phone,
    this.website,
    this.city,
    this.country,
    this.category,
  });
  final String? leadId;
  final String? businessName;
  final String? phone;
  final String? website;
  final String? city;
  final String? country;
  final String? category;
}

/// Claim creation outcome (201): always `pending` verification.
final class ClaimResult {
  const ClaimResult({
    required this.claimId,
    required this.status,
    this.businessId,
    this.leadId,
    this.nextStep,
    this.message,
  });
  final String claimId;
  final String? businessId;
  final String? leadId;
  final String status;
  final String? nextStep;

  /// Honest server message about pending verification.
  final String? message;
}

/// Needs save input. [goals] and [needs] are always sent (the
/// server requires both arrays). [source] / [inviteReference] echo
/// the stored values so a save never clobbers the fast track.
final class NeedsInput {
  const NeedsInput({
    required this.goals,
    required this.needs,
    this.timeframe,
    this.source,
    this.inviteReference,
  });
  final List<String> goals;
  final List<String> needs;
  final String? timeframe;
  final String? source;
  final String? inviteReference;
}
