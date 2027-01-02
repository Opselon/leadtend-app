import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/usecases/operations_usecases.dart';
import 'package:material_ui/material_ui.dart';

String approvalKindLabel(String kind) => switch (kind) {
  ApprovalKind.messageDraft => 'Message draft',
  ApprovalKind.proposalDraft => 'Proposal draft',
  _ => Fmt.humanize(kind),
};

/// The draft-only boundary, stated wherever a decision is taken.
const approvalNeverSends =
    'Approving only marks the draft approved internally. '
    'Nothing is sent to the lead — outreach is never sent by approval.';

/// Waiting-time chip derived from the server `created_at`; color escalates
/// with the server aging buckets. Hidden when no timestamp exists.
class WaitingChip extends StatelessWidget {
  const WaitingChip({super.key, required this.createdAt, this.now});
  final DateTime? createdAt;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final label = waitingLabel(createdAt, now: now);
    if (label == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final color = switch (waitingBucket(createdAt, now: now)) {
      WaitingBucket.underOneDay ||
      WaitingBucket.unknown => scheme.onSurfaceVariant,
      // Amber/overdue come from the design-system status tokens.
      WaitingBucket.days1To3 ||
      WaitingBucket.days3To7 => statusColor(context, 'pending'),
      WaitingBucket.over7Days => statusColor(context, 'overdue'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_outlined, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirmation for approve/reject (single or bulk) with an optional note.
/// Returns null when cancelled; otherwise the note (possibly empty).
/// The dialog always states that approval never sends anything.
Future<String?> showApprovalDecisionDialog(
  BuildContext context, {
  required bool approve,
  required String subject,
  int count = 1,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _ApprovalDecisionDialog(
      approve: approve,
      subject: subject,
      count: count,
    ),
  );
}

class _ApprovalDecisionDialog extends StatefulWidget {
  const _ApprovalDecisionDialog({
    required this.approve,
    required this.subject,
    required this.count,
  });
  final bool approve;
  final String subject;
  final int count;

  @override
  State<_ApprovalDecisionDialog> createState() =>
      _ApprovalDecisionDialogState();
}

class _ApprovalDecisionDialogState extends State<_ApprovalDecisionDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final approve = widget.approve;
    return AlertDialog(
      // Phone height at large text: title + content
      // scroll instead of overflowing the dialog.
      scrollable: true,
      title: Text(
        widget.count > 1
            ? '${approve ? 'Approve' : 'Reject'} ${widget.count} items?'
            : '${approve ? 'Approve' : 'Reject'} ${widget.subject}?',
      ),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NoticeBanner(
              message: approve
                  ? approvalNeverSends
                  : 'Rejecting marks the draft rejected internally and '
                        'records the decision in the audit history. '
                        'Nothing is sent to the lead.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: approve ? 'Note (optional)' : 'Reason (optional)',
                hintText: 'Recorded in the decision history',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          style: approve
              ? null
              : FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
          onPressed: () => Navigator.of(context).pop(_note.text.trim()),
          child: Text(approve ? 'Approve' : 'Reject'),
        ),
      ],
    );
  }
}

/// Per-item report after a bulk decision. Failures do not roll back
/// successes server-side, so each outcome is listed explicitly.
Future<void> showBulkApprovalReport(
  BuildContext context, {
  required bool approve,
  required BulkApprovalResult result,
  required Map<ApprovalRef, String> labels,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      // Phone height at large text: title + content scroll
      // instead of overflowing the dialog.
      scrollable: true,
      title: Text(
        '${approve ? 'Bulk approve' : 'Bulk reject'}: '
        '${result.succeeded} succeeded, ${result.failed} failed',
      ),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const NoticeBanner(message: approvalNeverSends),
            const SizedBox(height: 12),
            for (final item in result.results)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  item.ok ? Icons.check_circle_outline : Icons.error_outline,
                  color: item.ok
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  labels[item.ref] ??
                      '${approvalKindLabel(item.kind)} ${item.id}',
                ),
                subtitle: Text(
                  item.ok ? Fmt.humanize(item.status) : item.error ?? 'Failed',
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

/// Append-only decision history timeline (edited/approved/rejected with
/// actor, note and field-level diffs from the server).
class ApprovalHistoryTimeline extends StatelessWidget {
  const ApprovalHistoryTimeline({super.key, required this.events});
  final List<ApprovalEvent> events;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const Text(
        'No decisions recorded yet. Edits, approvals and rejections '
        'will appear here as append-only audit events.',
      );
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < events.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Icon(
                    switch (events[i].action) {
                      'approved' => Icons.check_circle_outline,
                      'rejected' => Icons.cancel_outlined,
                      'edited' => Icons.edit_outlined,
                      _ => Icons.history_outlined,
                    },
                    size: 20,
                    color: switch (events[i].action) {
                      'approved' => theme.colorScheme.primary,
                      'rejected' => theme.colorScheme.error,
                      _ => theme.colorScheme.onSurfaceVariant,
                    },
                  ),
                  if (i < events.length - 1)
                    Container(
                      width: 2,
                      height: 28,
                      color: theme.colorScheme.outlineVariant,
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${Fmt.humanize(events[i].action)} · '
                        '${Fmt.dateTime(events[i].createdAt)}',
                        style: theme.textTheme.titleSmall,
                      ),
                      if (events[i].note != null) Text(events[i].note!),
                      for (final diff in events[i].diff)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${Fmt.humanize(diff.field)}: '
                            '${_diffValue(diff.before)} → '
                            '${_diffValue(diff.after)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  static String _diffValue(Object? value) {
    if (value == null) return '—';
    final text = value.toString();
    return text.length > 120 ? '${text.substring(0, 120)}…' : text;
  }
}

/// Compact aging summary strip from `/analytics/approval-aging`.
class ApprovalAgingStrip extends StatelessWidget {
  const ApprovalAgingStrip({super.key, required this.aging});
  final ApprovalAging aging;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final oldest = aging.oldestWaitingHours;
    final parts = <String>[
      '${aging.awaitingTotal} awaiting '
          '(${aging.awaitingMessageDrafts} message, '
          '${aging.awaitingProposalDrafts} proposal)',
      '${aging.underOneDay} under 1 day',
      '${aging.days1To3} at 1–3 days',
      '${aging.days3To7} at 3–7 days',
      '${aging.over7Days} over 7 days',
      if (oldest != null)
        'oldest waiting ${oldest < 48 ? '${oldest.toStringAsFixed(0)}h' : '${(oldest / 24).toStringAsFixed(1)} days'}',
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.hourglass_bottom_outlined,
          size: 18,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            parts.join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
