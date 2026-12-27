import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';

/// Anti-corruption mappers: OpenAPI DTOs -> domain entities. Missing
/// fields stay null; nothing is invented.
abstract final class GrowthModels {
  static ContactSubmission submission(JsonMap json) => ContactSubmission(
    id: json.str('id') ?? '',
    name: json.str('name') ?? '',
    email: json.str('email') ?? '',
    message: json.str('message') ?? '',
    status: json.str('status') ?? '',
    company: json.str('company'),
    serviceInterest: json.str('service_interest'),
    sourcePage: json.str('source_page'),
    consentGivenAt: json.date('consent_given_at'),
    readAt: json.date('read_at'),
    archivedAt: json.date('archived_at'),
    convertedAt: json.date('converted_at'),
    convertedLeadId: json.str('converted_lead_id'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static Page<ContactSubmission> submissionPage(JsonMap json) => Page(
    items: json.nestedList('items').map(submission).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static ConvertResult convertResult(JsonMap json) {
    final lead = json.nested('lead');
    return ConvertResult(
      submission: submission(json.nested('submission')),
      leadId: lead.str('id') ?? '',
      leadName: lead.str('business_name') ?? '',
    );
  }

  /// Exact ConvertContactSubmissionRequest fields; empty = omitted
  /// so backend defaults apply.
  static JsonMap convertBody(ConvertDraft draft) => {
    if (draft.businessName != null && draft.businessName!.trim().isNotEmpty)
      'business_name': draft.businessName!.trim(),
    if (draft.category != null && draft.category!.trim().isNotEmpty)
      'category': draft.category!.trim(),
    if (draft.city != null && draft.city!.trim().isNotEmpty)
      'city': draft.city!.trim(),
  };

  static SegmentDefinition definition(JsonMap json) => SegmentDefinition(
    search: json.str('search'),
    category: json.str('category'),
    city: json.str('city'),
    countryCode: json.str('country_code'),
    status: json.str('status'),
    segment: json.str('segment'),
    hasChannel: json.str('has_channel'),
    minRating: json.decimal('min_rating'),
    minReviewCount: json.integer('min_review_count'),
    assignedTo: json.str('assigned_to'),
    tagIds: json.stringList('tag_ids'),
  );

  static SavedSegment segment(JsonMap json) => SavedSegment(
    id: json.str('id') ?? '',
    name: json.str('name') ?? '',
    definition: definition(json.nested('definition')),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static Page<SavedSegment> segmentPage(JsonMap json) => Page(
    items: json.nestedList('items').map(segment).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  /// Exact SegmentDefinitionDto fields. On patch the whole
  /// definition is sent (the backend replaces it when present), so
  /// cleared fields really clear instead of pretending to.
  static JsonMap definitionBody(SegmentDefinition d) => {
    'search': _clean(d.search),
    'category': _clean(d.category),
    'city': _clean(d.city),
    'country_code': _clean(d.countryCode)?.toUpperCase(),
    'status': d.status,
    'segment': d.segment,
    'has_channel': d.hasChannel,
    'min_rating': d.minRating,
    'min_review_count': d.minReviewCount,
    'assigned_to': _clean(d.assignedTo),
    'tag_ids': d.tagIds,
  };

  static String? _clean(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Exact CreateSavedSegmentRequest / PatchSavedSegmentRequest.
  static JsonMap segmentBody(SegmentDraft draft) => {
    'name': draft.name.trim(),
    'definition': definitionBody(draft.definition),
  };

  static SegmentLead segmentLead(JsonMap json) => SegmentLead(
    id: json.str('id') ?? '',
    businessName: json.str('business_name') ?? '',
    category: json.str('category'),
    city: json.str('city'),
    countryCode: json.str('country_code'),
    status: json.str('status'),
    segment: json.str('segment'),
    rating: json.decimal('rating'),
    reviewCount: json.integer('review_count'),
  );

  static Page<SegmentLead> segmentLeadPage(JsonMap json) => Page(
    items: json.nestedList('items').map(segmentLead).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static SenderProfile senderProfile(JsonMap json) => SenderProfile(
    id: json.str('id') ?? '',
    channel: json.str('channel') ?? '',
    displayName: json.str('display_name') ?? '',
    handleOrAddress: json.str('handle_or_address') ?? '',
    profileUrl: json.str('profile_url'),
    signature: json.str('signature'),
    isDefault: json.boolean('is_default') ?? false,
    isActive: json.boolean('is_active') ?? true,
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static List<SenderProfile> senderProfileList(JsonMap json) =>
      json.nestedList('items').map(senderProfile).toList();

  /// Exact SenderProfileRequest fields.
  static JsonMap senderProfileBody(SenderProfileDraft draft) => {
    'channel': draft.channel,
    'display_name': draft.displayName.trim(),
    'handle_or_address': draft.handleOrAddress.trim(),
    'profile_url': _clean(draft.profileUrl),
    'signature': _clean(draft.signature),
    'is_default': ?draft.isDefault,
    'is_active': ?draft.isActive,
  };
}
