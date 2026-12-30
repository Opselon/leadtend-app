import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';
import 'package:material_ui/material_ui.dart';

/// Form dialogs for outreach writes: stay open with the backend
/// error envelope verbatim on failure, close only after server
/// confirmation. Planning never sends — every dialog says so.
Future<bool> _showForm(
  BuildContext context, {
  required String title,
  required String submitLabel,
  required Widget Function() builder,
  required Future<Failure?> Function() onSubmit,
  void Function()? onDispose,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _FormDialog(
      title: title,
      submitLabel: submitLabel,
      builder: builder,
      onSubmit: onSubmit,
      onDispose: onDispose,
    ),
  );
  return result ?? false;
}

class _FormDialog extends StatefulWidget {
  const _FormDialog({
    required this.title,
    required this.submitLabel,
    required this.builder,
    required this.onSubmit,
    this.onDispose,
  });
  final String title;
  final String submitLabel;
  final Widget Function() builder;
  final Future<Failure?> Function() onSubmit;
  final void Function()? onDispose;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    widget.onDispose?.call();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await widget.onSubmit();
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = failure.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            widget.builder(),
            if (_error != null) ...[
              const SizedBox(height: 12),
              NoticeBanner(message: _error!, isError: true),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.submitLabel),
        ),
      ],
    );
  }
}

/// Plan outreach for one lead. The server schedules it inside the
/// lead-local business-hours window under the daily cap; nothing is
/// sent by planning.
Future<bool> showEnqueueForm(
  BuildContext context, {
  required String leadId,
  required String businessName,
  required Future<Failure?> Function(EnqueueDraft draft) onSubmit,
}) {
  var channel = 'email';
  final reason = TextEditingController();
  final priority = TextEditingController();
  return _showForm(
    context,
    title: 'Plan outreach',
    submitLabel: 'Add to plan',
    onDispose: () {
      reason.dispose();
      priority.dispose();
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(businessName, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          const NoticeBanner(
            message:
                'Planning only — this schedules the lead inside its '
                'local business-hours window. Nothing is sent.',
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: channel,
            decoration: const InputDecoration(labelText: 'Channel'),
            items: [
              for (final c in OutreachChannels.all)
                DropdownMenuItem(value: c, child: Text(Fmt.humanize(c))),
            ],
            onChanged: (value) => setState(() => channel = value ?? channel),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: reason,
            decoration: const InputDecoration(
              labelText: 'Reason (optional)',
              hintText: 'Why this lead, why now',
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: priority,
            decoration: const InputDecoration(
              labelText: 'Priority (optional)',
              hintText: 'Higher runs first',
            ),
            keyboardType: TextInputType.number,
          ),
        ],
      ),
    ),
    onSubmit: () => onSubmit(
      EnqueueDraft(
        leadId: leadId,
        channel: channel,
        reason: reason.text,
        priority: int.tryParse(priority.text.trim()),
      ),
    ),
  );
}

/// Suppress a lead on one channel or every channel. All-channel
/// suppression also sets do_not_contact server-side.
Future<bool> showSuppressionForm(
  BuildContext context, {
  required String leadId,
  required String businessName,
  required Future<Failure?> Function(SuppressionDraft draft) onSubmit,
}) {
  String? channel;
  final reason = TextEditingController();
  return _showForm(
    context,
    title: 'Suppress lead',
    submitLabel: 'Suppress',
    onDispose: reason.dispose,
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(businessName, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 16),
          DropdownButtonFormField<String?>(
            isExpanded: true,
            initialValue: channel,
            decoration: const InputDecoration(labelText: 'Channel'),
            items: [
              const DropdownMenuItem<String?>(
                child: Text('All channels (sets do-not-contact)'),
              ),
              for (final c in OutreachChannels.all)
                DropdownMenuItem<String?>(
                  value: c,
                  child: Text(Fmt.humanize(c)),
                ),
            ],
            onChanged: (value) => setState(() => channel = value),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: reason,
            decoration: const InputDecoration(
              labelText: 'Reason',
              hintText: 'Required — kept in the audit trail',
            ),
            maxLines: 2,
          ),
        ],
      ),
    ),
    onSubmit: () {
      if (reason.text.trim().isEmpty) {
        return Future.value(
          const ValidationFailure('A suppression reason is required.'),
        );
      }
      return onSubmit(
        SuppressionDraft(leadId: leadId, reason: reason.text, channel: channel),
      );
    },
  );
}

/// Daily cap (owner rule: 3 or 4) + lead-local business-hours window.
Future<bool> showOutreachSettingsForm(
  BuildContext context, {
  required OutreachSettings current,
  required Future<Failure?> Function(
    int dailyCap,
    String windowStart,
    String windowEnd,
  )
  onSubmit,
}) {
  var cap = current.dailyCap == 4 ? 4 : 3;
  final start = TextEditingController(
    text: current.windowStart.length >= 5
        ? current.windowStart.substring(0, 5)
        : current.windowStart,
  );
  final end = TextEditingController(
    text: current.windowEnd.length >= 5
        ? current.windowEnd.substring(0, 5)
        : current.windowEnd,
  );
  bool validTime(String v) =>
      RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(v.trim());
  return _showForm(
    context,
    title: 'Outreach settings',
    submitLabel: 'Save settings',
    onDispose: () {
      start.dispose();
      end.dispose();
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Daily cap (owner rule: 3 or 4 per day)'),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 3, label: Text('3 / day')),
              ButtonSegment(value: 4, label: Text('4 / day')),
            ],
            selected: {cap},
            onSelectionChanged: (s) => setState(() => cap = s.first),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: start,
                  decoration: const InputDecoration(
                    labelText: 'Window start (HH:MM)',
                    hintText: '09:00',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: end,
                  decoration: const InputDecoration(
                    labelText: 'Window end (HH:MM)',
                    hintText: '17:00',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Lead-local business hours. Planned items are scheduled '
            'inside this window in each lead\u2019s timezone.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
    onSubmit: () {
      if (!validTime(start.text) || !validTime(end.text)) {
        return Future.value(
          const ValidationFailure('Use HH:MM times, e.g. 09:00 and 17:00.'),
        );
      }
      return onSubmit(cap, '${start.text.trim()}:00', '${end.text.trim()}:00');
    },
  );
}

/// Confirm dialog for destructive/terminal actions.
Future<bool> showOutreachConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
