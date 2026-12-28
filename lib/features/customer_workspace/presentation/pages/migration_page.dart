import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/features/customer_workspace/domain/migration.dart';
import 'package:material_ui/material_ui.dart';

/// Business migration center: bring customers/suppliers, products
/// and accounting history from a previous system into LeadTend.
///
/// Honest scope today: templates, on-device CSV parsing, validation
/// and preview are real; the server import endpoint does not exist
/// yet (issue #75), so nothing here claims rows were imported. The
/// validated file can be handed to the LeadTend team via support
/// chat, and the same preview will feed the import job when the
/// backend contract lands.
class MigrationPage extends StatefulWidget {
  const MigrationPage({super.key});

  @override
  State<MigrationPage> createState() => _MigrationPageState();
}

class _MigrationPageState extends State<MigrationPage> {
  MigrationTemplate _template = migrationTemplates.first;
  final _csvController = TextEditingController();
  MigrationPreview? _preview;
  String? _fileName;

  @override
  void dispose() {
    _csvController.dispose();
    super.dispose();
  }

  void _validate() {
    setState(() {
      _preview = validateMigrationCsv(_template, _csvController.text);
    });
  }

  Future<void> _pickFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    if (file == null || !mounted) return;
    final bytes = file.bytes;
    if (bytes == null) {
      showSnack(context, 'Could not read that file on this device.');
      return;
    }
    setState(() {
      _fileName = file.name;
      _csvController.text = utf8.decode(bytes, allowMalformed: true);
    });
    _validate();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _preview;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const PageHeader(
          title: 'Migrate your business',
          subtitle:
              'Bring customers, products and accounting history '
              'from your previous system',
        ),
        PageBody(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(
                  title: 'How migration works',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (icon, text) in const [
                        (
                          Icons.business_outlined,
                          '1. Complete your business profile so imported '
                              'data lands in the right workspace.',
                        ),
                        (
                          Icons.table_chart_outlined,
                          '2. Export a CSV from your previous system, or '
                              'start from a LeadTend template below.',
                        ),
                        (
                          Icons.fact_check_outlined,
                          '3. Validate it here — every problem row is '
                              'named by line before anything is imported.',
                        ),
                        (
                          Icons.cloud_upload_outlined,
                          '4. Server import is not live yet: send the '
                              'validated file to the LeadTend team via '
                              'support chat and we import it with you. '
                              'Nothing is uploaded from this page.',
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(icon, color: theme.colorScheme.primary),
                              const SizedBox(width: 12),
                              Expanded(child: Text(text)),
                            ],
                          ),
                        ),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () =>
                                context.push('/my-business/business'),
                            icon: const Icon(Icons.business_outlined),
                            label: const Text('Business profile'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push('/support/chat'),
                            icon: const Icon(Icons.support_agent_outlined),
                            label: const Text('Support chat'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: '1 · Choose what to migrate',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final template in migrationTemplates)
                            ChoiceChip(
                              label: Text(template.label),
                              selected: _template.key == template.key,
                              onSelected: (_) => setState(() {
                                _template = template;
                                _preview = null;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _template.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Columns: ${_template.columns.join(', ')}'
                        '\nRequired: ${_template.requiredColumns.join(', ')}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: _template.templateCsv),
                              );
                              if (context.mounted) {
                                showSnack(
                                  context,
                                  'Template copied — the example row is '
                                  'illustrative, replace it with real data.',
                                );
                              }
                            },
                            icon: const Icon(Icons.copy_outlined),
                            label: const Text('Copy CSV template'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => shareText(
                              _template.templateCsv,
                              subject:
                                  'LeadTend ${_template.label} '
                                  'migration template',
                            ),
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('Share template'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: '2 · Add your CSV',
                  subtitle: _fileName ?? 'Pick a file or paste CSV text',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _csvController,
                        maxLines: 8,
                        decoration: InputDecoration(
                          hintText:
                              '${_template.columns.join(',')}\n'
                              'Paste your exported rows here…',
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_preview != null) {
                            setState(() => _preview = null);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton.icon(
                            onPressed: _validate,
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('Validate & preview'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _pickFile,
                            icon: const Icon(Icons.upload_file_outlined),
                            label: const Text('Pick CSV file'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (preview != null) ...[
                  const SizedBox(height: 16),
                  SectionCard(
                    title: '3 · Preview',
                    subtitle: preview.isValid
                        ? '${preview.rows.length} valid '
                              '${_template.label.toLowerCase()} rows — '
                              'ready to hand to the LeadTend team'
                        : 'Fix the problems below, then validate again',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (preview.errors.isNotEmpty)
                          for (final error in preview.errors.take(20))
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
                                  Expanded(child: Text(error)),
                                ],
                              ),
                            ),
                        if (preview.errors.length > 20)
                          Text(
                            '…and ${preview.errors.length - 20} more '
                            'problems.',
                          ),
                        for (final warning in preview.warnings)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 18,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(warning)),
                              ],
                            ),
                          ),
                        if (preview.rows.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          for (final row in preview.rows.take(10))
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.table_rows_outlined),
                              title: Text(
                                row[_template.columns.first] ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                [
                                  for (final column in _template.columns.skip(
                                    1,
                                  ))
                                    if ((row[column] ?? '').isNotEmpty)
                                      '$column: ${row[column]}',
                                ].join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          if (preview.rows.length > 10)
                            Text(
                              '…and ${preview.rows.length - 10} more '
                              'rows in the file.',
                            ),
                        ],
                        if (preview.isValid) ...[
                          const SizedBox(height: 14),
                          const Card(
                            child: ListTile(
                              leading: Icon(Icons.cloud_off_outlined),
                              title: Text('Server import not live yet'),
                              subtitle: Text(
                                'Your file validated on this device only. '
                                'Send it to the LeadTend team via support '
                                'chat to complete the migration — we '
                                'will confirm every imported record.',
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => context.push('/support/chat'),
                            icon: const Icon(Icons.support_agent_outlined),
                            label: const Text('Continue in support chat'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
