import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';

/// Display label for a channel value. Known channels get their
/// proper name; anything else is shown exactly as the server
/// returned it.
String communicationChannelLabel(String channel) => switch (channel) {
  'email' => 'Email',
  'whatsapp' => 'WhatsApp',
  'instagram' => 'Instagram',
  'telegram' => 'Telegram',
  'sms' => 'SMS',
  'other' => 'Other',
  _ => channel,
};

/// Mirrors the backend validation: after trimming, the name and
/// body must not be empty, and the channel must be one of
/// [communicationTemplateChannels] (the server answers 422 with
/// these messages). Returns an error message, or null when the
/// input is sendable.
String? validateCommunicationTemplateInput(CommunicationTemplateInput input) {
  if (input.name.trim().isEmpty || input.body.trim().isEmpty) {
    return 'name and body must not be empty';
  }
  if (!communicationTemplateChannels.contains(input.channel)) {
    return 'channel must be one of: '
        '${communicationTemplateChannels.join(', ')}';
  }
  return null;
}

/// Client-side search over the already-loaded page(s): name,
/// channel, subject and body, case-insensitively. The channel
/// filter itself is server-side; this never pretends to search
/// templates that are not loaded.
List<CommunicationTemplate> filterCommunicationTemplates(
  List<CommunicationTemplate> templates, {
  String query = '',
}) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return templates;
  return templates.where((template) {
    return template.name.toLowerCase().contains(needle) ||
        template.channel.toLowerCase().contains(needle) ||
        communicationChannelLabel(template.channel)
            .toLowerCase()
            .contains(needle) ||
        (template.subject?.toLowerCase().contains(needle) ?? false) ||
        template.body.toLowerCase().contains(needle);
  }).toList();
}
