import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/usecases/communication_template_usecases.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/controllers/communication_templates_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Full template detail: channel, subject and selectable body
/// exactly as the server returned them. Record-only: there is
/// no edit or delete operation for communication templates.
Future<void> showCommunicationTemplateDetails(
  BuildContext context,
  CommunicationTemplate template,
) => showDialog<void>(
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
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(communicationChannelLabel(template.channel)),
                ),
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
        onPressed: () => Navigator.of(dialogContext).pop(),
        child: const Text('Close'),
      ),
    ],
  ),
);

/// Create dialog. [canView] is false for a manage-without-view
/// session: it calls the repository directly and never touches
/// the list provider (which would fetch). Server errors (409
/// duplicate name, 422 validation) are shown verbatim and keep
/// the dialog open.
Future<void> showCreateCommunicationTemplate(
  BuildContext context, {
  required bool canView,
}) async {
  final created = await showDialog<CommunicationTemplate>(
    context: context,
    builder: (_) => _CreateCommunicationTemplateDialog(canView: canView),
  );
  if (created == null || !context.mounted) return;
  showSnack(context, 'Created template "${created.name}".');
}

class _CreateCommunicationTemplateDialog extends ConsumerStatefulWidget {
  const _CreateCommunicationTemplateDialog({required this.canView});
  final bool canView;

  @override
  ConsumerState<_CreateCommunicationTemplateDialog> createState() =>
      _CreateCommunicationTemplateDialogState();
}

class _CreateCommunicationTemplateDialogState
    extends ConsumerState<_CreateCommunicationTemplateDialog> {
  final _name = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String _channel = communicationTemplateChannels.first;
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
    final input = CommunicationTemplateInput(
      name: _name.text,
      channel: _channel,
      subject: _subject.text,
      body: _body.text,
    );
    final validationError = validateCommunicationTemplateInput(input);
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
        ? await ref.read(communicationTemplatesProvider.notifier).create(input)
        : await ref
              .read(communicationTemplatesRepositoryProvider)
              .create(input);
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
    return AlertDialog(
      title: const Text('New communication template'),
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
              TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  helperText: 'Unique in this workspace.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _channel,
                decoration: const InputDecoration(
                  labelText: 'Channel',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final channel in communicationTemplateChannels)
                    DropdownMenuItem(
                      value: channel,
                      child: Text(communicationChannelLabel(channel)),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _channel = value ?? _channel),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _subject,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Subject (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _body,
                minLines: 4,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  labelText: 'Body',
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
          label: Text(_saving ? 'Saving…' : 'Create template'),
        ),
      ],
    );
  }
}
