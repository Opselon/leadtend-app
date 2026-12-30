import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/controllers/crm_completeness_controller.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/widgets/definition_dialog.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/widgets/step_up.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// CRM records hub (wave 61): custom-field definitions and
/// permission-scoped list export with its ledger. Exact
/// rbac_guard keys: definitions list
/// `crm.custom_fields.view`, schema writes
/// `crm.custom_fields.manage` (step-up gated), export +
/// ledger `crm.export` (download also needs the entity view
/// key and step-up). Each section fetches only with its own
/// key; a manage-without-view session can still create a
/// field and fetches nothing. Record values and timelines
/// live on the lead/account/contact detail pages. Staff data
/// and export files are never cached or stored on device.
class CrmCompletenessPage extends ConsumerStatefulWidget {
  const CrmCompletenessPage({super.key, this.shareOverride});

  /// Test seam over the platform share sheet.
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  ConsumerState<CrmCompletenessPage> createState() =>
      _CrmCompletenessPageState();
}

class _CrmCompletenessPageState extends ConsumerState<CrmCompletenessPage> {
  String? _entityFilter;
  bool _includeArchived = false;
  bool _busy = false;

  String _exportEntity = crmEntityTypes.first;
  String _exportFormat = 'csv';
  bool _includeCustomFields = true;
  int _ledgerPages = 1;

  DefinitionsArgs get _definitionsArgs =>
      (entityType: _entityFilter, includeArchived: _includeArchived);

