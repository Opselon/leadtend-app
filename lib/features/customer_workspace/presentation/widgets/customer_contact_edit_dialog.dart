// Edit form for one own customer contact.
//
// Why: `PUT /api/v1/customer/contacts/{id}` is a full replace —
// fields omitted from the body are erased server-side and an
// omitted kind resets to "contact". This dialog therefore starts
// from the contact record the caller fetched fresh from the
// single-contact GET (including notes and external reference,
// which the add form never collects) and always sends the
// complete record, so editing one field can never silently wipe
// the others.
//
// Depends on: the caller for the permission gate
// (`customer.contacts.manage` to save, `customer.contacts.view`
// for the seeding fetch) and for performing the PUT; a server
// refusal is returned verbatim and stays in this dialog.
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the edit form seeded from [fresh] (the single-contact
/// GET response). [onSave] receives the complete replacement
/// body and returns null on success or the server's refusal
/// message verbatim. Resolves true only after the server
/// confirmed the update.
Future<bool> showCustomerContactEditDialog(
  BuildContext context, {
  required JsonMap fresh,
  required Future<String?> Function(JsonMap body) onSave,
}) async {
  final name = TextEditingController(text: fresh.str('name') ?? '');
  final company = TextEditingController(text: fresh.str('company') ?? '');
  final email = TextEditingController(text: fresh.str('email') ?? '');
  final phone = TextEditingController(text: fresh.str('phone') ?? '');
  final notes = TextEditingController(text: fresh.str('notes') ?? '');
  final externalRef = TextEditingController(
    text: fresh.str('external_ref') ?? '',
  );
  var kind = switch (fresh.str('kind')) {
    'customer' || 'supplier' || 'contact' => fresh.str('kind')!,
    _ => 'contact',
  };
  var saving = false;
  String? formError;

  String? valueOrNull(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('Edit contact'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'customer', label: Text('Customer')),
                    ButtonSegment(value: 'supplier', label: Text('Supplier')),
                    ButtonSegment(value: 'contact', label: Text('Contact')),
                  ],
                  selected: {kind},
                  onSelectionChanged: saving
                      ? null
                      : (selection) =>
                            setDialogState(() => kind = selection.first),
                ),
                const SizedBox(height: 12),
                WorkspaceField(
                  key: const Key('contact-edit-name'),
                  controller: name,
                  label: 'Name',
                ),
                const SizedBox(height: 12),
                WorkspaceField(
                  key: const Key('contact-edit-company'),
                  controller: company,
                  label: 'Company (optional)',
                ),
                const SizedBox(height: 12),
                WorkspaceField(
                  key: const Key('contact-edit-email'),
                  controller: email,
                  label: 'Email (optional)',
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                WorkspaceField(
                  key: const Key('contact-edit-phone'),
                  controller: phone,
                  label: 'Phone (optional)',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                WorkspaceField(
                  key: const Key('contact-edit-notes'),
                  controller: notes,
                  label: 'Notes (optional)',
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                WorkspaceField(
                  key: const Key('contact-edit-external-ref'),
                  controller: externalRef,
                  label: 'External reference (optional)',
                ),
                if (formError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    formError!,
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving
                ? null
                : () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('contact-edit-save'),
            onPressed: saving
                ? null
                : () async {
                    if (name.text.trim().isEmpty) {
                      setDialogState(() => formError = 'Name is required.');
                      return;
                    }
                    setDialogState(() {
                      saving = true;
                      formError = null;
                    });
                    // Complete record every time: the PUT replaces
                    // the whole contact, so an absent field would
                    // be erased rather than kept.
                    final refusal = await onSave({
                      'kind': kind,
                      'name': name.text.trim(),
                      'company': valueOrNull(company),
                      'email': valueOrNull(email),
                      'phone': valueOrNull(phone),
                      'notes': valueOrNull(notes),
                      'external_ref': valueOrNull(externalRef),
                    });
                    if (!dialogContext.mounted) return;
                    if (refusal != null) {
                      setDialogState(() {
                        saving = false;
                        formError = refusal;
                      });
                      return;
                    }
                    Navigator.pop(dialogContext, true);
                  },
            child: Text(saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    ),
  );
  return saved ?? false;
}
