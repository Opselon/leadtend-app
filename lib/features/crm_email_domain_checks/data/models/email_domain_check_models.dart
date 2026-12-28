import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';

/// Anti-corruption mappers: email-domain-check DTOs -> domain
/// entities. List rows are bare `EmailDomainCheckResponse`
/// objects inside `{items, checklist}`; the record response is
/// the bare row (a `{data}` wrapper, if one ever appears, is
/// unwrapped tolerantly). Missing fields stay null/empty;
/// nothing is invented.
abstract final class EmailDomainCheckModels {
  static EmailDomainCheck check(JsonMap json) => EmailDomainCheck(
    id: json.str('id') ?? '',
    workspaceId: json.str('workspace_id') ?? '',
    domain: json.str('domain') ?? '',
    spfStatus: json.str('spf_status') ?? 'unknown',
    dkimStatus: json.str('dkim_status') ?? 'unknown',
    dmarcStatus: json.str('dmarc_status') ?? 'unknown',
    notes: json.str('notes'),
    checkedBy: json.str('checked_by'),
    checkedAt: json.date('checked_at'),
    configuredCount: json.integer('configured_count') ?? 0,
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static EmailDomainCheckList list(JsonMap json) => EmailDomainCheckList(
    checks: json.nestedList('items').map(check).toList(),
    checklist: json.stringList('checklist'),
  );

  static EmailDomainCheck recorded(JsonMap json) {
    final data = json.nested('data');
    return check(data.str('id') != null ? data : json);
  }

  /// Exact request keys only. The domain is trimmed (the
  /// server lower-cases it for the upsert key); all three
  /// statuses are always sent, so a full replace is explicit;
  /// empty notes are explicit null.
  static JsonMap body(EmailDomainCheckInput input) => {
    'domain': input.domain.trim(),
    'spf_status': input.spfStatus,
    'dkim_status': input.dkimStatus,
    'dmarc_status': input.dmarcStatus,
    'notes': _clean(input.notes),
  };

  static String? _clean(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
