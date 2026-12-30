import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:material_ui/material_ui.dart';

/// Create-view form. Returns the input, or null when
/// cancelled. Filter/column/sort choices come from the
/// backend's exact allowlists; [canShare] mirrors the
/// server's all-scope requirement for shared views (the
/// server's answer stays verbatim if it disagrees).
Future<CreateSavedViewInput?> showCreateSavedViewDialog(
  BuildContext context, {
  String? initialEntityType,
  required bool canShare,
}) => showDialog<CreateSavedViewInput>(
  context: context,
  builder: (_) => _SavedViewDialog(
    initialEntityType: initialEntityType,
    canShare: canShare,
  ),
);

/// Edit-view form: name, visibility, default, filters,
/// columns and sort — entity type and owner are immutable
/// server-side and shown read-only.
Future<PatchSavedViewInput?> showEditSavedViewDialog(
  BuildContext context,
  SavedView existing, {
  required bool canShare,
}) => showDialog<PatchSavedViewInput>(
  context: context,
  builder: (_) => _SavedViewDialog(existing: existing, canShare: canShare),
);

class _SavedViewDialog extends StatefulWidget {
  const _SavedViewDialog({
    this.existing,
    this.initialEntityType,
    required this.canShare,
  });
  final SavedView? existing;
  final String? initialEntityType;

  /// True when `crm.views.manage` is held at all scope.
  final bool canShare;

  @override
  State<_SavedViewDialog> createState() => _SavedViewDialogState();
}

class _SavedViewDialogState extends State<_SavedViewDialog> {
  late String _entityType;
  late String _visibility;
  late bool _isDefault;
  final _name = TextEditingController();
  final Map<String, TextEditingController> _filters = {};
  bool? _doNotContact;
  late Set<String> _columns;
  String? _sortField;
  String _sortDirection = 'asc';
  String? _error;

  bool get _editing => widget.existing != null;

  List<String> get _filterKeys => savedViewFilterKeys[_entityType] ?? const [];
  List<String> get _columnKeys {
    final catalog = savedViewColumnKeys[_entityType] ?? const <String>[];
    // Keep stored custom_<key> columns selectable so editing a
    // view never silently drops them.
    final extras = _columns.where((c) => !catalog.contains(c)).toList()..sort();
    return [...catalog, ...extras];
  }

