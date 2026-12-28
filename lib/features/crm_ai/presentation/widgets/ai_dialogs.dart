import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:material_ui/material_ui.dart';

/// Confirm dialogs for AI writes: stay open with the backend
/// error envelope verbatim on failure, close only after server
/// confirmation. Each dialog states the real server effect.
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

/// Approve a suggestion. States the exact backend effects
/// (verified in the approve use case): the lead's pipeline status
/// moves to the suggested status only when that transition is
/// still valid from its current status, an internal follow-up
/// task is created for the next action, and nothing is sent to
/// the lead or anywhere else.
Future<bool> showApproveSuggestionForm(
  BuildContext context, {
  required AiSuggestion suggestion,
  required Future<Failure?> Function(String? note) onSubmit,
}) {
  final note = TextEditingController();
  final name = suggestion.businessName ?? 'this lead';
  return _showForm(
    context,
    title: 'Approve suggestion',
    submitLabel: 'Approve',
    onDispose: note.dispose,
    builder: () => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NoticeBanner(
          message:
              'Approving records your decision and applies internal '
              'effects only: $name moves from '
              '${suggestion.currentStatus} to '
              '${suggestion.suggestedStatus} if that transition is '
              'still valid, and an internal follow-up task is '
              'created for the next action (due in '
              '${suggestion.nextActionDueInDays} day(s)). Nothing '
              'is sent to the lead or anywhere else.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: note,
          decoration: const InputDecoration(
            labelText: 'Decision note (optional)',
          ),
          maxLines: 3,
        ),
      ],
    ),
    onSubmit: () {
      final text = note.text.trim();
      if (text.length > 1000) {
        return Future.value(
          const ValidationFailure('Note is too long (max 1000 characters).'),
        );
      }
      return onSubmit(text.isEmpty ? null : text);
    },
  );
}

/// Reject a suggestion: the lead is left completely untouched and
/// nothing is sent.
Future<bool> showRejectSuggestionForm(
  BuildContext context, {
  required AiSuggestion suggestion,
  required Future<Failure?> Function(String? note) onSubmit,
}) {
  final note = TextEditingController();
  return _showForm(
    context,
    title: 'Reject suggestion',
    submitLabel: 'Reject',
    onDispose: note.dispose,
    builder: () => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NoticeBanner(
          message:
              'Rejecting records your decision only. The lead is '
              'left untouched — no status change, no task — and '
              'nothing is sent anywhere.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: note,
          decoration: const InputDecoration(
            labelText: 'Decision note (optional)',
          ),
          maxLines: 3,
        ),
      ],
    ),
    onSubmit: () {
      final text = note.text.trim();
      if (text.length > 1000) {
        return Future.value(
          const ValidationFailure('Note is too long (max 1000 characters).'),
        );
      }
      return onSubmit(text.isEmpty ? null : text);
    },
  );
}

/// Trigger one manual engine cycle. Same caps and lock as the
/// scheduled cycle; runs asynchronously and only produces
/// suggestions for human decision.
Future<bool> showTriggerRunForm(
  BuildContext context, {
  required Future<Failure?> Function() onSubmit,
}) {
  return _showForm(
    context,
    title: 'Run AI Engine now',
    submitLabel: 'Run now',
    builder: () => const NoticeBanner(
      message:
          'This starts one manual reassessment cycle with the same '
          'batch size, daily token cap and lock as scheduled '
          'cycles. It runs in the background and only produces '
          'suggestions for human decision — nothing is sent to '
          'any lead. If the engine is disabled server-side, the '
          'server error is shown here.',
    ),
    onSubmit: onSubmit,
  );
}

/// Start a lead-analysis batch. Already-analyzed leads are
/// skipped unless force is on; leads with a job already in
/// flight are always skipped. Jobs drain asynchronously under
/// the per-batch concurrency cap.
Future<bool> showStartBatchForm(
  BuildContext context, {
  required Future<Failure?> Function(
    int batchLimit,
    int concurrencyCap,
    bool force,
  )
  onSubmit,
}) {
  final limit = TextEditingController(text: '50');
  final concurrency = TextEditingController(text: '2');
  var force = false;
  return _showForm(
    context,
    title: 'Start analysis batch',
    submitLabel: 'Start batch',
    onDispose: () {
      limit.dispose();
      concurrency.dispose();
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const NoticeBanner(
            message:
                'This enqueues lead-analysis jobs across the whole '
                'workspace. Already-analyzed leads are skipped '
                'unless re-analysis is forced below, and leads '
                'with a job already in flight are always skipped. '
                'Jobs then drain asynchronously — starting the '
                'batch does not complete any analysis.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: limit,
            decoration: const InputDecoration(
              labelText: 'Max leads to enqueue (1–500)',
              hintText: '50',
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: concurrency,
            decoration: const InputDecoration(
              labelText: 'Concurrency cap (1–8)',
              hintText: '2',
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Re-analyze already-analyzed leads'),
            subtitle: const Text(
              'Off keeps the resumable skip; on spends provider '
              'calls on leads that already have an analysis.',
            ),
            value: force,
            onChanged: (value) => setState(() => force = value),
          ),
        ],
      ),
    ),
    onSubmit: () {
      final limitValue = int.tryParse(limit.text.trim());
      final concurrencyValue = int.tryParse(concurrency.text.trim());
      if (limitValue == null || limitValue < 1 || limitValue > 500) {
        return Future.value(
          const ValidationFailure(
            'Enter a whole number between 1 and 500 for max leads.',
          ),
        );
      }
      if (concurrencyValue == null ||
          concurrencyValue < 1 ||
          concurrencyValue > 8) {
        return Future.value(
          const ValidationFailure(
            'Enter a whole number between 1 and 8 for concurrency.',
          ),
        );
      }
      return onSubmit(limitValue, concurrencyValue, force);
    },
  );
}
