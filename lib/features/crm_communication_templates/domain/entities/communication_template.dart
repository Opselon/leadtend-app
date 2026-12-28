/// Communication-template domain (wave 32): record-only staff
/// templates (`engagement.communication_templates`). A template
/// is a stored record for a channel; nothing is sent from here
/// and the backend exposes no update or delete operation for
/// this resource. Nothing in this feature is cached on device.
library;

/// Channels accepted by the backend (`TEMPLATE_CHANNELS`, also
/// the table CHECK constraint). Unknown channel values returned
/// by the server still render verbatim.
const communicationTemplateChannels = [
  'email',
  'whatsapp',
  'instagram',
  'telegram',
  'sms',
  'other',
];

/// One communication template (bare row: list `items` entries and
/// the create response's `data` object). [isActive] defaults to
/// true server-side and cannot be changed through this API.
final class CommunicationTemplate {
  const CommunicationTemplate({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.channel,
    this.subject,
    required this.body,
    required this.isActive,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String workspaceId;
  final String name;
  final String channel;
  final String? subject;
  final String body;
  final bool isActive;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// One page of templates plus the unpaginated server total.
final class CommunicationTemplatePage {
  const CommunicationTemplatePage({
    required this.templates,
    required this.total,
  });
  final List<CommunicationTemplate> templates;
  final int total;
}

/// Create inputs (`CreateTemplateRequest`). The server trims the
/// name, stores the body exactly as sent, and answers 422 when
/// the trimmed name or body is empty or the channel is unknown.
/// An empty subject is sent as explicit null.
final class CommunicationTemplateInput {
  const CommunicationTemplateInput({
    required this.name,
    required this.channel,
    this.subject,
    required this.body,
  });
  final String name;
  final String channel;
  final String? subject;
  final String body;
}
