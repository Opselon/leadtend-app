import 'package:flutter/services.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:material_ui/material_ui.dart';

/// Shared shell for admin write dialogs (team/roles/pricing, issue #12).
///
/// The submit callback performs the real API call and returns null on
/// server-confirmed success or the [Failure] to show. The dialog stays
/// open on failure with the backend error envelope verbatim, shows
/// progress while the request is in flight, and never closes on an
/// optimistic guess. Returns true only after server confirmation.
Future<bool> showAdminFormDialog(
  BuildContext context, {
  required String title,
  required String submitLabel,
  required Widget Function() builder,
  required Future<Failure?> Function() onSubmit,
  bool destructive = false,

  /// Called once the dialog exit animation has fully finished; use it
  /// to dispose text controllers owned by the caller (disposing when
  /// the dialog future completes breaks the exit animation rebuild).
  void Function()? onDispose,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _AdminFormDialog(
      title: title,
      submitLabel: submitLabel,
      builder: builder,
      onSubmit: onSubmit,
      destructive: destructive,
      onDispose: onDispose,
    ),
  );
  return result ?? false;
}

class _AdminFormDialog extends StatefulWidget {
  const _AdminFormDialog({
    required this.title,
    required this.submitLabel,
    required this.builder,
    required this.onSubmit,
    required this.destructive,
    this.onDispose,
  });
  final String title;
  final String submitLabel;
  final Widget Function() builder;
  final Future<Failure?> Function() onSubmit;
  final bool destructive;
  final void Function()? onDispose;

  @override
  State<_AdminFormDialog> createState() => _AdminFormDialogState();
}

class _AdminFormDialogState extends State<_AdminFormDialog> {
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    // State.dispose runs after the exit animation completes and the
    // dialog leaves the tree, so caller-owned controllers are safe
    // to dispose here.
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
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              AbsorbPointer(absorbing: _busy, child: widget.builder()),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                )
              : null,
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

/// Whole-USD / percent integer field used by pricing forms. Server
/// ranges are validated again server-side; client checks only avoid
/// obviously invalid submissions.
class AdminIntField extends StatelessWidget {
  const AdminIntField({
    super.key,
    required this.controller,
    required this.label,
    this.helperText,
    this.enabled = true,
  });
  final TextEditingController controller;
  final String label;
  final String? helperText;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label, helperText: helperText),
    );
  }
}

/// Parses a required positive integer field, or returns null.
int? parsePositiveInt(String text) {
  final value = int.tryParse(text.trim());
  return (value == null || value <= 0) ? null : value;
}
