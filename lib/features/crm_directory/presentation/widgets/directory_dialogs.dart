import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/usecases/directory_usecases.dart';
import 'package:material_ui/material_ui.dart';

/// Form dialog for directory writes: stays open with the backend error
/// envelope verbatim on failure, closes only after server confirmation.
/// (Same contract as the operations admin dialogs; kept feature-local
/// so cross-feature imports stay barrel-only.)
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

Widget _field(
  TextEditingController controller,
  String label, {
  bool required = false,
  int maxLines = 1,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

/// Create/edit contact. [accounts] (when the session can view them)
/// powers the optional account picker; empty means no picker is shown
/// and the existing link is left untouched on edit.
Future<bool> showContactForm(
  BuildContext context, {
  DirectoryContact? existing,
  List<DirectoryAccount> accounts = const [],
  required Future<Failure?> Function(ContactDraft draft) onSubmit,
}) {
  final name = TextEditingController(text: existing?.fullName ?? '');
  final title = TextEditingController(text: existing?.jobTitle ?? '');
  final notes = TextEditingController(text: existing?.notes ?? '');
  var accountId = existing?.accountId;
  return _showForm(
    context,
    title: existing == null ? 'New contact' : 'Edit contact',
    submitLabel: existing == null ? 'Create contact' : 'Save changes',
    onDispose: () {
      name.dispose();
      title.dispose();
      notes.dispose();
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(name, 'Full name', required: true),
          _field(title, 'Job title'),
          if (accounts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: accountId,
                decoration: const InputDecoration(
                  labelText: 'Account',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(child: Text('No account')),
                  for (final account in accounts)
                    DropdownMenuItem<String?>(
                      value: account.id,
                      child: Text(account.name),
                    ),
                ],
                onChanged: (value) => setState(() => accountId = value),
              ),
            ),
          _field(notes, 'Notes', maxLines: 3),
        ],
      ),
    ),
    onSubmit: () async {
      final draft = ContactDraft(
        fullName: name.text,
        accountId: accountId,
        jobTitle: title.text,
        notes: notes.text,
      );
      final invalid = validateContactDraft(draft);
      if (invalid != null) return ValidationFailure(invalid);
      return onSubmit(draft);
    },
  );
}

Future<bool> showAccountForm(
  BuildContext context, {
  DirectoryAccount? existing,
  required Future<Failure?> Function(AccountDraft draft) onSubmit,
}) {
  final name = TextEditingController(text: existing?.name ?? '');
  final domain = TextEditingController(text: existing?.domain ?? '');
  final industry = TextEditingController(text: existing?.industry ?? '');
  final city = TextEditingController(text: existing?.city ?? '');
  final country = TextEditingController(text: existing?.countryCode ?? '');
  final notes = TextEditingController(text: existing?.notes ?? '');
  return _showForm(
    context,
    title: existing == null ? 'New account' : 'Edit account',
    submitLabel: existing == null ? 'Create account' : 'Save changes',
    onDispose: () {
      for (final c in [name, domain, industry, city, country, notes]) {
        c.dispose();
      }
    },
    builder: () => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(name, 'Name', required: true),
        _field(domain, 'Domain'),
        _field(industry, 'Industry'),
        _field(city, 'City'),
        _field(country, 'Country code (e.g. US)'),
        _field(notes, 'Notes', maxLines: 3),
      ],
    ),
    onSubmit: () async {
      final draft = AccountDraft(
        name: name.text,
        domain: domain.text,
        industry: industry.text,
        city: city.text,
        countryCode: country.text,
        notes: notes.text,
      );
      final invalid = validateAccountDraft(draft);
      if (invalid != null) return ValidationFailure(invalid);
      return onSubmit(draft);
    },
  );
}

Future<bool> showContactPointForm(
  BuildContext context, {
  required Future<Failure?> Function(ContactPointDraft draft) onSubmit,
}) {
  final value = TextEditingController();
  var channel = directoryChannels.first;
  var isPrimary = false;
  var doNotContact = false;
  return _showForm(
    context,
    title: 'Add contact point',
    submitLabel: 'Add',
    onDispose: value.dispose,
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: channel,
              decoration: const InputDecoration(
                labelText: 'Channel',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in directoryChannels)
                  DropdownMenuItem(value: c, child: Text(Fmt.humanize(c))),
              ],
              onChanged: (v) => setState(() => channel = v ?? channel),
            ),
          ),
          _field(value, 'Value', required: true),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Primary'),
            value: isPrimary,
            onChanged: (v) => setState(() => isPrimary = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Do not contact'),
            value: doNotContact,
            onChanged: (v) => setState(() => doNotContact = v),
          ),
        ],
      ),
    ),
    onSubmit: () async {
      final draft = ContactPointDraft(
        channel: channel,
        value: value.text,
        isPrimary: isPrimary,
        doNotContact: doNotContact,
      );
      final invalid = validateContactPointDraft(draft);
      if (invalid != null) return ValidationFailure(invalid);
      return onSubmit(draft);
    },
  );
}
