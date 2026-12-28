import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';

/// Anti-corruption mappers: email-template DTOs -> domain
/// entities. Verified against the backend OpenAPI contract
/// (`EmailTemplateListResponse`, `EmailTemplateRequest`,
/// `EmailTemplateResponse`): bare objects, `{items}` list,
/// nullable subject/created_by, server-extracted variables.
/// Missing fields stay null; nothing is invented.
abstract final class EmailTemplateModels {
  static EmailTemplate template(JsonMap json) => EmailTemplate(
    id: json.str('id') ?? '',
    workspaceId: json.str('workspace_id') ?? '',
    name: json.str('name') ?? '',
    subject: json.str('subject'),
    body: json.str('body') ?? '',
    variables: json.stringList('variables'),
    isActive: json.boolean('is_active') ?? false,
    createdBy: json.str('created_by'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static List<EmailTemplate> list(JsonMap json) =>
      json.nestedList('items').map(template).toList();

  /// Exact request keys only. `is_active` is always sent: the
  /// server defaults an omitted value to true, so omitting it on
  /// a full-replace update would silently reactivate an inactive
  /// template. An empty subject is sent as explicit null, which
  /// clears the stored subject server-side. The name is trimmed
  /// (the server trims it too); the body is sent as written so
  /// template formatting is preserved.
  static JsonMap body(EmailTemplateInput input) => {
    'name': input.name.trim(),
    'subject': _clean(input.subject),
    'body': input.body,
    'is_active': input.isActive,
  };

  static String? _clean(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
