import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/usecases/email_template_usecases.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/controllers/email_templates_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Server-extracted variable chips, e.g. `{{first_name}}`.
/// Display only: the server extracts these from the body on save.
class TemplateVariableChips extends StatelessWidget {
  const TemplateVariableChips({super.key, required this.variables});
  final List<String> variables;

  @override
  Widget build(BuildContext context) {
    if (variables.isEmpty) {
      return Text(
        'No variables',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final variable in variables)
          Chip(
            visualDensity: VisualDensity.compact,
            label: Text('{{$variable}}'),
          ),
      ],
    );
  }
}

/// Full template detail: selectable body, subject, variables and
/// timestamps exactly as the server returned them.
Future<void> showEmailTemplateDetails(
  BuildContext context,
  EmailTemplate template, {
  required bool canManage,
}) async {
  final edit = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(template.name),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(status: template.isActive ? 'active' : 'inactive'),
                  Text(
                    'Updated ${Fmt.dateTime(template.updatedAt)}',
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Subject',
                style: Theme.of(dialogContext).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              SelectableText(template.subject ?? 'No subject'),
              const SizedBox(height: 16),
              Text('Body', style: Theme.of(dialogContext).textTheme.titleSmall),
              const SizedBox(height: 4),
              SelectableText(template.body),
              const SizedBox(height: 16),
              Text(
                'Variables (extracted by the server)',
                style: Theme.of(dialogContext).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              TemplateVariableChips(variables: template.variables),
              if (template.createdAt != null) ...[
                const SizedBox(height: 16),
                Text(
                  'Created ${Fmt.dateTime(template.createdAt)}',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Close'),
        ),
        if (canManage)
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit'),
          ),
      ],
    ),
  );
  if (edit == true && context.mounted) {
    await showEmailTemplateEditor(context, template: template);
  }
}

/// Create (no [template]) or full-replace edit dialog. The edit
/// form always sends `is_active` explicitly: the server defaults
/// an omitted value to true, which would silently reactivate an
/// inactive template. Server errors (409 duplicate name, 422
/// validation) are shown verbatim and keep the dialog open.
Future<void> showEmailTemplateEditor(
  BuildContext context, {
  EmailTemplate? template,
}) async {
  final saved = await showDialog<EmailTemplate>(
    context: context,
    builder: (_) => _EmailTemplateEditorDialog(template: template),
  );
  if (saved == null || !context.mounted) return;
  showSnack(
    context,
    template == null
        ? 'Created template "${saved.name}".'
        : 'Saved template "${saved.name}".',
  );
}

class _EmailTemplateEditorDialog extends ConsumerStatefulWidget {
  const _EmailTemplateEditorDialog({this.template});
  final EmailTemplate? template;

  @override
  ConsumerState<_EmailTemplateEditorDialog> createState() =>
      _EmailTemplateEditorDialogState();
}

class _EmailTemplateEditorDialogState
    extends ConsumerState<_EmailTemplateEditorDialog> {
  late final _name = TextEditingController(text: widget.template?.name ?? '');
  late final _subject = TextEditingController(
    text: widget.template?.subject ?? '',
  );
  late final _body = TextEditingController(text: widget.template?.body ?? '');
  late bool _isActive = widget.template?.isActive ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final input = EmailTemplateInput(
      name: _name.text,
      subject: _subject.text,
      body: _body.text,
      isActive: _isActive,
    );
    final validationError = validateEmailTemplateInput(input);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    final notifier = ref.read(emailTemplatesProvider.notifier);
    final template = widget.template;
    final result = template == null
        ? await notifier.create(input)
        : await notifier.update(template.id, input);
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

  @override
  Widget build(BuildContext context) {
    final creating = widget.template == null;
    return AlertDialog(
      title: Text(creating ? 'New email template' : 'Edit email template'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _subject,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Subject (optional)',
                  helperText:
                      'Leave empty for no subject. Clearing it '
                      'removes the stored subject.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _body,
                minLines: 6,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  labelText: 'Body',
                  helperText:
                      'Use placeholders like {{first_name}}; the '
                      'server extracts the variable list when you '
                      'save.',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                subtitle: Text(
                  _isActive
                      ? 'This template is active.'
                      : 'This template is inactive.',
                ),
                value: _isActive,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _isActive = value),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                NoticeBanner(message: _error!, isError: true),
              ],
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
          label: Text(
            _saving
                ? 'Saving…'
                : creating
                ? 'Create template'
                : 'Save changes',
          ),
        ),
      ],
    );
  }
}

/// Delete confirmation. Server errors are shown verbatim inside
/// the dialog and keep it open.
Future<void> showDeleteEmailTemplate(
  BuildContext context,
  EmailTemplate template,
) async {
  final deleted = await showDialog<bool>(
    context: context,
    builder: (_) => _DeleteEmailTemplateDialog(template: template),
  );
  if (deleted == true && context.mounted) {
    showSnack(context, 'Deleted template "${template.name}".');
  }
}

class _DeleteEmailTemplateDialog extends ConsumerStatefulWidget {
  const _DeleteEmailTemplateDialog({required this.template});
  final EmailTemplate template;

  @override
  ConsumerState<_DeleteEmailTemplateDialog> createState() =>
      _DeleteEmailTemplateDialogState();
}

class _DeleteEmailTemplateDialogState
    extends ConsumerState<_DeleteEmailTemplateDialog> {
  bool _deleting = false;
  String? _error;

  Future<void> _delete() async {
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _deleting = true;
      _error = null;
    });
    final result = await ref
        .read(emailTemplatesProvider.notifier)
        .delete(widget.template.id);
    if (!mounted) return;
    if (ref.read(sessionProvider)?.workspace.id != workspaceId) {
      Navigator.of(context).pop(false);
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
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Delete email template?'),
      content: SizedBox(
        width: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '"${widget.template.name}" will be permanently '
              'deleted from this workspace. This cannot be undone.',
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              NoticeBanner(message: _error!, isError: true),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _deleting ? null : _delete,
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          icon: const Icon(Icons.delete_outline),
          label: Text(_deleting ? 'Deleting…' : 'Delete'),
        ),
      ],
    );
  }
}
