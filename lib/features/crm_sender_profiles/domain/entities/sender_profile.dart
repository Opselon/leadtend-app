/// Sender-profile domain (wave 34): display-identity profiles
/// per channel (WhatsApp number, Instagram handle, email
/// address as shown to recipients). Display identity only —
/// never a credential, and nothing here sends a message.
/// Nothing in this feature is cached on device.
library;

/// Channels accepted by the backend. Unknown channel values
/// returned by the server still render verbatim.
const senderProfileChannels = ['whatsapp', 'instagram', 'email'];

/// One sender profile (bare row: list `items` entries and the
/// create/update response).
final class SenderProfile {
  const SenderProfile({
    required this.id,
    required this.workspaceId,
    required this.channel,
    required this.displayName,
    required this.handleOrAddress,
    this.profileUrl,
    this.signature,
    required this.isDefault,
    required this.isActive,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String workspaceId;
  final String channel;
  final String displayName;
  final String handleOrAddress;
  final String? profileUrl;
  final String? signature;
  final bool isDefault;
  final bool isActive;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// Create/update inputs (`SenderProfileRequest`). Update is a
/// full replace: omitted `is_default` defaults to false and
/// omitted `is_active` to true on the server, so both flags
/// are always sent explicitly, as are empty profile URL /
/// signature as explicit null.
final class SenderProfileInput {
  const SenderProfileInput({
    required this.channel,
    required this.displayName,
    required this.handleOrAddress,
    this.profileUrl,
    this.signature,
    this.isDefault = false,
    this.isActive = true,
  });
  final String channel;
  final String displayName;
  final String handleOrAddress;
  final String? profileUrl;
  final String? signature;
  final bool isDefault;
  final bool isActive;
}
