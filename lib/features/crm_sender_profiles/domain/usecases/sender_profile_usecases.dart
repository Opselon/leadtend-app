import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';

/// Display label for a channel. Known channels get their
/// proper name; anything else is shown exactly as the server
/// returned it.
String senderChannelLabel(String channel) => switch (channel) {
  'whatsapp' => 'WhatsApp',
  'instagram' => 'Instagram',
  'email' => 'Email',
  _ => channel,
};

/// Mirrors the backend validation (`SenderIdentityProfile::
/// validate` plus the channel parse), with the same messages.
/// Returns an error message, or null when the input is
/// sendable. The server stays the authority; its errors are
/// shown verbatim.
String? validateSenderProfileInput(SenderProfileInput input) {
  if (!senderProfileChannels.contains(input.channel)) {
    return 'unknown sender channel: ${input.channel}';
  }
  if (input.displayName.trim().isEmpty) {
    return 'display_name must not be empty';
  }
  final handle = input.handleOrAddress.trim();
  if (handle.isEmpty) {
    return 'handle_or_address must not be empty';
  }
  switch (input.channel) {
    case 'email':
      final parts = handle.split('@');
      final valid =
          parts.length == 2 &&
          parts[0].isNotEmpty &&
          parts[1].contains('.') &&
          !handle.contains(RegExp(r'\s'));
      if (!valid) {
        return 'email sender identity must be an email address';
      }
    case 'instagram':
      if (handle.contains(RegExp(r'\s'))) {
        return 'instagram handle must not contain spaces';
      }
    case 'whatsapp':
      final digits = handle.replaceAll(RegExp(r'[^0-9]'), '').length;
      if (digits < 7) {
        return 'whatsapp sender identity must be a phone number';
      }
  }
  return null;
}

/// Client-side search over the already-loaded profiles:
/// display name, handle/address, channel (raw and label),
/// profile URL and signature, case-insensitively. This never
/// pretends to search profiles that are not loaded (the
/// channel filter is the server-side one).
List<SenderProfile> filterSenderProfiles(
  List<SenderProfile> profiles, {
  String query = '',
}) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return profiles;
  return profiles.where((profile) {
    return profile.displayName.toLowerCase().contains(needle) ||
        profile.handleOrAddress.toLowerCase().contains(needle) ||
        profile.channel.toLowerCase().contains(needle) ||
        senderChannelLabel(profile.channel).toLowerCase().contains(needle) ||
        (profile.profileUrl?.toLowerCase().contains(needle) ?? false) ||
        (profile.signature?.toLowerCase().contains(needle) ?? false);
  }).toList();
}
