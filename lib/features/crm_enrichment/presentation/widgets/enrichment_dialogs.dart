import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:material_ui/material_ui.dart';

/// Confirm dialogs for enrichment writes: stay open with the backend
/// error envelope verbatim on failure, close only after server
/// confirmation.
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

/// Start a whole-workspace enrichment run. The dialog states the
/// real server behavior: bounded selection, skipped leads without a
/// website or with a job already in flight, competitor edges
/// generated in the same transaction, and audit jobs draining
/// asynchronously — creating the run does not complete any audit.
Future<bool> showStartRunForm(
  BuildContext context, {
  required Future<Failure?> Function(int limit) onSubmit,
}) {
  final limit = TextEditingController(text: '500');
  return _showForm(
    context,
    title: 'Start enrichment run',
    submitLabel: 'Start run',
    onDispose: limit.dispose,
    builder: () => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NoticeBanner(
          message:
              'This considers leads across the whole workspace, up '
              'to the limit below. Leads with a stored website get a '
              'queued website-audit job; leads without one are '
              'recorded as skipped, and leads with a job already in '
              'flight are skipped too. Competitor edges are also '
              'generated from stored records in the same '
              'transaction. Audit jobs then drain asynchronously — '
              'starting the run does not complete any audit.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: limit,
          decoration: const InputDecoration(
            labelText: 'Max leads considered (1–1000)',
            hintText: '500',
          ),
          keyboardType: TextInputType.number,
        ),
      ],
    ),
    onSubmit: () {
      final value = int.tryParse(limit.text.trim());
      if (value == null || value < 1 || value > 1000) {
        return Future.value(
          const ValidationFailure('Enter a whole number between 1 and 1000.'),
        );
      }
      return onSubmit(value);
    },
  );
}

/// Generate competitor edges from stored same-city +
/// same-industry/category lead records (idempotent server-side).
Future<bool> showGenerateEdgesForm(
  BuildContext context, {
  required Future<Failure?> Function(int? maxEdges) onSubmit,
}) {
  final maxEdges = TextEditingController();
  return _showForm(
    context,
    title: 'Generate competitor edges',
    submitLabel: 'Generate',
    onDispose: maxEdges.dispose,
    builder: () => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NoticeBanner(
          message:
              'Edges are generated from stored lead records only '
              '(same city and same industry or category). Existing '
              'links are never duplicated or overwritten, so running '
              'this again is safe.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: maxEdges,
          decoration: const InputDecoration(
            labelText: 'Max edges this pass (optional, 1–5000)',
            hintText: 'Server default',
          ),
          keyboardType: TextInputType.number,
        ),
      ],
    ),
    onSubmit: () {
      final text = maxEdges.text.trim();
      if (text.isEmpty) return onSubmit(null);
      final value = int.tryParse(text);
      if (value == null || value < 1 || value > 5000) {
        return Future.value(
          const ValidationFailure(
            'Enter a whole number between 1 and 5000, or leave it '
            'empty for the server default.',
          ),
        );
      }
      return onSubmit(value);
    },
  );
}
