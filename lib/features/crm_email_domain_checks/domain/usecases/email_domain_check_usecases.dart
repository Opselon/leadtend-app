import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';

/// Display label for a recorded status. Known statuses get
/// their proper name; anything else is shown exactly as the
/// server returned it.
String emailDomainCheckStatusLabel(String status) => switch (status) {
  'unknown' => 'Unknown',
  'configured' => 'Configured',
  'missing' => 'Missing',
  'failed' => 'Failed',
  _ => status,
};

/// Mirrors the backend validation: the domain is required and
/// each status must be one of [emailDomainCheckStatuses].
/// Returns an error message, or null when the input is
/// sendable.
String? validateEmailDomainCheckInput(EmailDomainCheckInput input) {
  if (input.domain.trim().isEmpty) {
    return 'domain must not be empty';
  }
  for (final status in [input.spfStatus, input.dkimStatus, input.dmarcStatus]) {
    if (!emailDomainCheckStatuses.contains(status)) {
      return 'status must be one of: '
          '${emailDomainCheckStatuses.join(', ')}';
    }
  }
  return null;
}

/// Client-side search over the already-loaded checks: domain,
/// notes and the three recorded statuses (raw and label),
/// case-insensitively. This never pretends to search checks
/// that are not loaded.
List<EmailDomainCheck> filterEmailDomainChecks(
  List<EmailDomainCheck> checks, {
  String query = '',
}) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return checks;
  return checks.where((check) {
    final statuses = [check.spfStatus, check.dkimStatus, check.dmarcStatus];
    return check.domain.toLowerCase().contains(needle) ||
        (check.notes?.toLowerCase().contains(needle) ?? false) ||
        statuses.any(
          (status) =>
              status.toLowerCase().contains(needle) ||
              emailDomainCheckStatusLabel(status)
                  .toLowerCase()
                  .contains(needle),
        );
  }).toList();
}
