import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/usecases/crm_completeness_usecases.dart';
import 'package:material_ui/material_ui.dart';

/// Create-definition form. Returns the input, or null when
/// cancelled. Client checks mirror the server rules for
/// immediate feedback; the server's answer stays verbatim.
Future<CreateCustomFieldInput?> showCreateDefinitionDialog(
  BuildContext context, {
  String? initialEntityType,
}) => showDialog<CreateCustomFieldInput>(
  context: context,
  builder: (_) => _DefinitionDialog(initialEntityType: initialEntityType),
);

/// Edit-definition form: label/options/required/help/position
/// only — key, entity type and field type are immutable.
Future<PatchCustomFieldInput?> showEditDefinitionDialog(
  BuildContext context,
  CustomFieldDefinition existing,
) => showDialog<PatchCustomFieldInput>(
  context: context,
  builder: (_) => _DefinitionDialog(existing: existing),
);

class _DefinitionDialog extends StatefulWidget {
  const _DefinitionDialog({this.existing, this.initialEntityType});
  final CustomFieldDefinition? existing;
  final String? initialEntityType;

  @override
  State<_DefinitionDialog> createState() => _DefinitionDialogState();
}

class _DefinitionDialogState extends State<_DefinitionDialog> {
  late String _entityType;
  late String _fieldType;
  late bool _required;
  final _key = TextEditingController();
  final _label = TextEditingController();
  final _options = TextEditingController();
  final _help = TextEditingController();
  final _position = TextEditingController();
  String? _error;

  bool get _editing => widget.existing != null;
  bool get _needsOptions =>
      _fieldType == 'select' || _fieldType == 'multi_select';

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _entityType =
        existing?.entityType ??
        widget.initialEntityType ??
        crmEntityTypes.first;
    _fieldType = existing?.fieldType ?? customFieldTypes.first;
    _required = existing?.required ?? false;
    _label.text = existing?.label ?? '';
    _options.text = existing?.options.join('\n') ?? '';
    _help.text = existing?.helpText ?? '';
    _position.text = '${existing?.position ?? 0}';
  }

  @override
  void dispose() {
    _key.dispose();
    _label.dispose();
    _options.dispose();
    _help.dispose();
    _position.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _label.text.trim();
    final options = _needsOptions
        ? parseCustomFieldOptions(_options.text)
        : const <String>[];
    final position = int.tryParse(_position.text.trim());
    String? error;
    if (!_editing && !isValidCustomFieldKey(_key.text.trim())) {
      error =
          'Key must be 2-48 characters of lowercase letters, '
          'digits and underscores, starting with a letter.';
    } else if (label.isEmpty || label.length > 120) {
      error = 'Label must be 1-120 characters.';
    } else if (_needsOptions && options.isEmpty) {
      error = 'Select fields need at least one option.';
    } else if (_help.text.trim().length > 500) {
      error = 'Help text must be at most 500 characters.';
    } else if (position == null || position < 0 || position > 10000) {
      error = 'Position must be 0-10000.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (_editing) {
      Navigator.pop(
        context,
        PatchCustomFieldInput(
          label: label,
          options: _needsOptions ? options : null,
          required: _required,
          helpText: _help.text.trim(),
          position: position!,
        ),
      );
    } else {
      Navigator.pop(
        context,
        CreateCustomFieldInput(
          entityType: _entityType,
          key: _key.text.trim(),
          label: label,
          fieldType: _fieldType,
          options: options,
          required: _required,
          helpText: _help.text.trim(),
          position: position,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(_editing ? 'Edit custom field' : 'New custom field'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_editing)
              Text(
                '${Fmt.humanize(existing!.entityType)} · '
                'custom_${existing.key} · '
                '${Fmt.humanize(existing.fieldType)} '
                '(key, entity and type cannot change)',
              )
            else ...[
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: const Key('cf-entity'),
                initialValue: _entityType,
                decoration: const InputDecoration(labelText: 'Applies to'),
                items: [
                  for (final entity in crmEntityTypes)
                    DropdownMenuItem(
                      value: entity,
                      child: Text(Fmt.humanize(entity)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _entityType = value ?? _entityType),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('cf-key'),
                controller: _key,
                decoration: const InputDecoration(
                  labelText: 'Key',
                  helperText: 'Lowercase slug, e.g. budget_range',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: const Key('cf-type'),
                initialValue: _fieldType,
                decoration: const InputDecoration(labelText: 'Field type'),
                items: [
                  for (final type in customFieldTypes)
                    DropdownMenuItem(
                      value: type,
                      child: Text(Fmt.humanize(type)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _fieldType = value ?? _fieldType),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              key: const Key('cf-label'),
              controller: _label,
              decoration: const InputDecoration(labelText: 'Label'),
            ),
            if (_needsOptions) ...[
              const SizedBox(height: 10),
              TextField(
                key: const Key('cf-options'),
                controller: _options,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Options',
                  helperText: 'One option per line',
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              key: const Key('cf-help'),
              controller: _help,
              decoration: const InputDecoration(
                labelText: 'Help text (optional)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('cf-position'),
              controller: _position,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Position',
                helperText: 'Lower shows first (0-10000)',
              ),
            ),
            SwitchListTile(
              key: const Key('cf-required'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Required'),
              subtitle: const Text(
                'Every record must hold a value when values are saved',
              ),
              value: _required,
              onChanged: (value) => setState(() => _required = value),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('cf-submit'),
          onPressed: _submit,
          child: Text(_editing ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}