  Future<void> _mutateDefinition<T>(
    Future<Result<T>> Function() action,
    String success,
  ) async {
    setState(() => _busy = true);
    final result = await withStepUp(context, ref, action);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      ref.invalidate(customFieldDefinitionsProvider);
      showSnack(context, success);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _create() async {
    final input = await showCreateDefinitionDialog(
      context,
      initialEntityType: _entityFilter,
    );
    if (input == null || !mounted) return;
    final repo = ref.read(crmCompletenessRepositoryProvider);
    await _mutateDefinition(
      () => repo.createDefinition(input),
      'Custom field created.',
    );
  }

  Future<void> _edit(CustomFieldDefinition definition) async {
    final input = await showEditDefinitionDialog(context, definition);
    if (input == null || !mounted) return;
    final repo = ref.read(crmCompletenessRepositoryProvider);
    await _mutateDefinition(
      () => repo.patchDefinition(definition.id, input),
      'Custom field updated.',
    );
  }

  Future<void> _setArchived(CustomFieldDefinition definition) async {
    final archiving = !definition.archived;
    final confirmed = await confirmDialog(
      context,
      title: archiving ? 'Archive custom field?' : 'Restore custom field?',
      message: archiving
          ? '"${definition.label}" will accept no new values. '
                'Stored values are kept and its key can be '
                're-created fresh.'
          : '"${definition.label}" will accept values again.',
      confirmLabel: archiving ? 'Archive' : 'Restore',
      destructive: archiving,
    );
    if (!confirmed || !mounted) return;
    final repo = ref.read(crmCompletenessRepositoryProvider);
    await _mutateDefinition(
      () => archiving
          ? repo.archiveDefinition(definition.id)
          : repo.unarchiveDefinition(definition.id),
      archiving ? 'Custom field archived.' : 'Custom field restored.',
    );
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    final repo = ref.read(crmCompletenessRepositoryProvider);
    final entity = _exportEntity;
    final format = _exportFormat;
    final includeCustom = _includeCustomFields;
    final result = await withStepUp(
      context,
      ref,
      () => repo.export(
        entityType: entity,
        format: format,
        includeCustomFields: includeCustom,
      ),
    );
    if (!mounted) return;
    final file = result.valueOrNull;
    if (file == null) {
      setState(() => _busy = false);
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    ref.invalidate(crmExportsProvider);
    try {
      final share = widget.shareOverride ?? SharePlus.instance.share;
      final outcome = await share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(file.bytes),
              name: file.filename,
              mimeType: format == 'csv' ? 'text/csv' : 'application/json',
            ),
          ],
          subject: 'LeadTend ${entity}s export',
        ),
      );
      if (!mounted) return;
      if (outcome.status == ShareResultStatus.unavailable) {
        showSnack(
          context,
          'Sharing is not available on this device, so the export '
          'could not be handed over. Nothing was saved.',
        );
      } else {
        showSnack(
          context,
          'Export ready${file.rows == null ? '' : ': ${file.rows} rows'}'
          '${file.truncated == true ? ' (truncated at the server row cap)' : ''}.',
        );
      }
    } on Object {
      if (mounted) {
        showSnack(
          context,
          'The export could not be shared on this device. '
          'Nothing was saved.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasCrmCompletenessAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include CRM custom fields or '
            'export. Ask a workspace admin if you need access.',
      );
    }
    final canViewDefinitions = caps.has(Perm.crmCustomFieldsView);
    final canManageDefinitions = caps.has(Perm.crmCustomFieldsManage);
    final canExport = caps.has(Perm.crmExport);
    return PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const PageHeader(
            title: 'CRM records',
            subtitle:
                'Custom fields, record timelines and '
                'permission-scoped export',
            eyebrow: 'CRM',
          ),
          if (canViewDefinitions || canManageDefinitions) ...[
            const SizedBox(height: 16),
            _definitionsCard(canViewDefinitions, canManageDefinitions),
          ],
          if (canExport) ...[
            const SizedBox(height: 16),
            _exportCard(caps),
            const SizedBox(height: 16),
            _ledgerCard(),
          ],
          if (!canViewDefinitions && !canManageDefinitions && !canExport)
            const SectionCard(
              title: 'Record timelines',
              child: Text(
                'Your role can view record timelines. Open a '
                'lead, account or contact to see its timeline.',
              ),
            ),
        ],
      ),
    );
  }

  Widget _definitionsCard(bool canView, bool canManage) {
    return SectionCard(
      title: 'Custom fields',
      subtitle:
          'Typed workspace fields for leads, accounts and '
          'contacts (max 50 per record type)',
      trailing: canManage
          ? FilledButton.icon(
              key: const Key('cf-create'),
              onPressed: _busy ? null : _create,
              icon: const Icon(Icons.add),
              label: const Text('New field'),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canView)
            const Text(
              'Your role can create custom fields but cannot '
              'list them (missing crm.custom_fields.view), so '
              'nothing is fetched here.',
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('cf-filter-all'),
                  label: const Text('All'),
                  selected: _entityFilter == null,
                  onSelected: (_) => setState(() => _entityFilter = null),
                ),
                for (final entity in crmEntityTypes)
                  ChoiceChip(
                    key: Key('cf-filter-$entity'),
                    label: Text('${Fmt.humanize(entity)}s'),
                    selected: _entityFilter == entity,
                    onSelected: (_) => setState(() => _entityFilter = entity),
                  ),
                FilterChip(
                  key: const Key('cf-include-archived'),
                  label: const Text('Include archived'),
                  selected: _includeArchived,
                  onSelected: (selected) =>
                      setState(() => _includeArchived = selected),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ref
                .watch(customFieldDefinitionsProvider(_definitionsArgs))
                .when(
                  data: (definitions) => definitions.isEmpty
                      ? const Text(
                          'No custom fields defined yet for '
                          'this filter.',
                        )
                      : Column(
                          children: [
                            for (final definition in definitions)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  definition.required
                                      ? '${definition.label} *'
                                      : definition.label,
                                ),
                                subtitle: Text(
                                  [
                                    Fmt.humanize(definition.entityType),
                                    'custom_${definition.key}',
                                    Fmt.humanize(definition.fieldType),
                                    if (definition.options.isNotEmpty)
                                      definition.options.join(', '),
                                    if (definition.helpText != null)
                                      definition.helpText!,
                                    if (definition.archived) 'Archived',
                                  ].join(' · '),
                                ),
                                trailing: canManage
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            key: Key(
                                              'cf-edit-${definition.key}',
                                            ),
                                            tooltip: 'Edit field',
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                            ),
                                            onPressed: _busy
                                                ? null
                                                : () => _edit(definition),
                                          ),
                                          IconButton(
                                            key: Key(
                                              'cf-archive-${definition.key}',
                                            ),
                                            tooltip: definition.archived
                                                ? 'Restore field'
                                                : 'Archive field',
                                            icon: Icon(
                                              definition.archived
                                                  ? Icons.unarchive_outlined
                                                  : Icons.archive_outlined,
                                            ),
                                            onPressed: _busy
                                                ? null
                                                : () =>
                                                      _setArchived(definition),
                                          ),
                                        ],
                                      )
                                    : null,
                              ),
                          ],
                        ),
                  loading: () =>
                      const LoadingState(label: 'Loading custom fields…'),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(
                      customFieldDefinitionsProvider(_definitionsArgs),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _exportCard(Capabilities caps) {
    final viewKey = switch (_exportEntity) {
      'account' => Perm.accountsView,
      'contact' => Perm.contactsView,
      _ => Perm.leadsView,
    };
    final canDownload = caps.has(viewKey);
    return SectionCard(
      title: 'Export records',
      subtitle:
          'Downloads only what your role can see on screen; '
          'every export is audit-logged by the server',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entity in crmEntityTypes)
                ChoiceChip(
                  key: Key('export-entity-$entity'),
                  label: Text('${Fmt.humanize(entity)}s'),
                  selected: _exportEntity == entity,
                  onSelected: (_) => setState(() => _exportEntity = entity),
                ),
              for (final format in const ['csv', 'json'])
                ChoiceChip(
                  key: Key('export-format-$format'),
                  label: Text(format.toUpperCase()),
                  selected: _exportFormat == format,
                  onSelected: (_) => setState(() => _exportFormat = format),
                ),
            ],
          ),
          SwitchListTile(
            key: const Key('export-include-custom'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Include custom fields'),
            subtitle: const Text('Adds custom_<key> columns'),
            value: _includeCustomFields,
            onChanged: (value) => setState(() => _includeCustomFields = value),
          ),
          if (!canDownload)
            Text(
              'Your role cannot view ${_exportEntity}s '
              '(missing $viewKey), so this export would be '
              'refused by the server.',
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('crm-export'),
              onPressed: _busy || !canDownload ? null : _export,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Export'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ledgerCard() {
    final records = <CrmExportRecord>[];
    int? total;
    Object? error;
    int? errorOffset;
    var loading = false;
    for (var page = 0; page < _ledgerPages; page++) {
      final offset = page * 50;
      ref
          .watch(crmExportsProvider(offset))
          .when(
            data: (data) {
              total ??= data.total;
              records.addAll(data.items);
            },
            loading: () => loading = true,
            error: (e, _) {
              error ??= e;
              errorOffset ??= offset;
            },
          );
    }
    return SectionCard(
      title: 'Export history',
      subtitle: 'Append-only ledger of completed exports',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null && records.isEmpty)
            ErrorState(
              failure: error is Failure
                  ? error! as Failure
                  : UnknownFailure(error.toString()),
              onRetry: () =>
                  ref.invalidate(crmExportsProvider(errorOffset ?? 0)),
            )
          else if (loading && records.isEmpty)
            const LoadingState(label: 'Loading export history…')
          else if (records.isEmpty)
            const Text('No exports yet.')
          else ...[
            for (final record in records)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.file_download_outlined),
                title: Text(
                  '${Fmt.humanize(record.entityType)}s · '
                  '${record.format.toUpperCase()} · '
                  '${record.rowCount} rows',
                ),
                subtitle: Text(
                  [
                    Fmt.dateTime(record.createdAt),
                    '${record.byteCount} bytes',
                    if (record.fieldGroups.isNotEmpty)
                      'groups: ${record.fieldGroups.join(', ')}',
                    if (record.truncated) 'Truncated at row cap',
                    'sha256 ${record.sha256.length > 12 ? record.sha256.substring(0, 12) : record.sha256}…',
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
                    key: const Key('exports-retry-page'),
                    onPressed: () =>
                        ref.invalidate(crmExportsProvider(errorOffset ?? 0)),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            if (total != null && records.length < total!)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('exports-load-more'),
                  onPressed: loading
                      ? null
                      : () => setState(() => _ledgerPages++),
                  icon: const Icon(Icons.expand_more),
                  label: Text('Load more (${records.length} of $total)'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
