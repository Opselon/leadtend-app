import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';

/// Mirrors the backend validation: after trimming, the template
/// name and body must not be empty (the server answers 422 with
/// this message). Subject is optional; an empty subject is sent
/// as null and clears any stored subject on update. Returns an
/// error message, or null when the input is sendable.
String? validateEmailTemplateInput(EmailTemplateInput input) {
  if (input.name.trim().isEmpty || input.body.trim().isEmpty) {
    return 'template name and body must not be empty';
  }
  return null;
}

/// Client-side filter over the already-loaded list (the list
/// endpoint takes no query parameters). Matches name, subject,
/// body and server-extracted variable names, case-insensitively.
/// [activeOnly]/[inactiveOnly] are mutually exclusive in the UI;
/// both false means no status filter.
List<EmailTemplate> filterEmailTemplates(
  List<EmailTemplate> templates, {
  String query = '',
  bool activeOnly = false,
  bool inactiveOnly = false,
}) {
  final needle = query.trim().toLowerCase();
  return templates.where((template) {
    if (activeOnly && !template.isActive) return false;
    if (inactiveOnly && template.isActive) return false;
    if (needle.isEmpty) return true;
    return template.name.toLowerCase().contains(needle) ||
        (template.subject?.toLowerCase().contains(needle) ?? false) ||
        template.body.toLowerCase().contains(needle) ||
        template.variables.any(
          (variable) => variable.toLowerCase().contains(needle),
        );
  }).toList();
}
