import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';

/// Client-side guards mirroring backend validation, so obviously
/// invalid submissions never round-trip. The server stays authoritative
/// and its error envelope is shown verbatim when it disagrees.
String? validateContactDraft(ContactDraft draft) =>
    draft.fullName.trim().isEmpty ? 'Full name must not be empty.' : null;

String? validateAccountDraft(AccountDraft draft) =>
    draft.name.trim().isEmpty ? 'Name must not be empty.' : null;

String? validateContactPointDraft(ContactPointDraft draft) {
  if (!directoryChannels.contains(draft.channel)) {
    return 'Choose a channel.';
  }
  if (draft.value.trim().isEmpty) return 'Value must not be empty.';
  return null;
}

/// Subtitle line for a contact row; only real fields, never invented.
String contactSubtitle(DirectoryContact contact) {
  final parts = <String>[
    if (contact.jobTitle != null) contact.jobTitle!,
    if (contact.accountName != null) contact.accountName!,
  ];
  return parts.join(' · ');
}

String accountSubtitle(DirectoryAccount account) {
  final parts = <String>[
    if (account.relationshipType != null)
      account.relationshipType![0].toUpperCase() +
          account.relationshipType!.substring(1),
    if (account.industry != null) account.industry!,
    if (account.city != null) account.city!,
    if (account.countryCode != null) account.countryCode!,
    if (account.domain != null) account.domain!,
  ];
  return parts.join(' · ');
}
