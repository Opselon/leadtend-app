import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/usecases/enrichment_job_usecases.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/controllers/enrichment_jobs_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Full job detail exactly as the server returned it.
Future<void> showEnrichmentJobDetails(
  BuildContext context,
  EnrichmentJob job, {
  required bool canManage,
}) async {
  final patch = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(job.businessName ?? 'Enrichment job'),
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
                  StatusChip(status: job.status),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(Fmt.humanize(job.kind)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DetailRows(
                rows: [
                  ('Job ID', job.id),
                  ('Lead ID', job.leadId),
                  ('Business', job.businessName),
                  ('Kind', job.kind),
                  ('Status', job.status),
                  ('Priority', '${job.priority}'),
                  ('Attempts', '${job.attempts}'),
                  ('Last error', job.lastError),
                  ('Requested by', job.requestedBy),
                  ('Created', Fmt.dateTime(job.createdAt)),
                  ('Updated', Fmt.dateTime(job.updatedAt)),
                ],
              ),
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
            label: const Text('Update status'),
          ),
      ],
    ),
  );
  if (patch == true && context.mounted) {
    await showEnrichmentJobPatch(context, job);
  }
}

/// Queues a job for a lead. [canView] sessions go through the
/// list provider (which reloads page one); a manage-without-view
/// session calls the repository directly and fetches no list.
Future<void> showQueueEnrichmentJob(
  BuildContext context, {
  required bool canView,
}) => showDialog<void>(
  context: context,
  builder: (_) => _QueueJobDialog(canView: canView),
);

class _QueueJobDialog extends ConsumerStatefulWidget {
  const _QueueJobDialog({required this.canView});
  final bool canView;

  @override
  ConsumerState<_QueueJobDialog> createState() => _QueueJobDialogState();
}

class _QueueJobDialogState extends ConsumerState<_QueueJobDialog> {
  final _leadId = TextEditingController();
  final _priority = TextEditingController(text: '0');
  String _kind = enrichmentJobKinds.first;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _leadId.dispose();
    _priority.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final priority = int.tryParse(_priority.text.trim());
    final input = EnrichmentJobInput(
      leadId: _leadId.text.trim(),
      kind: _kind,
      priority: priority ?? 0,
    );
    final validation = priority == null
        ? 'priority must be a whole number between -100 and 100'
        : validateEnrichmentJobInput(input);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = widget.canView
        ? await ref.read(enrichmentJobsProvider.notifier).create(input)
        : await ref.read(enrichmentJobsRepositoryProvider).create(input);
    if (!mounted) return;
    if (ref.read(sessionProvider)?.workspace.id != workspaceId) {
      Navigator.of(context).pop();
      return;
    }
    result.fold(
      (_) => Navigator.of(context).pop(),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Queue enrichment job'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'One queued or running job of a kind may exist per '
                'lead; a second one is rejected by the server.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _leadId,
                decoration: const InputDecoration(
                  labelText: 'Lead ID (UUID)',
                  hintText: '00000000-0000-0000-0000-000000000000',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _kind,
                decoration: const InputDecoration(
                  labelText: 'Kind',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final kind in enrichmentJobKinds)
                    DropdownMenuItem(
                      value: kind,
                      child: Text(Fmt.humanize(kind)),
                    ),
                ],
                onChanged: (value) => setState(() => _kind = value ?? _kind),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _priority,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Priority (-100 to 100)',
                  helperText: 'Higher runs first; 0 is the default.',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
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
          icon: const Icon(Icons.add_outlined),
          label: Text(_saving ? 'Queuing…' : 'Queue job'),
        ),
      ],
    );
  }
}

/// Patches status and/or last_error. Only changed fields are sent
/// (server COALESCE); last_error can be set but not cleared.
Future<void> showEnrichmentJobPatch(BuildContext context, EnrichmentJob job) =>
    showDialog<void>(
      context: context,
      builder: (_) => _PatchJobDialog(job: job),
    );

class _PatchJobDialog extends ConsumerStatefulWidget {
  const _PatchJobDialog({required this.job});
  final EnrichmentJob job;

  @override
  ConsumerState<_PatchJobDialog> createState() => _PatchJobDialogState();
}

class _PatchJobDialogState extends ConsumerState<_PatchJobDialog> {
  late String _status = enrichmentJobStatuses.contains(widget.job.status)
      ? widget.job.status
      : enrichmentJobStatuses.first;
  late final _lastError = TextEditingController(
    text: widget.job.lastError ?? '',
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _lastError.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final patch = buildEnrichmentJobPatch(
      widget.job,
      status: _status,
      lastError: _lastError.text,
    );
    final validation = validateEnrichmentJobPatch(patch);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(enrichmentJobsProvider.notifier)
        .patch(widget.job.id, patch);
    if (!mounted) return;
    if (ref.read(sessionProvider)?.workspace.id != workspaceId) {
      Navigator.of(context).pop();
      return;
    }
    result.fold(
      (_) => Navigator.of(context).pop(),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Update enrichment job'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${Fmt.humanize(widget.job.kind)} · '
                '${widget.job.businessName ?? widget.job.leadId}',
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  helperText:
                      'Setting running increments the attempt '
                      'counter on the server.',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final status in enrichmentJobStatuses)
                    DropdownMenuItem(
                      value: status,
                      child: Text(Fmt.humanize(status)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _status = value ?? _status),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _lastError,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Last error (optional)',
                  helperText:
                      'Only a changed, non-empty value is sent; '
                      'the server cannot clear a stored error.',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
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
          label: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}
