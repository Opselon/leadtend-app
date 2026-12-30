import 'dart:typed_data';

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
import 'package:leadtend_app/features/crm_completeness/presentation/widgets/definition_dialog.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/widgets/saved_view_dialog.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/widgets/step_up.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// CRM records hub (waves 61–62): custom-field definitions,
/// saved list views and permission-scoped list export with
/// its ledger. Exact rbac_guard keys: definitions list
/// `crm.custom_fields.view`, schema writes
/// `crm.custom_fields.manage` (step-up gated), saved views
/// list/get `crm.views.view` and create/patch/delete/default
/// `crm.views.manage` (shared writes need manage at all
/// scope; no step-up), export + ledger `crm.export`
/// (download also needs the entity view key and step-up; a
/// picked saved view resolves its filters server-side via
/// `view_id`). Each section fetches only with its own key; a
/// manage-without-view session can still create a field or a
/// view and fetches nothing. Record values and timelines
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

  String? _viewEntityFilter;

  String _exportEntity = crmEntityTypes.first;
  String _exportFormat = 'csv';
  bool _includeCustomFields = true;
  String? _exportViewId;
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

  Future<void> _mutateView<T>(
    Future<Result<T>> Function() action,
    String success,
  ) async {
    setState(() => _busy = true);
    final result = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      ref.invalidate(savedViewsProvider);
      showSnack(context, success);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _createView(bool canShare) async {
    final input = await showCreateSavedViewDialog(
      context,
      initialEntityType: _viewEntityFilter,
      canShare: canShare,
    );
    if (input == null || !mounted) return;
    final repo = ref.read(crmCompletenessRepositoryProvider);
    await _mutateView(() => repo.createView(input), 'Saved view created.');
  }

  Future<void> _editView(SavedView view, bool canShare) async {
    final input = await showEditSavedViewDialog(
      context,
      view,
      canShare: canShare,
    );
    if (input == null || !mounted) return;
    final repo = ref.read(crmCompletenessRepositoryProvider);
    await _mutateView(
      () => repo.patchView(view.id, input),
      'Saved view updated.',
    );
  }

  Future<void> _deleteView(SavedView view) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete saved view?',
      message:
          '"${view.name}" will be removed for '
          '${view.shared ? 'the whole workspace' : 'you'}. '
          'Records are not affected.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    if (_exportViewId == view.id) _exportViewId = null;
    final repo = ref.read(crmCompletenessRepositoryProvider);
    await _mutateView(() => repo.deleteView(view.id), 'Saved view deleted.');
  }

  Future<void> _makeDefaultView(SavedView view) async {
    final repo = ref.read(crmCompletenessRepositoryProvider);
    await _mutateView(
      () => repo.setDefaultView(view.id),
      '"${view.name}" is now your default ${view.entityType} view.',
    );
  }

  /// Fresh single-view fetch (GET /crm/views/{id}) so the
  /// detail always shows the server's stored definition.
  Future<void> _showViewDetail(SavedView view) async {
    setState(() => _busy = true);
    final repo = ref.read(crmCompletenessRepositoryProvider);
    final result = await repo.getView(view.id);
    if (!mounted) return;
    setState(() => _busy = false);
    final fresh = result.valueOrNull;
    if (fresh == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(fresh.name),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                [
                  Fmt.humanize(fresh.entityType),
                  fresh.shared ? 'Shared' : 'Private',
                  // is_default is the owner's default; only
                  // label it personal for the owner.
                  if (fresh.isDefault &&
                      fresh.ownerUserId ==
                          ref.read(
                            sessionProvider.select(
                              (session) => session?.user.id,
                            ),
                          ))
                    'Your default',
                ].join(' · '),
              ),
              const SizedBox(height: 10),
              Text(
                'Filters',
                style: Theme.of(dialogContext).textTheme.titleSmall,
              ),
              if (fresh.filters.isEmpty)
                const Text('No filters — every record you can see.')
              else
                for (final entry in fresh.filters.entries)
                  Text(
                    '${Fmt.humanize(entry.key)}: '
                    '${displayCustomFieldValue(entry.value)}',
                  ),
              const SizedBox(height: 10),
              Text(
                'Pinned columns',
                style: Theme.of(dialogContext).textTheme.titleSmall,
              ),
              Text(
                fresh.columns.isEmpty
                    ? 'None pinned.'
                    : fresh.columns.map(Fmt.humanize).join(', '),
              ),
              const SizedBox(height: 10),
              Text('Sort', style: Theme.of(dialogContext).textTheme.titleSmall),
              Text(
                fresh.sortField == null
                    ? 'No sort.'
                    : '${Fmt.humanize(fresh.sortField!)} '
                          '${fresh.sortDirection ?? ''}',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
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
        viewId: _exportViewId,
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
    final canViewViews = caps.has(Perm.crmViewsView);
    final canManageViews = caps.has(Perm.crmViewsManage);
    final canExport = caps.has(Perm.crmExport);
    return PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const PageHeader(
            title: 'CRM records',
            subtitle:
                'Custom fields, saved views, record timelines '
                'and permission-scoped export',
            eyebrow: 'CRM',
          ),
          if (canViewDefinitions || canManageDefinitions) ...[
            const SizedBox(height: 16),
            _definitionsCard(canViewDefinitions, canManageDefinitions),
          ],
          if (canViewViews || canManageViews) ...[
            const SizedBox(height: 16),
            _viewsCard(caps, canViewViews, canManageViews),
          ],
          if (canExport) ...[
            const SizedBox(height: 16),
            _exportCard(caps),
            const SizedBox(height: 16),
            _ledgerCard(),
          ],
          if (!canViewDefinitions &&
              !canManageDefinitions &&
              !canViewViews &&
              !canManageViews &&
              !canExport)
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

  Widget _viewsCard(Capabilities caps, bool canView, bool canManage) {
    final manageScope = caps.scopeOf(Perm.crmViewsManage);
    final canShare = manageScope == 'all';
    final currentUserId = ref.watch(
      sessionProvider.select((session) => session?.user.id),
    );
    return SectionCard(
      title: 'Saved views',
      subtitle:
          'Named filter, column and sort definitions for lead, '
          'account and contact lists (max 50 per record type)',
      trailing: canManage
          ? FilledButton.icon(
              key: const Key('view-create'),
              onPressed: _busy ? null : () => _createView(canShare),
              icon: const Icon(Icons.add),
              label: const Text('New view'),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canView)
            const Text(
              'Your role can create saved views but cannot '
              'list them (missing crm.views.view), so '
              'nothing is fetched here.',
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('view-filter-all'),
                  label: const Text('All'),
                  selected: _viewEntityFilter == null,
                  onSelected: (_) => setState(() => _viewEntityFilter = null),
                ),
                for (final entity in crmEntityTypes)
                  ChoiceChip(
                    key: Key('view-filter-$entity'),
                    label: Text('${Fmt.humanize(entity)}s'),
                    selected: _viewEntityFilter == entity,
                    onSelected: (_) =>
                        setState(() => _viewEntityFilter = entity),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ref
                .watch(savedViewsProvider(_viewEntityFilter))
                .when(
                  data: (views) => views.isEmpty
                      ? const Text(
                          'No saved views yet for this filter. '
                          'Shared views and your private views '
                          'will appear here.',
                        )
                      : Column(
                          children: [
                            for (final view in views)
                              _viewTile(
                                view,
                                currentUserId: currentUserId,
                                manageScope: manageScope,
                                canShare: canShare,
                              ),
                          ],
                        ),
                  loading: () =>
                      const LoadingState(label: 'Loading saved views…'),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () =>
                        ref.invalidate(savedViewsProvider(_viewEntityFilter)),
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _viewTile(
    SavedView view, {
    required String? currentUserId,
    required String? manageScope,
    required bool canShare,
  }) {
    final own = view.ownerUserId == currentUserId;
    final editable = canEditSavedView(
      view,
      currentUserId: currentUserId,
      manageScope: manageScope,
    );
    return ListTile(
      key: Key('view-tile-${view.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(view.isDefault && own ? '${view.name} ★' : view.name),
      subtitle: Text(
        [
          Fmt.humanize(view.entityType),
          view.shared ? 'Shared' : 'Private',
          if (own) 'Yours',
          if (view.isDefault && own) 'Default',
          describeSavedView(view),
        ].join(' · '),
      ),
      onTap: _busy ? null : () => _showViewDetail(view),
      trailing: (editable || (own && manageScope != null && !view.isDefault))
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (own && manageScope != null && !view.isDefault)
                  IconButton(
                    key: Key('view-default-${view.id}'),
                    tooltip: 'Make my default',
                    icon: const Icon(Icons.star_outline),
                    onPressed: _busy ? null : () => _makeDefaultView(view),
                  ),
                if (editable) ...[
                  IconButton(
                    key: Key('view-edit-${view.id}'),
                    tooltip: 'Edit view',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: _busy ? null : () => _editView(view, canShare),
                  ),
                  IconButton(
                    key: Key('view-delete-${view.id}'),
                    tooltip: 'Delete view',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _busy ? null : () => _deleteView(view),
                  ),
                ],
              ],
            )
          : null,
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
                  onSelected: (_) => setState(() {
                    _exportEntity = entity;
                    _exportViewId = null;
                  }),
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
          if (caps.has(Perm.crmViewsView)) _exportViewPicker(),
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

  /// Saved-view picker for the export: only rendered (and
  /// only fetching) with `crm.views.view`. The picked view's
  /// filters resolve server-side via `view_id`; no view
  /// picked exports the whole visible list.
  Widget _exportViewPicker() {
    final currentUserId = ref.watch(
      sessionProvider.select((session) => session?.user.id),
    );
    return ref
        .watch(savedViewsProvider(_exportEntity))
        .when(
          data: (views) {
            if (views.isEmpty) {
              return const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'No saved views for this record type; the '
                  'whole visible list will be exported.',
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                key: const Key('export-view'),
                initialValue: _exportViewId ?? '',
                decoration: const InputDecoration(
                  labelText: 'Saved view (optional)',
                  helperText:
                      'Exports only records matching the view '
                      'filters',
                ),
                items: [
                  const DropdownMenuItem(value: '', child: Text('All records')),
                  for (final view in views)
                    DropdownMenuItem(
                      value: view.id,
                      child: Text(
                        view.isDefault && view.ownerUserId == currentUserId
                            ? '${view.name} ★'
                            : view.name,
                      ),
                    ),
                ],
                onChanged: (value) => setState(
                  () => _exportViewId = (value == null || value.isEmpty)
                      ? null
                      : value,
                ),
              ),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Loading saved views…'),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    error is Failure
                        ? error.message
                        : 'Saved views could not be loaded.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('export-view-retry'),
                  onPressed: () =>
                      ref.invalidate(savedViewsProvider(_exportEntity)),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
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
