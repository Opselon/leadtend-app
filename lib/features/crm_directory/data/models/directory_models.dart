import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';

/// Anti-corruption mappers: OpenAPI DTOs -> domain entities. Missing
/// fields stay null; nothing is invented.
abstract final class DirectoryModels {
  static DirectoryContactPoint point(JsonMap json) => DirectoryContactPoint(
    id: json.str('id') ?? '',
    channel: json.str('channel') ?? '',
    value: json.str('value_raw') ?? json.str('value_normalized') ?? '',
    isPrimary: json.boolean('is_primary') ?? false,
    isVerified: json.boolean('is_verified') ?? false,
    doNotContact: json.boolean('do_not_contact') ?? false,
    source: json.str('source'),
  );

  static DirectoryContact contact(JsonMap json) => DirectoryContact(
    id: json.str('id') ?? '',
    fullName: json.str('full_name') ?? '',
    accountId: json.str('account_id'),
    accountName: json.str('account_name'),
    jobTitle: json.str('job_title'),
    notes: json.str('notes'),
    isDecisionMaker: json.boolean('is_decision_maker'),
    decisionRole: json.str('decision_role'),
    contactPoints: json.nestedList('contact_points').map(point).toList(),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static DirectoryAccount account(JsonMap json) => DirectoryAccount(
    id: json.str('id') ?? '',
    name: json.str('name') ?? '',
    domain: json.str('domain'),
    industry: json.str('industry'),
    city: json.str('city'),
    countryCode: json.str('country_code'),
    notes: json.str('notes'),
    contactCount: json.integer('contact_count'),
    opportunityCount: json.integer('opportunity_count'),
    relationshipType: json.str('relationship_type'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static Page<DirectoryContact> contactPage(JsonMap json) => Page(
    items: json.nestedList('items').map(contact).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static Page<DirectoryAccount> accountPage(JsonMap json) => Page(
    items: json.nestedList('items').map(account).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static List<DirectoryContactPoint> pointList(JsonMap json) =>
      json.nestedList('items').map(point).toList();

  /// Exact CreateContactRequest / PatchContactRequest fields.
  static JsonMap contactBody(ContactDraft draft) => {
    'full_name': draft.fullName.trim(),
    if (draft.accountId != null) 'account_id': draft.accountId,
    if (draft.jobTitle != null && draft.jobTitle!.trim().isNotEmpty)
      'job_title': draft.jobTitle!.trim(),
    if (draft.notes != null && draft.notes!.trim().isNotEmpty)
      'notes': draft.notes!.trim(),
  };

  /// Exact CreateAccountRequest / PatchAccountRequest fields.
  static JsonMap accountBody(AccountDraft draft) => {
    'name': draft.name.trim(),
    if (draft.domain != null && draft.domain!.trim().isNotEmpty)
      'domain': draft.domain!.trim(),
    if (draft.industry != null && draft.industry!.trim().isNotEmpty)
      'industry': draft.industry!.trim(),
    if (draft.city != null && draft.city!.trim().isNotEmpty)
      'city': draft.city!.trim(),
    if (draft.countryCode != null && draft.countryCode!.trim().isNotEmpty)
      'country_code': draft.countryCode!.trim().toUpperCase(),
    if (draft.notes != null && draft.notes!.trim().isNotEmpty)
      'notes': draft.notes!.trim(),
  };

  /// Exact PatchDecisionMakerRequest fields. A blank role is sent
  /// as null: the server writes decision_role verbatim, so null
  /// clears it (documented in the UI).
  static JsonMap decisionMakerBody({
    required bool isDecisionMaker,
    String? decisionRole,
  }) => {
    'is_decision_maker': isDecisionMaker,
    'decision_role': (decisionRole == null || decisionRole.trim().isEmpty)
        ? null
        : decisionRole.trim(),
  };

  /// Exact PatchRelationshipRequest fields.
  static JsonMap relationshipBody(String relationshipType) => {
    'relationship_type': relationshipType,
  };

  /// Exact CreateContactPointRequest fields.
  static JsonMap pointBody(ContactPointDraft draft) => {
    'channel': draft.channel,
    'value': draft.value.trim(),
    'is_primary': draft.isPrimary,
    'do_not_contact': draft.doNotContact,
  };
}
