import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';

/// Staff email-templates port (4 backend operations). Exact
/// rbac_guard keys: list `templates.view`; create, update and
/// delete `templates.manage`. The UI mirrors the keys and fetches
/// nothing without `templates.view`. Staff data is never cached
/// offline.
abstract interface class EmailTemplatesRepository {
  /// All templates in the workspace (`{items}` envelope, bare).
  Future<Result<List<EmailTemplate>>> list();

  /// Creates a template (201). A name that already exists in the
  /// workspace answers 409; empty name/body answers 422.
  Future<Result<EmailTemplate>> create(EmailTemplateInput input);

  /// Full-replace update (200). [EmailTemplateInput.isActive] is
  /// always sent explicitly (see the entity docs); unknown id
  /// answers 404, duplicate name 409, empty name/body 422.
  Future<Result<EmailTemplate>> update(String id, EmailTemplateInput input);

  /// Deletes a template (204). Unknown id answers 404.
  Future<Result<void>> delete(String id);
}
