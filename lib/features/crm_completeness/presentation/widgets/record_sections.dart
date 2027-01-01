import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/usecases/crm_completeness_usecases.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/controllers/crm_completeness_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Entity view/update permission keys, mirroring the backend
/// handler's `view_permission`/`update_permission` mapping.
(String view, String update) _entityPermissions(String entityType) =>
    switch (entityType) {
      'account' => (Perm.accountsView, Perm.accountsUpdate),
      'contact' => (Perm.contactsView, Perm.contactsUpdate),
      _ => (Perm.leadsView, Perm.leadsUpdate),
    };

/// Custom-field values for one lead/account/contact record.
/// Renders (and fetches) only with `crm.custom_fields.view`
/// plus the entity view key; editing additionally needs the
/// entity update key. Values are the server's stored set —
/// never cached, never invented; an unset field shows an em
/// dash. Saving sends the complete set (null clears).
class CustomFieldValuesSection extends ConsumerWidget {
  const CustomFieldValuesSection({
    super.key,
    required this.entityType,
    required this.entityId,
  });
  final String entityType;
  final String entityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    final (viewKey, updateKey) = _entityPermissions(entityType);
    if (!caps.has(Perm.crmCustomFieldsView) || !caps.has(viewKey)) {
      return const SizedBox.shrink();
    }
    final args = (entityType: entityType, entityId: entityId);
    final async = ref.watch(customFieldValuesProvider(args));
    final canEdit = caps.has(updateKey);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        SectionCard(
          title: 'Custom fields',
          subtitle:
              'Workspace fields for this ${Fmt.humanize(entityType).toLowerCase()}',
          trailing: canEdit
              ? TextButton.icon(
                  key: const Key('cf-values-edit'),
                  onPressed: async.value == null
                      ? null
                      : () => _edit(context, ref, async.value!),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit values'),
                )
              : null,
          child: async.when(
            data: (data) => data.definitions.isEmpty
                ? const Text(
                    'No custom fields are defined for '
                    'this record type yet.',
                  )
                : Column(
                    children: [
                      for (final definition in data.definitions)
                        // Plain growing row, not a ListTile: a long
                        // stored value in the trailing slot consumes
                        // the whole tile width at large text sizes
                        // and crashes layout. Label, help and value
                        // stack and wrap in full instead.
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                definition.required
                                    ? '${definition.label} *'
                                    : definition.label,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              if (definition.helpText != null)
                                Text(
                                  definition.helpText!,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                              const SizedBox(height: 2),
                              Text(
                                displayCustomFieldValue(
                                  data.values[definition.key],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
            loading: () => const LoadingState(label: 'Loading custom fields…'),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(customFieldValuesProvider(args)),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    CustomFieldValues current,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ValuesDialog(
        current: current,
        onSubmit: (values) async {
          final result = await ref
              .read(crmCompletenessRepositoryProvider)
              .putValues(entityType, entityId, values);
          return result.failureOrNull;
        },
      ),
    );
    if (saved == true && context.mounted) {
      ref.invalidate(
        customFieldValuesProvider((entityType: entityType, entityId: entityId)),
      );
      showSnack(context, 'Custom field values saved.');
    }
  }
}

class _ValuesDialog extends StatefulWidget {
  const _ValuesDialog({required this.current, required this.onSubmit});
  final CustomFieldValues current;

  /// Returns the server failure to show verbatim, or null on
  /// success. The dialog stays open on failure so edits are
  /// not lost.
  final Future<Failure?> Function(Map<String, Object?> values) onSubmit;

  @override
  State<_ValuesDialog> createState() => _ValuesDialogState();
}

class _ValuesDialogState extends State<_ValuesDialog> {
  final _text = <String, TextEditingController>{};
  final _choice = <String, Object?>{};
  final _multi = <String, Set<String>>{};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final definition in widget.current.definitions) {
      final value = widget.current.values[definition.key];
      switch (definition.fieldType) {
        case 'boolean' || 'select':
          _choice[definition.key] = value;
        case 'multi_select':
          _multi[definition.key] = {
            if (value is List) ...value.map((e) => '$e'),
          };
        default:
          _text[definition.key] = TextEditingController(
            text: value == null ? '' : displayCustomFieldValue(value),
          );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final values = <String, Object?>{};
    for (final definition in widget.current.definitions) {
      Object? value;
      switch (definition.fieldType) {
        case 'boolean' || 'select':
          value = _choice[definition.key];
        case 'multi_select':
          final chosen = _multi[definition.key] ?? const <String>{};
          value = chosen.isEmpty
              ? null
              : definition.options.where(chosen.contains).toList();
        default:
          final (parsed, error) = parseCustomFieldTextValue(
            definition,
            _text[definition.key]?.text ?? '',
          );
          if (error != null) {
            setState(() => _error = error);
            return;
          }
          value = parsed;
      }
      if (definition.required && value == null) {
        setState(() => _error = '${definition.label} is required.');
        return;
      }
      values[definition.key] = value;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await widget.onSubmit(values);
    if (!mounted) return;
    if (failure == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit custom field values'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final definition in widget.current.definitions) ...[
              _field(definition),
              const SizedBox(height: 12),
            ],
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
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('cf-values-save'),
          onPressed: _busy ? null : _submit,
          child: const Text('Save values'),
        ),
      ],
    );
  }

  Widget _field(CustomFieldDefinition definition) {
    final label = definition.required
        ? '${definition.label} *'
        : definition.label;
    switch (definition.fieldType) {
      case 'boolean':
        return DropdownButtonFormField<Object?>(
          isExpanded: true,
          key: Key('cf-value-${definition.key}'),
          initialValue: _choice[definition.key],
          decoration: InputDecoration(
            labelText: label,
            helperText: definition.helpText,
          ),
          items: const [
            DropdownMenuItem(child: Text('Not set')),
            DropdownMenuItem(value: true, child: Text('Yes')),
            DropdownMenuItem(value: false, child: Text('No')),
          ],
          onChanged: (value) => setState(() => _choice[definition.key] = value),
        );
      case 'select':
        return DropdownButtonFormField<Object?>(
          isExpanded: true,
          key: Key('cf-value-${definition.key}'),
          initialValue: _choice[definition.key],
          decoration: InputDecoration(
            labelText: label,
            helperText: definition.helpText,
          ),
          items: [
            const DropdownMenuItem(child: Text('Not set')),
            for (final option in definition.options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: (value) => setState(() => _choice[definition.key] = value),
        );
      case 'multi_select':
        final chosen = _multi[definition.key] ??= {};
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            if (definition.helpText != null) Text(definition.helpText!),
            for (final option in definition.options)
              CheckboxListTile(
                key: Key('cf-value-${definition.key}-$option'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(option),
                value: chosen.contains(option),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    chosen.add(option);
                  } else {
                    chosen.remove(option);
                  }
                }),
              ),
          ],
        );
      default:
        return TextField(
          key: Key('cf-value-${definition.key}'),
          controller: _text[definition.key],
          keyboardType: switch (definition.fieldType) {
            'number' => const TextInputType.numberWithOptions(decimal: true),
            'email' => TextInputType.emailAddress,
            'phone' => TextInputType.phone,
            'url' => TextInputType.url,
            _ => TextInputType.text,
          },
          decoration: InputDecoration(
            labelText: label,
            helperText:
                definition.helpText ??
                (definition.fieldType == 'date' ? 'YYYY-MM-DD' : null),
          ),
        );
    }
  }
}

/// Unified timeline for one lead/account/contact record,
/// newest first, with the backend's kind filter and offset
/// paging. Renders (and fetches) only with
/// `crm.timeline.view` plus the entity view key.
class CrmTimelineSection extends ConsumerStatefulWidget {
  const CrmTimelineSection({
    super.key,
    required this.entityType,
    required this.entityId,
  });
  final String entityType;
  final String entityId;

