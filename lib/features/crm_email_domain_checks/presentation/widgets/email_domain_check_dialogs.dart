import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/usecases/email_domain_check_usecases.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/controllers/email_domain_checks_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Record/edit dialog. Recording is an upsert by domain with
/// full-replace semantics, so editing prefills the domain,
/// the three recorded statuses and the notes, and the dialog
/// warns that saving overwrites the whole record. [canView]
/// is false for a manage-without-view session: it calls the
/// repository directly and never touches the list provider
/// (which would fetch). Server errors are shown verbatim and
/// keep the dialog open.
Future<void> showRecordEmailDomainCheck(
  BuildContext context, {
  required bool canView,
  EmailDomainCheck? existing,
}) async {
  final saved = await showDialog<EmailDomainCheck>(
    context: context,
    builder: (_) =>
        _RecordEmailDomainCheckDialog(canView: canView, existing: existing),
  );
  if (saved == null || !context.mounted) return;
  showSnack(context, 'Recorded email domain check for "${saved.domain}".');
}

class _RecordEmailDomainCheckDialog extends ConsumerStatefulWidget {
  const _RecordEmailDomainCheckDialog({required this.canView, this.existing});
  final bool canView;
  final EmailDomainCheck? existing;

  @override
  ConsumerState<_RecordEmailDomainCheckDialog> createState() =>
      _RecordEmailDomainCheckDialogState();
}

class _RecordEmailDomainCheckDialogState
    extends ConsumerState<_RecordEmailDomainCheckDialog> {
  late final _domain = TextEditingController(
    text: widget.existing?.domain ?? '',
  );
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late String _spf = _known(widget.existing?.spfStatus);
  late String _dkim = _known(widget.existing?.dkimStatus);
  late String _dmarc = _known(widget.existing?.dmarcStatus);
  bool _saving = false;
  String? _error;

  /// A status outside the known set cannot be re-sent; it
  /// starts as `unknown` and the full-replace warning covers
  /// the overwrite.
  static String _known(String? status) =>
      emailDomainCheckStatuses.contains(status) ? status! : 'unknown';

  @override
  void dispose() {
    _domain.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final input = EmailDomainCheckInput(
      domain: _domain.text,
      spfStatus: _spf,
      dkimStatus: _dkim,
      dmarcStatus: _dmarc,
      notes: _notes.text,
    );
    final validationError = validateEmailDomainCheckInput(input);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = widget.canView
        ? await ref.read(emailDomainChecksProvider.notifier).record(input)
        : await ref.read(emailDomainChecksRepositoryProvider).record(input);
    if (!mounted) return;
    if (ref.read(sessionProvider)?.workspace.id != workspaceId) {
      // Workspace switched mid-save: the change landed in the
      // previous workspace; do not report it here.
      Navigator.of(context).pop();
      return;
    }
    result.fold(
      (saved) => Navigator.of(context).pop(saved),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  Widget _statusPicker({
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
  }) => DropdownButtonFormField<String>(
    isExpanded: true,
    initialValue: value,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: [
      for (final status in emailDomainCheckStatuses)
        DropdownMenuItem(
          value: status,
          child: Text(emailDomainCheckStatusLabel(status)),
        ),
    ],
    onChanged: _saving
        ? null
        : (next) => setState(() => onChanged(next ?? value)),
  );

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return AlertDialog(
      title: Text(
        editing ? 'Edit email domain check' : 'Record email domain check',
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              const NoticeBanner(
                message:
                    'Saving replaces the whole record for this '
                    'domain: a status left as Unknown and empty '
                    'notes overwrite what was recorded before. '
                    'Statuses are operator-recorded, not '
                    'live-verified; this changes no DNS and '
                    'sends no mail.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _domain,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Domain',
                  helperText:
                      'One record per domain in this workspace; '
                      'recording the same domain replaces it.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              _statusPicker(
                label: 'SPF status',
                value: _spf,
                onChanged: (value) => _spf = value,
              ),
              const SizedBox(height: 12),
              _statusPicker(
                label: 'DKIM status',
                value: _dkim,
                onChanged: (value) => _dkim = value,
              ),
              const SizedBox(height: 12),
              _statusPicker(
                label: 'DMARC status',
                value: _dmarc,
                onChanged: (value) => _dmarc = value,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 6,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Saving…' : 'Save record'),
        ),
      ],
    );
  }
}

/// Delete confirmation. The record is removed from the list
/// only after the server confirms; a server error is shown
/// verbatim and keeps the dialog open. Deleting the record
/// changes no DNS.
Future<void> showDeleteEmailDomainCheck(
  BuildContext context,
  EmailDomainCheck check,
) async {
  final deleted = await showDialog<bool>(
    context: context,
    builder: (_) => _DeleteEmailDomainCheckDialog(check: check),
  );
  if (deleted != true || !context.mounted) return;
  showSnack(context, 'Deleted email domain check for "${check.domain}".');
}

class _DeleteEmailDomainCheckDialog extends ConsumerStatefulWidget {
  const _DeleteEmailDomainCheckDialog({required this.check});
  final EmailDomainCheck check;

  @override
  ConsumerState<_DeleteEmailDomainCheckDialog> createState() =>
      _DeleteEmailDomainCheckDialogState();
}

class _DeleteEmailDomainCheckDialogState
    extends ConsumerState<_DeleteEmailDomainCheckDialog> {
  bool _deleting = false;
  String? _error;

  Future<void> _delete() async {
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _deleting = true;
      _error = null;
    });
    final result = await ref
        .read(emailDomainChecksProvider.notifier)
        .delete(widget.check.id);
    if (!mounted) return;
    if (ref.read(sessionProvider)?.workspace.id != workspaceId) {
      Navigator.of(context).pop();
      return;
    }
    result.fold(
      (_) => Navigator.of(context).pop(true),
      (failure) => setState(() {
        _deleting = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete email domain check?'),
      content: SizedBox(
        width: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 12),
            ],
            Text(
              'Delete the recorded check for '
              '"${widget.check.domain}"? This removes the '
              'operator record only; it changes no DNS.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _deleting ? null : _delete,
          icon: const Icon(Icons.delete_outline),
          label: Text(_deleting ? 'Deleting…' : 'Delete'),
        ),
      ],
    );
  }
}
