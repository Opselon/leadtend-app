/// Growth aggregates from the real API: contact-submission triage,
/// saved lead segments and sender profiles. Pure Dart; fields mirror
/// ContactSubmissionResponse / SavedSegmentResponse /
/// SenderProfileResponse in the backend OpenAPI contract.
final class ContactSubmission {
  const ContactSubmission({
    required this.id,
    required this.name,
    required this.email,
    required this.message,
    required this.status,
    this.company,
    this.serviceInterest,
    this.sourcePage,
    this.consentGivenAt,
    this.readAt,
    this.archivedAt,
    this.convertedAt,
    this.convertedLeadId,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String name;
  final String email;
  final String message;

  /// Backend enum: new | read | replied | archived.
  final String status;
  final String? company;
  final String? serviceInterest;
  final String? sourcePage;
  final DateTime? consentGivenAt;
  final DateTime? readAt;
  final DateTime? archivedAt;
  final DateTime? convertedAt;
  final String? convertedLeadId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isNew => status == 'new';
  bool get isArchived => status == 'archived';
  bool get isConverted => convertedLeadId != null;
}

/// Optional overrides for convert; empty fields are omitted and the
/// backend defaults apply (company, else sender name). Nothing is
/// inferred client-side.
final class ConvertDraft {
  const ConvertDraft({this.businessName, this.category, this.city});
  final String? businessName;
  final String? category;
  final String? city;
}

final class ConvertResult {
  const ConvertResult({
    required this.submission,
    required this.leadId,
    required this.leadName,
  });
  final ContactSubmission submission;
  final String leadId;
  final String leadName;
}

/// Typed saved-segment filter (SegmentDefinitionDto). All fields
/// optional; set fields are ANDed server-side. `hasChannel` requires a
/// contact point on that channel that is not do-not-contact;
/// `tagIds` requires ALL listed tags.
final class SegmentDefinition {
  const SegmentDefinition({
    this.search,
    this.category,
    this.city,
    this.countryCode,
    this.status,
    this.segment,
    this.hasChannel,
    this.minRating,
    this.minReviewCount,
    this.assignedTo,
    this.tagIds = const [],
  });
  final String? search;
  final String? category;
  final String? city;
  final String? countryCode;

  /// LeadStatusDto value.
  final String? status;

  /// SegmentDto value: no_website | website_upgrade.
  final String? segment;

  /// ContactChannelDto value.
  final String? hasChannel;
  final double? minRating;
  final int? minReviewCount;
  final String? assignedTo;
  final List<String> tagIds;

  bool get isEmpty =>
      search == null &&
      category == null &&
      city == null &&
      countryCode == null &&
      status == null &&
      segment == null &&
      hasChannel == null &&
      minRating == null &&
      minReviewCount == null &&
      assignedTo == null &&
      tagIds.isEmpty;
}

final class SavedSegment {
  const SavedSegment({
    required this.id,
    required this.name,
    required this.definition,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String name;
  final SegmentDefinition definition;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

final class SegmentDraft {
  const SegmentDraft({required this.name, required this.definition});
  final String name;
  final SegmentDefinition definition;
}

/// One lead matched by segment execute/apply. Only fields the list
/// response actually carries are modelled; contact points are empty
/// on list responses by contract and are never shown as "none".
final class SegmentLead {
  const SegmentLead({
    required this.id,
    required this.businessName,
    this.category,
    this.city,
    this.countryCode,
    this.status,
    this.segment,
    this.rating,
    this.reviewCount,
  });
  final String id;
  final String businessName;
  final String? category;
  final String? city;
  final String? countryCode;
  final String? status;
  final String? segment;
  final double? rating;
  final int? reviewCount;
}

/// Sender identity shown to recipients. Display identity only — the
/// backend contract states this is never a credential, and no
/// platform account is connected by creating one.
final class SenderProfile {
  const SenderProfile({
    required this.id,
    required this.channel,
    required this.displayName,
    required this.handleOrAddress,
    this.profileUrl,
    this.signature,
    this.isDefault = false,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });
  final String id;

  /// whatsapp | instagram | email (backend contract).
  final String channel;
  final String displayName;
  final String handleOrAddress;
  final String? profileUrl;
  final String? signature;
  final bool isDefault;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

final class SenderProfileDraft {
  const SenderProfileDraft({
    required this.channel,
    required this.displayName,
    required this.handleOrAddress,
    this.profileUrl,
    this.signature,
    this.isDefault,
    this.isActive,
  });
  final String channel;
  final String displayName;
  final String handleOrAddress;
  final String? profileUrl;
  final String? signature;
  final bool? isDefault;
  final bool? isActive;
}

/// Channels accepted by SenderProfileRequest (OpenAPI description).
const senderChannels = <String>['whatsapp', 'instagram', 'email'];

/// LeadStatusDto values, in pipeline order.
const leadStatuses = <String>[
  'new',
  'qualified',
  'contacted',
  'follow_up',
  'meeting',
  'proposal',
  'won',
  'lost',
];

/// SegmentDto values.
const prospectSegments = <String>['no_website', 'website_upgrade'];

/// ContactChannelDto values.
const contactChannels = <String>[
  'whatsapp',
  'instagram',
  'website',
  'email',
  'phone',
  'mobile',
  'telegram',
  'facebook',
  'linkedin',
];

/// ContactSubmissionStatusDto values.
const submissionStatuses = <String>['new', 'read', 'replied', 'archived'];