  @override
  ConsumerState<CrmTimelineSection> createState() => _CrmTimelineSectionState();
}

class _CrmTimelineSectionState extends ConsumerState<CrmTimelineSection> {
  final _kinds = <String>{};
  int _pages = 1;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final (viewKey, _) = _entityPermissions(widget.entityType);
    if (!caps.has(Perm.crmTimelineView) || !caps.has(viewKey)) {
      return const SizedBox.shrink();
    }
    final kindsKey = crmTimelineKinds.where(_kinds.contains).join(',');
    final entries = <CrmTimelineEntry>[];
    int? total;
    Object? error;
    TimelineArgs? errorArgs;
    var loading = false;
    for (var page = 0; page < _pages; page++) {
      final args = (
        entityType: widget.entityType,
        entityId: widget.entityId,
        kindsKey: kindsKey,
        offset: page * 50,
      );
      final async = ref.watch(crmTimelineProvider(args));
      async.when(
        data: (data) {
          total ??= data.total;
          entries.addAll(data.items);
        },
        loading: () => loading = true,
        error: (e, _) {
          error ??= e;
          errorArgs ??= args;
        },
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        SectionCard(
          title: 'Timeline',
          subtitle:
              'Activities, tasks, opportunities and audit events, newest first',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in crmTimelineKinds)
                    FilterChip(
                      key: Key('timeline-kind-$kind'),
                      label: Text(Fmt.humanize(kind)),
                      selected: _kinds.contains(kind),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _kinds.add(kind);
                        } else {
                          _kinds.remove(kind);
                        }
                        _pages = 1;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (error != null && entries.isEmpty)
                ErrorState(
                  failure: error is Failure
                      ? error! as Failure
                      : UnknownFailure(error.toString()),
                  onRetry: () =>
                      ref.invalidate(crmTimelineProvider(errorArgs!)),
                )
              else if (loading && entries.isEmpty)
                const LoadingState(label: 'Loading timeline…')
              else if (entries.isEmpty)
                const Text('No timeline entries yet.')
              else ...[
                for (final entry in entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_outlined),
                    title: Text(entry.title),
                    subtitle: Text(
                      [
                        Fmt.humanize(entry.kind),
                        if (entry.detail != null && entry.detail!.isNotEmpty)
                          entry.detail!,
                        Fmt.dateTime(entry.occurredAt),
                      ].join(' · '),
                    ),
                  ),
                if (error != null)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          error is Failure
                              ? (error! as Failure).message
                              : error.toString(),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('timeline-retry-page'),
                        onPressed: () =>
                            ref.invalidate(crmTimelineProvider(errorArgs!)),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                if (total != null && entries.length < total!)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('timeline-load-more'),
                      onPressed: loading
                          ? null
                          : () => setState(() => _pages++),
                      icon: const Icon(Icons.expand_more),
                      label: Text('Load more (${entries.length} of $total)'),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
