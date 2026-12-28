import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';

/// Anti-corruption mappers: communication-template DTOs ->
/// domain entities. Verified against the backend source: list
/// rows are `to_jsonb(t)`; create returns the bare row inside
/// `{data}`. Missing fields stay null/empty; nothing is
/// invented.
abstract final class CommunicationTemplateModels {
  static CommunicationTemplate template(JsonMap json) => CommunicationTemplate(
    id: json.str('id') ?? '',
    workspaceId: json.str('workspace_id') ?? '',
    name: json.str('name') ?? '',
    channel: json.str('channel') ?? '',
    subject: json.str('subject'),
    body: json.str('body') ?? '',
    isActive: json.boolean('is_active') ?? false,
    createdBy: json.str('created_by'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static CommunicationTemplatePage page(JsonMap json) {
    final templates = json.nestedList('items').map(template).toList();
    return CommunicationTemplatePage(
      templates: templates,
      total: json.integer('total') ?? templates.length,
    );
  }

  static CommunicationTemplate dataTemplate(JsonMap json) =>
      template(json.nested('data'));

  /// Exact request keys only. The name is trimmed (the server
  /// trims it too); the body is sent as written so template
  /// formatting is preserved; an empty subject is explicit null.
  static JsonMap body(CommunicationTemplateInput input) => {
    'name': input.name.trim(),
    'channel': input.channel,
    'subject': _clean(input.subject),
    'body': input.body,
  };

  static String? _clean(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
