import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';

/// Staff email-domain-checks port (3 backend operations).
/// Exact rbac_guard keys: list `email_domain_checks.view`;
/// record (upsert) and delete `email_domain_checks.manage`.
/// The UI mirrors the keys and fetches nothing without
/// `email_domain_checks.view`. Staff data is never cached
/// offline. Recording a status changes no DNS and sends no
/// mail; it is an operator record, not a live verification.
abstract interface class EmailDomainChecksRepository {
  /// All recorded checks for the workspace plus the server
  /// checklist (`{items, checklist}` envelope, unpaginated).
  Future<Result<EmailDomainCheckList>> list();

  /// Records a check (PUT upsert by workspace + lower-cased
  /// domain, full replace). An empty domain or an unknown
  /// status value answers with the server message verbatim.
  Future<Result<EmailDomainCheck>> record(EmailDomainCheckInput input);

  /// Deletes one recorded check by id (204).
  Future<Result<void>> delete(String id);
}
