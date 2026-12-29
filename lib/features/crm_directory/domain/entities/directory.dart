/// CRM directory aggregates (contacts + accounts) from the real API.
/// Pure Dart; fields mirror ContactResponse / AccountResponse /
/// ContactPointResponse in the backend OpenAPI contract.
final class DirectoryContact {
  const DirectoryContact({
    required this.id,
    required this.fullName,
    this.accountId,
    this.accountName,
    this.jobTitle,
    this.notes,
    this.isDecisionMaker,
    this.decisionRole,
    this.contactPoints = const [],
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String fullName;
  final String? accountId;
  final String? accountName;
  final String? jobTitle;
  final String? notes;

  /// Decision-maker flag/role. The plain ContactResponse does not
  /// carry them, so they stay null (not reported) until the
  /// decision-maker PATCH response reports the full contact row —
  /// never guessed as false.
  final bool? isDecisionMaker;
  final String? decisionRole;

  /// Populated by the server only when the session holds
  /// `fields.lead.contact.view`; otherwise the server sends an empty
  /// list so contact values never leak to plain `contacts.view`.
  final List<DirectoryContactPoint> contactPoints;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

final class DirectoryAccount {
  const DirectoryAccount({
    required this.id,
    required this.name,
    this.domain,
    this.industry,
    this.city,
    this.countryCode,
    this.notes,
    this.contactCount,
    this.opportunityCount,
    this.relationshipType,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String name;
  final String? domain;
  final String? industry;
  final String? city;
  final String? countryCode;
  final String? notes;
  final int? contactCount;
  final int? opportunityCount;

  /// Backend relationship_type (prospect/customer/partner/vendor/
  /// competitor/other). Present on the by-relationship list and the
  /// relationship PATCH response; the plain account DTO does not
  /// carry it, so it stays null there — never guessed.
  final String? relationshipType;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// One reachable channel value (email/phone/…) on a contact or account.
final class DirectoryContactPoint {
  const DirectoryContactPoint({
    required this.id,
    required this.channel,
    required this.value,
    this.isPrimary = false,
    this.isVerified = false,
    this.doNotContact = false,
    this.source,
  });
  final String id;

  /// Backend ContactChannelDto value, shown verbatim/humanized.
  final String channel;
  final String value;
  final bool isPrimary;
  final bool isVerified;
  final bool doNotContact;
  final String? source;
}

/// Channels accepted by CreateContactPointRequest (OpenAPI enum).
const directoryChannels = <String>[
  'email',
  'phone',
  'mobile',
  'whatsapp',
  'telegram',
  'website',
  'instagram',
  'facebook',
  'linkedin',
];

/// Write payload for create/patch contact. Null optional fields are
/// omitted on create; on patch the caller sends only changed fields
/// (the backend treats absent as unchanged and cannot clear to null
/// through this contract, so the UI never pretends it can).
final class ContactDraft {
  const ContactDraft({
    required this.fullName,
    this.accountId,
    this.jobTitle,
    this.notes,
  });
  final String fullName;
  final String? accountId;
  final String? jobTitle;
  final String? notes;
}

final class AccountDraft {
  const AccountDraft({
    required this.name,
    this.domain,
    this.industry,
    this.city,
    this.countryCode,
    this.notes,
  });
  final String name;
  final String? domain;
  final String? industry;
  final String? city;
  final String? countryCode;
  final String? notes;
}

final class ContactPointDraft {
  const ContactPointDraft({
    required this.channel,
    required this.value,
    this.isPrimary = false,
    this.doNotContact = false,
  });
  final String channel;
  final String value;
  final bool isPrimary;
  final bool doNotContact;
}

/// Exact relationship_type enum (backend RELATIONSHIP_TYPES +
/// PatchRelationshipRequest description).
const accountRelationshipTypes = <String>[
  'prospect',
  'customer',
  'partner',
  'vendor',
  'competitor',
  'other',
];

/// Which aggregate a contact point hangs off.
enum DirectoryTarget { contact, account }
