import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/usecases/operations_usecases.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Workspace trash (`GET /api/v1/trash`, trash.view): soft-deleted
/// leads, accounts, contacts and tasks, newest first. Restoring
/// needs the entity's own delete permission; without `trash.view`
/// this tab is not built and nothing is fetched.
class TrashTab extends ConsumerWidget {
  const TrashTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    if (!capabilities.has(Perm.trashView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No trash access',
        message: 'Viewing the trash requires the trash.view permission.',
      );
    }
    final trash = ref.watch(trashProvider);
    return trash.when(
      data: (state) => _TrashBody(state: state),
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () => ref.read(trashProvider.notifier).refresh(),
      ),
    );
  }
}

class _TrashBody extends ConsumerWidget {
  const _TrashBody({required this.state});
  final TrashState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    final windowDays = state.restoreWindowDays;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  windowDays == null
                      ? '${state.total} deleted record(s). Restore '
                            'before each item\'s deadline.'
                      : '${state.total} deleted record(s). The server '
                            'allows restoring for $windowDays day(s) '
                            'after deletion.',
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: state.entityType == null,
                      onSelected: (_) =>
                          ref.read(trashProvider.notifier).setEntityType(null),
                    ),
                    for (final type in TrashEntityType.known)
                      ChoiceChip(
                        label: Text('${TrashEntityType.label(type)}s'),
                        selected: state.entityType == type,
                        onSelected: (_) => ref
                            .read(trashProvider.notifier)
                            .setEntityType(type),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: state.items.isEmpty
              ? const EmptyState(
                  icon: Icons.delete_outline,
                  title: 'Trash is empty',
                  message: 'Deleted records will appear here.',
                )
              : RefreshIndicator(
                  onRefresh: () => ref.read(trashProvider.notifier).refresh(),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                    itemCount: state.items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == state.items.length) {
                        return _LoadMoreFooter(state: state);
                      }
                      final item = state.items[index];
                      final restorePerm = restorePermissionFor(item.entityType);
                      final canRestore =
                          restorePerm != null &&
                          capabilities.has(restorePerm) &&
                          !item.restoreExpired;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: PageBody(
                          child: Card(
                            child: ListTile(
                              leading: Icon(_iconFor(item.entityType)),
                              title: Text(item.label),
                              subtitle: Text(_subtitleFor(item)),
                              trailing: canRestore
                                  ? TextButton.icon(
                                      onPressed: () =>
                                          _restore(context, ref, item),
                                      icon: const Icon(
                                        Icons.restore_from_trash_outlined,
                                      ),
                                      label: const Text('Restore'),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  String _subtitleFor(TrashItem item) {
    final parts = <String>[
      TrashEntityType.label(item.entityType),
      if (item.deletedAt != null) 'Deleted ${Fmt.dateTime(item.deletedAt)}',
      if (item.restoreExpired)
        'Restore window expired'
      else if (item.restoreUntil != null)
        'Restore until ${Fmt.dateTime(item.restoreUntil)}',
    ];
    return parts.join(' · ');
  }

  IconData _iconFor(String entityType) => switch (entityType) {
    TrashEntityType.lead => Icons.person_outline,
    TrashEntityType.account => Icons.business_outlined,
    TrashEntityType.contact => Icons.contact_page_outlined,
    TrashEntityType.task => Icons.task_alt_outlined,
    _ => Icons.delete_outline,
  };

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    TrashItem item,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Restore ${TrashEntityType.label(item.entityType).toLowerCase()}?',
      message: '"${item.label}" will be restored from the trash.',
      confirmLabel: 'Restore',
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(operationsRepositoryProvider)
        .restoreTrashItem(item);
    if (!context.mounted) return;
    result.fold((_) {
      showSnack(context, '"${item.label}" restored.');
      ref.read(trashProvider.notifier).removeRestored(item);
      if (item.entityType == TrashEntityType.task) {
        ref.invalidate(tasksProvider);
      }
    }, (failure) => showSnack(context, failure.message));
  }
}

class _LoadMoreFooter extends ConsumerWidget {
  const _LoadMoreFooter({required this.state});
  final TrashState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.loadMoreFailure != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: PageBody(
          child: Column(
            children: [
              Text(state.loadMoreFailure!.message),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => ref.read(trashProvider.notifier).loadMore(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (!state.hasMore) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: state.loadingMore
            ? const CircularProgressIndicator()
            : OutlinedButton.icon(
                onPressed: () => ref.read(trashProvider.notifier).loadMore(),
                icon: const Icon(Icons.expand_more_outlined),
                label: Text(
                  'Load more (${state.items.length} of ${state.total})',
                ),
              ),
      ),
    );
  }
}