  List<String> get _sortKeys => savedViewSortKeys[_entityType] ?? const [];

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _entityType =
        existing?.entityType ??
        widget.initialEntityType ??
        crmEntityTypes.first;
    _visibility = existing?.visibility ?? 'private';
    _isDefault = existing?.isDefault ?? false;
    _name.text = existing?.name ?? '';
    _columns = {...?existing?.columns};
    _sortField = existing?.sortField;
    _sortDirection = existing?.sortDirection ?? 'asc';
    _resetFilterControllers(existing?.filters ?? const {});
  }

  void _resetFilterControllers(Map<String, Object?> values) {
    for (final controller in _filters.values) {
      controller.dispose();
    }
    _filters.clear();
    for (final key in _filterKeys) {
      if (key == 'do_not_contact') continue;
      _filters[key] = TextEditingController(
        text: values[key]?.toString() ?? '',
      );
    }
    final dnc = values['do_not_contact'];
    _doNotContact = dnc is bool ? dnc : null;
  }

  @override
  void dispose() {
    _name.dispose();
    for (final controller in _filters.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changeEntity(String entityType) {
    setState(() {
      _entityType = entityType;
      _columns = {};
      _sortField = null;
      _sortDirection = 'asc';
      _resetFilterControllers(const {});
    });
  }

  void _submit() {
    final name = _name.text.trim();
    final filters = <String, Object?>{};
    String? error;
    if (name.isEmpty || name.length > 120) {
      error = 'Name must be 1-120 characters.';
    }
    for (final key in _filterKeys) {
      if (key == 'do_not_contact') {
        if (_doNotContact != null) filters[key] = _doNotContact;
        continue;
      }
      final value = _filters[key]?.text.trim() ?? '';
      if (value.isEmpty) continue;
      if (value.length > 200) {
        error ??= 'Filter ${Fmt.humanize(key)} must be at most 200 characters.';
        continue;
      }
      filters[key] = value;
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    // Columns keep catalog order, not tap order.
    final columns = _columnKeys.where(_columns.contains).toList();
    final sort = <String, Object?>{
      if (_sortField != null) 'field': _sortField,
      if (_sortField != null) 'direction': _sortDirection,
    };
    if (_editing) {
      Navigator.pop(
        context,
        PatchSavedViewInput(
          name: name,
          visibility: _visibility,
          isDefault: _isDefault,
          filters: filters,
          columns: columns,
          sort: sort,
        ),
      );
    } else {
      Navigator.pop(
        context,
        CreateSavedViewInput(
          entityType: _entityType,
          name: name,
          visibility: _visibility,
          isDefault: _isDefault,
          filters: filters,
          columns: columns,
          sort: sort,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(_editing ? 'Edit saved view' : 'New saved view'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_editing)
              Text(
                '${Fmt.humanize(existing!.entityType)} view '
                '(record type and owner cannot change)',
              )
            else
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: const Key('view-entity'),
                initialValue: _entityType,
                decoration: const InputDecoration(labelText: 'Applies to'),
                items: [
                  for (final entity in crmEntityTypes)
                    DropdownMenuItem(
                      value: entity,
                      child: Text(Fmt.humanize(entity)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null && value != _entityType) {
                    _changeEntity(value);
                  }
                },
              ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('view-name'),
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('view-visibility-private'),
                  label: const Text('Private'),
                  selected: _visibility == 'private',
                  onSelected: (_) => setState(() => _visibility = 'private'),
                ),
                ChoiceChip(
                  key: const Key('view-visibility-shared'),
                  label: const Text('Shared'),
                  selected: _visibility == 'shared',
                  onSelected: widget.canShare
                      ? (_) => setState(() => _visibility = 'shared')
                      : null,
                ),
              ],
            ),
            if (!widget.canShare)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Shared views need crm.views.manage at all '
                  'scope, which your role does not hold.',
                ),
              ),
            SwitchListTile(
              key: const Key('view-default'),
              contentPadding: EdgeInsets.zero,
              title: const Text('My default view'),
              subtitle: Text(
                'Default for ${_entityType}s; replaces your '
                'previous default for this record type',
              ),
              value: _isDefault,
              onChanged: (value) => setState(() => _isDefault = value),
            ),
            const SizedBox(height: 6),
            Text('Filters', style: Theme.of(context).textTheme.titleSmall),
            for (final key in _filterKeys)
              if (key == 'do_not_contact')
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: const Key('view-filter-do_not_contact'),
                  initialValue: _doNotContact == null
                      ? 'any'
                      : _doNotContact!
                      ? 'yes'
                      : 'no',
                  decoration: const InputDecoration(
                    labelText: 'Do not contact',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'any', child: Text('Any')),
                    DropdownMenuItem(value: 'yes', child: Text('Yes')),
                    DropdownMenuItem(value: 'no', child: Text('No')),
                  ],
                  onChanged: (value) => setState(
                    () => _doNotContact = switch (value) {
                      'yes' => true,
                      'no' => false,
                      _ => null,
                    },
                  ),
                )
              else
                TextField(
                  key: Key('view-filter-$key'),
                  controller: _filters[key],
                  decoration: InputDecoration(
                    labelText: Fmt.humanize(key),
                    helperText: key.endsWith('_id') || key == 'assigned_to'
                        ? 'Record id'
                        : null,
                  ),
                ),
            const SizedBox(height: 12),
            Text(
              'Pinned columns',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final column in _columnKeys)
                  FilterChip(
                    key: Key('view-column-$column'),
                    label: Text(Fmt.humanize(column)),
                    selected: _columns.contains(column),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _columns.add(column);
                      } else {
                        _columns.remove(column);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              key: const Key('view-sort-field'),
              initialValue: _sortField ?? '',
              decoration: const InputDecoration(labelText: 'Sort by'),
              items: [
                const DropdownMenuItem(value: '', child: Text('No sort')),
                for (final field in _sortKeys)
                  DropdownMenuItem(
                    value: field,
                    child: Text(Fmt.humanize(field)),
                  ),
              ],
              onChanged: (value) => setState(
                () => _sortField = (value == null || value.isEmpty)
                    ? null
                    : value,
              ),
            ),
            if (_sortField != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('view-sort-asc'),
                    label: const Text('Ascending'),
                    selected: _sortDirection == 'asc',
                    onSelected: (_) => setState(() => _sortDirection = 'asc'),
                  ),
                  ChoiceChip(
                    key: const Key('view-sort-desc'),
                    label: const Text('Descending'),
                    selected: _sortDirection == 'desc',
                    onSelected: (_) => setState(() => _sortDirection = 'desc'),
                  ),
                ],
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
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
          key: const Key('view-submit'),
          onPressed: _submit,
          child: Text(_editing ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}
