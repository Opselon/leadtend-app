/// Email-template domain (wave 30). Templates are staff workspace
/// records; [EmailTemplate.variables] are extracted by the server
/// from the body on save (deduped and sorted) and are display-only
/// here — the client never computes them authoritatively. Nothing
/// in this feature is cached on device.
library;

/// One email template (`EmailTemplateResponse`, bare object).
final class EmailTemplate {
  const EmailTemplate({
    required this.id,
    required this.workspaceId,
    required this.name,
    this.subject,
    required this.body,
    this.variables = const [],
    required this.isActive,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String workspaceId;
  final String name;
  final String? subject;
  final String body;

  /// Server-extracted `{{variable}}` names, deduped and sorted.
  final List<String> variables;
  final bool isActive;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// Create/update inputs (`EmailTemplateRequest`). The update
/// endpoint is a full replace: [name] and [body] are always
/// required, an empty [subject] clears the stored subject, and
/// [isActive] must always be sent explicitly because the server
/// defaults an omitted value to true — omitting it on edit would
/// silently reactivate an inactive template.
final class EmailTemplateInput {
  const EmailTemplateInput({
    required this.name,
    this.subject,
    required this.body,
    this.isActive = true,
  });
  final String name;
  final String? subject;
  final String body;
  final bool isActive;
}
