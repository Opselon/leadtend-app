import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/migration_models.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Business-migration onboarding wizard (ADR 0051): pick what to
/// bring over, download a template or export current data, upload
/// a CSV/XLSX file, review the server's per-row preview, then
/// commit. Preview writes nothing; re-importing the same file is
/// idempotent (skip mode) or overwrites matched rows (update
/// mode). Import history comes from the server audit log.
class MigrationPage extends ConsumerStatefulWidget {
  const MigrationPage({super.key});

  @override
  ConsumerState<MigrationPage> createState() => _MigrationPageState();
}

class _MigrationPageState extends ConsumerState<MigrationPage> {
  List<MigrationEntity> _entities = const [];
  int _maxFileBytes = 5 * 1024 * 1024;
  int _maxRows = 10000;
  bool _loading = true;
  Object? _loadError;

  String? _entity;
  String _mode = 'skip';
  String? _filename;
  List<int>? _bytes;
  MigrationReport? _preview;
  MigrationReport? _result;
  bool _busy = false;
  List<JsonMap> _jobs = const [];

  MigrationEntity? get _selected {
    for (final entity in _entities) {
      if (entity.entity == _entity) return entity;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(migrationRepositoryProvider);
    final result = await repo.entities();
    final jobs = await repo.jobs();
    if (!mounted) return;
    setState(() {
      _loading = false;
      result.fold((body) {
        _entities = [
          for (final item in body.nestedList('entities'))
            MigrationEntity.fromJson(item),
        ];
        _maxFileBytes = body.integer('max_file_bytes') ?? _maxFileBytes;
        _maxRows = body.integer('max_rows') ?? _maxRows;
        _entity ??= _entities.isEmpty ? null : _entities.first.entity;
        _loadError = null;
      }, (failure) => _loadError = failure);
      _jobs = itemsOf(jobs.valueOrNull);
    });
  }

  Future<void> _pickFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx'],
      withData: true,
    );
    final file = (picked == null || picked.files.isEmpty)
        ? null
        : picked.files.first;
    if (file == null || !mounted) return;
    final bytes = file.bytes;
    if (bytes == null) {
      showSnack(context, 'Could not read that file on this device.');
      return;
    }
    if (bytes.length > _maxFileBytes) {
      showSnack(
        context,
        'File is larger than ${_maxFileBytes ~/ (1024 * 1024)} MiB. '
        'Split it and import in parts.',
      );
      return;
    }
    setState(() {
      _filename = file.name;
      _bytes = bytes;
      _preview = null;
      _result = null;
    });
    await _runPreview();
  }

  String get _format =>
      (_filename ?? '').toLowerCase().endsWith('.xlsx') ? 'xlsx' : 'csv';

  Future<void> _runPreview() async {
    final entity = _entity;
    final bytes = _bytes;
    if (entity == null || bytes == null) return;
    setState(() => _busy = true);
    final result = await ref
        .read(migrationRepositoryProvider)
        .preview(
          entity: entity,
          format: _format,
          mode: _mode,
          filename: _filename ?? 'import.$_format',
          bytes: bytes,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (body) => setState(() => _preview = MigrationReport.fromJson(body)),
      (failure) => showSnack(context, failure.message),
    );
  }

  Future<void> _commit() async {
    final entity = _entity;
    final bytes = _bytes;
    if (entity == null || bytes == null) return;
    setState(() => _busy = true);
    final result = await ref
        .read(migrationRepositoryProvider)
        .importFile(
          entity: entity,
          format: _format,
          mode: _mode,
          filename: _filename ?? 'import.$_format',
          bytes: bytes,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((body) {
      setState(() {
        _result = MigrationReport.fromJson(body);
        _preview = null;
      });
      _load();
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _shareText(String filename, String text, String subject) async {
    final share = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(text)),
            name: filename,
            mimeType: 'text/csv',
          ),
        ],
        subject: subject,
      ),
    );
    if (!mounted) return;
    if (share.status == ShareResultStatus.unavailable) {
      showSnack(context, 'Sharing is not available on this device.');
    }
  }

  Future<void> _export() async {
    final entity = _entity;
    if (entity == null) return;
    setState(() => _busy = true);
    final result = await ref
        .read(migrationRepositoryProvider)
        .exportCsv(entity);
    if (!mounted) return;
    setState(() => _busy = false);
    final csv = result.valueOrNull;
    if (csv == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    await _shareText('leadtend-$entity-export.csv', csv, 'LeadTend export');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            title: 'Bring your business over',
            subtitle:
                'Import contacts, customers, products, inventory, '
                'accounting and invoices from CSV or Excel. Preview '
                'first — nothing is written until you confirm.',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: _loading
                  ? const SkeletonList(rows: 4, shrinkWrap: true)
                  : _loadError != null
                  ? WorkspaceUnavailable(
                      section: 'Business migration',
                      failure: asFailure(
                        _loadError!,
                        'Could not load migration options.',
                      ),
                      onRetry: () {
                        setState(() => _loading = true);
                        _load();
                      },
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _entityCard(context),
                        const SizedBox(height: 16),
                        _fileCard(context),
                        if (_preview != null) ...[
                          const SizedBox(height: 16),
                          _reportCard(
                            context,
                            _preview!,
                            title: 'Preview — nothing written yet',
                            action: FilledButton.icon(
                              onPressed: _busy || _preview!.applicableRows == 0
                                  ? null
                                  : _commit,
                              icon: const Icon(Icons.upload_file_outlined),
                              label: Text(
                                _preview!.applicableRows == 0
                                    ? 'Nothing to import'
                                    : 'Import ${_preview!.applicableRows} rows',
                              ),
                            ),
                          ),
                        ],
                        if (_result != null) ...[
                          const SizedBox(height: 16),
                          _reportCard(
                            context,
                            _result!,
                            title: 'Import complete',
                            action: null,
                          ),
                        ],
                        const SizedBox(height: 16),
                        _jobsCard(context),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _entityCard(BuildContext context) {
    final selected = _selected;
    return SectionCard(
      title: '1. What are you bringing over?',
      subtitle:
          'Up to $_maxRows rows per file. Duplicates are detected '
          'before anything is written.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entity in _entities)
                ChoiceChip(
                  label: Text('${entity.label} (${entity.currentRows})'),
                  selected: entity.entity == _entity,
                  onSelected: (_) => setState(() {
                    _entity = entity.entity;
                    _preview = null;
                    _result = null;
                  }),
                ),
            ],
          ),
          if (selected != null) ...[
            const SizedBox(height: 12),
            Text(
              'Columns: ${selected.columns.join(', ')}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Required: ${selected.requiredColumns.join(', ')} · '
              'Duplicates matched by ${selected.dedup}. '
              'Money columns are integer minor units '
              '(1250 = 12.50).',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _shareText(
                          'leadtend-${selected.entity}-template.csv',
                          selected.templateCsv,
                          'LeadTend import template',
                        ),
                  icon: const Icon(Icons.description_outlined),
                  label: const Text('Get template'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _export,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Export current data'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _fileCard(BuildContext context) {
    return SectionCard(
      title: '2. Choose your file',
      subtitle:
          'CSV or Excel (.xlsx), first sheet, header row required. '
          'Exports from other tools usually work as-is.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'skip',
                icon: Icon(Icons.skip_next_outlined),
                label: Text('Skip duplicates'),
              ),
              ButtonSegment(
                value: 'update',
                icon: Icon(Icons.sync_outlined),
                label: Text('Update duplicates'),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (selection) {
              setState(() {
                _mode = selection.first;
                _preview = null;
              });
              if (_bytes != null) _runPreview();
            },
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _pickFile,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.folder_open_outlined),
            label: Text(
              _filename == null ? 'Choose CSV or Excel file' : _filename!,
            ),
          ),
          if (_filename != null && !_busy)
            TextButton.icon(
              onPressed: _runPreview,
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Preview again'),
            ),
        ],
      ),
    );
  }

  Widget _reportCard(
    BuildContext context,
    MigrationReport report, {
    required String title,
    required Widget? action,
  }) {
    final theme = Theme.of(context);
    final errorRows = report.rows.where((r) => r.action == 'error').toList();
    return SectionCard(
      title: title,
      subtitle:
          '${report.totalRows} rows · ${report.createRows} new · '
          '${report.updateRows} updated · ${report.skipRows} skipped · '
          '${report.errorRows} with errors',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (report.unknownColumns.isNotEmpty)
            Text(
              'Ignored columns: ${report.unknownColumns.join(', ')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (errorRows.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final row in errorRows.take(20))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 18,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Row ${row.row}: ${row.errors.join('; ')}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            if (errorRows.length > 20)
              Text(
                '…and ${errorRows.length - 20} more rows with errors. '
                'Fix them in your file and preview again — valid rows '
                'can import now.',
                style: theme.textTheme.bodySmall,
              ),
          ],
          if (report.rowsTruncated)
            Text(
              'Row list truncated; counts above are exact for the '
              'whole file.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (action != null) ...[const SizedBox(height: 12), action],
        ],
      ),
    );
  }

  Widget _jobsCard(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Import history',
      subtitle: 'Every committed import, from the server audit log.',
      child: _jobs.isEmpty
          ? Text(
              'No imports yet. Your first import will appear here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : Column(
              children: [
                for (final job in _jobs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_outlined),
                    title: Text(
                      '${job.str('entity') ?? ''} · '
                      '${job.str('filename') ?? job.str('format') ?? ''}',
                    ),
                    subtitle: Text(
                      '${job.integer('created_rows') ?? 0} created · '
                      '${job.integer('updated_rows') ?? 0} updated · '
                      '${job.integer('skipped_rows') ?? 0} skipped · '
                      '${job.integer('failed_rows') ?? 0} failed',
                    ),
                    trailing: Text(
                      job.date('created_at') == null
                          ? ''
                          : '${job.date('created_at')!.year}-'
                                '${job.date('created_at')!.month.toString().padLeft(2, '0')}-'
                                '${job.date('created_at')!.day.toString().padLeft(2, '0')}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
    );
  }
}
