import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/domain/usecases/operations_usecases.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';

/// Staff operations hub. Every module renders only with its permission and
/// calls the real backend; nothing here is a placeholder screen.
class OperationsPage extends ConsumerWidget {
  const OperationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    final tabs = <(String, Widget)>[
      if (capabilities.has(Perm.approvalsView))
        ('Approvals', const _ApprovalsTab()),
      if (capabilities.has(Perm.tasksView)) ('Tasks', const _TasksTab()),
      if (capabilities.has(Perm.bookingsView))
        ('Bookings', const _AdminBookingsTab()),
      if (capabilities.has(Perm.paymentsView))
        ('Invoices', const _AdminInvoicesTab()),
      if (capabilities.has(Perm.teamView)) ('Team', const _TeamTab()),
      if (capabilities.has(Perm.pricingView)) ('Pricing', const _PricingTab()),
      if (capabilities.has(Perm.aiEngineView))
        ('AI engine', const _AiEngineTab()),
      if (capabilities.has(Perm.auditLogsView)) ('Audit', const _AuditTab()),
    ];
    if (tabs.isEmpty) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No operations access',
        message: 'Your role does not include operations modules.',
      );
    }
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: [
          const PageHeader(
            title: 'Operations',
            subtitle: 'Approvals, tasks and workspace administration',
          ),
          TabBar(
            isScrollable: true,
            tabs: [for (final tab in tabs) Tab(text: tab.$1)],
          ),
          Expanded(
            child: TabBarView(
              children: [for (final tab in tabs) tab.$2],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovalsTab extends ConsumerWidget {
  const _ApprovalsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(approvalQueueProvider);
    final canDecide = ref.watch(capabilitiesProvider).has(Perm.approvalsDecide);
    return queue.when(
      data: (page) {
        if (page.items.isEmpty) {
          return const EmptyState(
            icon: Icons.rate_review_outlined,
            title: 'Approval queue is empty',
            message: 'Drafts awaiting review will appear here. '
                'Approving never sends anything by itself.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(approvalQueueProvider),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            itemCount: page.items.length,
            itemBuilder: (context, index) {
              final item = page.items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PageBody(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.businessName,
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              StatusChip(status: item.kind),
                            ],
                          ),
                          if (item.excerpt != null) ...[
                            const SizedBox(height: 8),
                            Text(item.excerpt!, maxLines: 4),
                          ],
                          const SizedBox(height: 8),
                          Text(Fmt.dateTime(item.createdAt)),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            children: [
                              if (item.leadId != null)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      context.push('/crm/leads/${item.leadId}'),
                                  icon: const Icon(Icons.person_outline),
                                  label: const Text('View lead'),
                                ),
                              if (canDecide) ...[
                                FilledButton.icon(
                                  onPressed: () => _decide(
                                    context,
                                    ref,
                                    item.kind,
                                    item.id,
                                    true,
                                  ),
                                  icon: const Icon(Icons.check),
                                  label: const Text('Approve'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _decide(
                                    context,
                                    ref,
                                    item.kind,
                                    item.id,
                                    false,
                                  ),
                                  icon: const Icon(Icons.close),
                                  label: const Text('Reject'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () => ref.invalidate(approvalQueueProvider),
      ),
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    String kind,
    String id,
    bool approve,
  ) async {
    final repository = ref.read(operationsRepositoryProvider);
    final result = approve
        ? await repository.approve(kind, id)
        : await repository.reject(kind, id);
    if (!context.mounted) return;
    result.fold(
      (_) {
        showSnack(context, approve ? 'Approved.' : 'Rejected.');
        ref.invalidate(approvalQueueProvider);
      },
      (failure) => showSnack(context, failure.message),
    );
  }
}

class _TasksTab extends ConsumerWidget {
  const _TasksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);
    final capabilities = ref.watch(capabilitiesProvider);
    return Column(
      children: [
        if (capabilities.has(Perm.tasksCreate))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: PageBody(
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => _createTask(context, ref),
                  icon: const Icon(Icons.add_task_outlined),
                  label: const Text('New task'),
                ),
              ),
            ),
          ),
        Expanded(
          child: tasks.when(
            data: (page) {
              final open = sortedOpenTasks(page.items);
              if (open.isEmpty) {
                return const EmptyState(
                  icon: Icons.task_alt_outlined,
                  title: 'No open tasks',
                  message: 'Follow-ups will appear here.',
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(tasksProvider),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  itemCount: open.length,
                  itemBuilder: (context, index) {
                    final task = open[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PageBody(
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              task.isOverdue
                                  ? Icons.warning_amber_outlined
                                  : Icons.schedule_outlined,
                              color: task.isOverdue
                                  ? Theme.of(context).colorScheme.error
                                  : null,
                            ),
                            title: Text(task.title),
                            subtitle: Text(
                              'Due ${Fmt.dateTime(task.dueAt)}'
                              '${task.notes == null ? '' : ' · ${task.notes}'}',
                            ),
                            trailing: capabilities.has(Perm.tasksComplete)
                                ? IconButton(
                                    tooltip: 'Complete task',
                                    icon: const Icon(
                                      Icons.check_circle_outline,
                                    ),
                                    onPressed: () async {
                                      final result = await ref
                                          .read(operationsRepositoryProvider)
                                          .completeTask(task.id);
                                      if (!context.mounted) return;
                                      result.fold(
                                        (_) {
                                          showSnack(
                                            context,
                                            'Task completed.',
                                          );
                                          ref.invalidate(tasksProvider);
                                        },
                                        (failure) =>
                                            showSnack(context, failure.message),
                                      );
                                    },
                                  )
                                : null,
                            onTap: task.leadId == null
                                ? null
                                : () =>
                                    context.push('/crm/leads/${task.leadId}'),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
            loading: () => const SkeletonList(),
            error: (error, _) => ErrorState(
              failure:
                  error is Failure ? error : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(tasksProvider),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _createTask(BuildContext context, WidgetRef ref) async {
    final title = TextEditingController();
    final notes = TextEditingController();
    var due = DateTime.now().add(const Duration(days: 1));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('New task'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notes,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text('Due ${Fmt.dateTime(due)}'),
                trailing: TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: due,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(
                        const Duration(days: 365),
                      ),
                    );
                    if (picked != null) {
                      setDialogState(
                        () => due = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          9,
                        ),
                      );
                    }
                  },
                  child: const Text('Change'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || title.text.trim().isEmpty || !context.mounted) {
      title.dispose();
      notes.dispose();
      return;
    }
    final result = await ref.read(operationsRepositoryProvider).createTask(
          title: title.text,
          dueAt: due,
          notes: notes.text,
        );
    title.dispose();
    notes.dispose();
    if (!context.mounted) return;
    result.fold(
      (_) {
        showSnack(context, 'Task created.');
        ref.invalidate(tasksProvider);
      },
      (failure) => showSnack(context, failure.message),
    );
  }
}

class _AdminBookingsTab extends ConsumerWidget {
  const _AdminBookingsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(adminBookingsProvider);
    return bookings.when(
      data: (page) => page.items.isEmpty
          ? const EmptyState(
              icon: Icons.event_outlined,
              title: 'No bookings',
              message: 'Customer bookings will appear here.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              itemCount: page.items.length,
              itemBuilder: (context, index) {
                final booking = page.items[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PageBody(
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.event_outlined),
                        title: Text(
                          booking.name ?? booking.service ?? 'Booking',
                        ),
                        subtitle: Text(
                          '${Fmt.dateTime(booking.slotStart)}'
                          '${booking.company == null ? '' : ' · ${booking.company}'}',
                        ),
                        trailing: StatusChip(status: booking.status),
                      ),
                    ),
                  ),
                );
              },
            ),
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () => ref.invalidate(adminBookingsProvider),
      ),
    );
  }
}

class _AdminInvoicesTab extends ConsumerWidget {
  const _AdminInvoicesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoices = ref.watch(adminInvoicesProvider);
    return invoices.when(
      data: (page) => _RecordCards(
        records: page.items,
        emptyTitle: 'No invoices',
        titleOf: (r) => 'Invoice ${r.fields.str('number') ?? ''} · '
            '${r.fields.str('customer_name') ?? ''}',
        subtitleOf: (r) =>
            '${Fmt.moneyMinor(r.fields.integer('total_minor'), currency: r.fields.str('currency'))}'
            ' · ${Fmt.date(r.createdAt)}',
      ),
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () => ref.invalidate(adminInvoicesProvider),
      ),
    );
  }
}

class _TeamTab extends ConsumerWidget {
  const _TeamTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamProvider);
    return team.when(
      data: (members) => members.isEmpty
          ? const EmptyState(
              icon: Icons.group_outlined,
              title: 'No team members',
              message: 'Workspace members will appear here.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              itemCount: members.length,
              itemBuilder: (context, index) {
                final member = members[index];
                final user = member.fields.nested('user');
                final name = user.str('display_name') ??
                    member.fields.str('display_name') ??
                    member.fields.str('email') ??
                    'Member';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PageBody(
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(child: Text(Fmt.initials(name))),
                        title: Text(name),
                        subtitle: Text(
                          user.str('email') ?? member.fields.str('email') ?? '',
                        ),
                        trailing: StatusChip(
                          status: member.fields.str('role_name') ??
                              member.fields.str('role_key') ??
                              member.fields.str('role'),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () => ref.invalidate(teamProvider),
      ),
    );
  }
}

class _PricingTab extends ConsumerWidget {
  const _PricingTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pricing = ref.watch(pricingAdminProvider);
    return pricing.when(
      data: (page) => _RecordCards(
        records: page.items,
        emptyTitle: 'No service prices',
        titleOf: (r) =>
            r.fields.str('service_name') ??
            r.fields.str('service_code') ??
            'Service',
        subtitleOf: (r) =>
            '${r.fields.str('price_label') ?? Fmt.moneyUsd(r.fields.integer('effective_price_usd'))}'
            ' · ${Fmt.humanize(r.fields.str('billing_period'))}'
            '${r.fields.boolean('is_active') == true ? ' · Active' : ' · Inactive'}',
      ),
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () => ref.invalidate(pricingAdminProvider),
      ),
    );
  }
}

class _AiEngineTab extends ConsumerWidget {
  const _AiEngineTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(aiEngineStatusProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        PageBody(
          child: SectionCard(
            title: 'AI engine status',
            subtitle: 'Server-side engine health (read-only in app)',
            child: status.when(
              data: (data) => DetailRows(
                rows: [
                  (
                    'Scheduler enabled',
                    data.boolean('enabled') == true ? 'Yes' : 'No',
                  ),
                  ('Batch size', '${data.integer('batch_size') ?? '—'}'),
                  (
                    'Interval (minutes)',
                    '${data.integer('interval_minutes') ?? '—'}',
                  ),
                  (
                    'Leads assessed',
                    Fmt.compact(data.integer('leads_assessed')),
                  ),
                  (
                    'Pending assessment',
                    Fmt.compact(data.integer('leads_pending_assessment')),
                  ),
                  (
                    'Daily token cap',
                    Fmt.compact(data.integer('daily_token_cap')),
                  ),
                ],
              ),
              loading: () => const LoadingState(),
              error: (error, _) => ErrorState(
                failure:
                    error is Failure ? error : UnknownFailure(error.toString()),
                onRetry: () => ref.invalidate(aiEngineStatusProvider),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AuditTab extends ConsumerWidget {
  const _AuditTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(auditLogsProvider);
    return logs.when(
      data: (page) => _RecordCards(
        records: page.items,
        emptyTitle: 'No audit events',
        titleOf: (r) => Fmt.humanize(
          r.fields.str('action') ?? r.fields.str('event') ?? 'Event',
        ),
        subtitleOf: (r) => '${Fmt.humanize(r.fields.str('entity'))} · '
            '${Fmt.dateTime(r.createdAt)}',
      ),
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () => ref.invalidate(auditLogsProvider),
      ),
    );
  }
}

class _RecordCards extends StatelessWidget {
  const _RecordCards({
    required this.records,
    required this.emptyTitle,
    required this.titleOf,
    required this.subtitleOf,
  });
  final List<JsonRecord> records;
  final String emptyTitle;
  final String Function(JsonRecord) titleOf;
  final String Function(JsonRecord) subtitleOf;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return EmptyState(
        icon: Icons.inbox_outlined,
        title: emptyTitle,
        message: 'Nothing here yet.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      itemCount: records.length,
      itemBuilder: (context, index) {
        final record = records[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PageBody(
            child: Card(
              child: ListTile(
                title: Text(titleOf(record)),
                subtitle: Text(subtitleOf(record)),
                trailing: record.status == null
                    ? null
                    : StatusChip(status: record.status),
              ),
            ),
          ),
        );
      },
    );
  }
}
