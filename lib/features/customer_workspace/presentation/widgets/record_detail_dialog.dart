// Fresh single-record detail dialog for the customer workspace.
//
// Why: tapping an accounting entry, inventory item, marketing
// campaign or contact opens the record fetched fresh from its
// single-record GET (never just the possibly stale list row),
// and a server refusal is shown verbatim in the same dialog
// shape. This widget only renders label/value lines the caller
// already fetched; it performs no fetch itself, so permission
// gating stays with the caller (no view key = no read at all).
//
// Depends on: nothing beyond Material; callers supply values
// from CustomerWorkspaceRepository / MigrationRepository.
import 'package:material_ui/material_ui.dart';

/// Shows [lines] (label, value) under [title]; empty values are
/// rendered as an honest em dash by the caller. When
/// [primaryActionLabel] is given (the caller holds the manage
/// key), resolves true if that action was chosen.
Future<bool> showRecordDetailDialog(
  BuildContext context, {
  required String title,
  required List<(String, String)> lines,
  String? primaryActionLabel,
}) async {
  final chosen = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (label, value) in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('$label: $value'),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Close'),
        ),
        if (primaryActionLabel != null)
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(primaryActionLabel),
          ),
      ],
    ),
  );
  return chosen ?? false;
}

/// Shows a server refusal verbatim; never invents a reason.
Future<void> showRecordRefusalDialog(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  ),
);
