import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/accessible_date_picker.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/usecases/operations_usecases.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Fresh task detail (`GET /api/v1/tasks/{id}`, tasks.view).
/// Editing needs `tasks.update`; moving to trash needs
/// `tasks.delete`. A view-only session sees the record and no
/// mutation controls, and without `tasks.view` nothing is fetched.
class TaskDetailPage extends ConsumerWidget {
  const TaskDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    if (!capabilities.has(Perm.tasksView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message: 'Viewing tasks requires the tasks.view permission.',
      );
    }
    final task = ref.watch(taskDetailProvider(id));
    return task.when(
      data: (data) => _TaskDetailBody(task: data),
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () => ref.invalidate(taskDetailProvider(id)),
      ),
    );
  }
}

class _TaskDetailBody extends ConsumerWidget {
  const _TaskDetailBody({required this.task});
  final CrmTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canEdit = capabilities.has(Perm.tasksUpdate);
    final canDelete = capabilities.has(Perm.tasksDelete);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(taskDetailProvider(task.id)),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeader(
                  title: task.title,
                  subtitle: task.isOpen
                      ? (task.isOverdue ? 'Open · overdue' : 'Open')
                      : 'Completed ${Fmt.dateTime(task.completedAt)}',
                ),
                SectionCard(
                  title: 'Task details',
                  child: DetailRows(
                    rows: [
                      ('Due', Fmt.dateTime(task.dueAt)),
                      ('Notes', task.notes),
                      ('Lead', task.leadId),
                      ('Assignee', task.assigneeUserId),
                      ('Created', Fmt.dateTime(task.createdAt)),
                      ('Updated', Fmt.dateTime(task.updatedAt)),
                      (
                        'Version',
                        task.version == null ? null : '${task.version}',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    if (canEdit)
                      FilledButton.icon(
                        onPressed: () => _edit(context, ref),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit task'),
                      ),
                    if (task.leadId != null && capabilities.has(Perm.leadsView))
                      OutlinedButton.icon(
                        onPressed: () =>
                            context.push('/crm/leads/${task.leadId}'),
                        icon: const Icon(Icons.person_search_outlined),
                        label: const Text('Open lead'),
                      ),
                    if (canDelete)
                      OutlinedButton.icon(
                        onPressed: () => _moveToTrash(context, ref),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Move to trash'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final body = await showDialog<JsonMap>(
      context: context,
      builder: (context) => _EditTaskDialog(task: task),
    );
    if (body == null || !context.mounted) return;
    final result = await ref
        .read(operationsRepositoryProvider)
        .updateTask(task.id, body);
    if (!context.mounted) return;
    result.fold((_) {
      showSnack(context, 'Task updated.');
      ref.invalidate(taskDetailProvider(task.id));
      ref.invalidate(tasksProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _moveToTrash(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Move task to trash?',
      message:
          '"${task.title}" will move to the trash. It can be '
          'restored from the Trash tab until the restore deadline '
          'the server reports.',
      confirmLabel: 'Move to trash',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(operationsRepositoryProvider)
        .deleteTask(task.id);
    if (!context.mounted) return;
    result.fold((trashItem) {
      final until = trashItem.restoreUntil;
      showSnack(
        context,
        until == null
            ? 'Task moved to trash.'
            : 'Task moved to trash. Restore until '
                  '${Fmt.dateTime(until)}.',
      );
      ref.invalidate(tasksProvider);
      ref.invalidate(trashProvider);
      ref.invalidate(taskDetailProvider(task.id));
      // Pushed from the list: pop back. Deep-linked as the
      // initial route there is nothing to pop, and staying
      // would show a record that no longer exists.
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/crm/operations');
      }
    }, (failure) => showSnack(context, failure.message));
  }
}

/// Edit form for title/notes/due/completed. Assignee and lead
/// reassignment are intentionally not offered. Only changed
/// fields are sent (see `buildTaskPatch`).
class _EditTaskDialog extends StatefulWidget {
  const _EditTaskDialog({required this.task});
  final CrmTask task;

  @override
  State<_EditTaskDialog> createState() => _EditTaskDialogState();
}

class _EditTaskDialogState extends State<_EditTaskDialog> {
  late final _title = TextEditingController(text: widget.task.title);
  late final _notes = TextEditingController(text: widget.task.notes ?? '');
  late DateTime? _due = widget.task.dueAt;
  late bool _completed = !widget.task.isOpen;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final initial = _due ?? now.add(const Duration(days: 1));
    final picked = await showAccessibleDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (picked == null || !mounted) return;
    setState(
      () => _due = DateTime(
        picked.year,
        picked.month,
        picked.day,
        initial.hour,
        initial.minute,
      ),
    );
  }

  void _save() {
    final patch = buildTaskPatch(
      original: widget.task,
      title: _title.text,
      notes: _notes.text,
      dueAt: _due,
      completed: _completed,
    );
    if (patch.error != null) {
      setState(() => _error = patch.error);
      return;
    }
    Navigator.of(context).pop(patch.body);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit task'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: Text('Due ${Fmt.dateTime(_due)}'),
              trailing: TextButton(
                onPressed: _pickDue,
                child: const Text('Change'),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Completed'),
              subtitle: Text(
                _completed
                    ? 'Saving completes this task.'
                    : 'Saving keeps or reopens this task.',
              ),
              value: _completed,
              onChanged: (value) => setState(() => _completed = value),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
