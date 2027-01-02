import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/usecases/pipeline_usecases.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/controllers/pipeline_controller.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/widgets/picker_loader.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/widgets/pipeline_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff sales pipeline: opportunities + pipeline stages from the real
/// API. Segments render (and fetch) only with their view permission;
/// write actions only with their write permission.
class PipelinePage extends ConsumerStatefulWidget {
  const PipelinePage({super.key});

  @override
  ConsumerState<PipelinePage> createState() => _PipelinePageState();
}

class _PipelinePageState extends ConsumerState<PipelinePage> {
  int? _segment;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final canOpportunities = caps.has(Perm.opportunitiesView);
    final canStages = caps.has(Perm.pipelineStagesView);
    if (!canOpportunities && !canStages) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include opportunities or pipeline '
            'stages. Ask a workspace admin if you need pipeline access.',
      );
    }
    final segment = _segment ?? (canOpportunities ? 0 : 1);
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 0.0;
    // Virtualized slivers (UI/UX + performance): opportunity and
    // stage tiles build lazily instead of all up front in a Column.
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageHeader(
                  title: 'Pipeline',
                  subtitle: 'Opportunities and stages in your workspace.',
                  actions: [
                    if (segment == 0 && caps.has(Perm.opportunitiesCreate))
                      FilledButton.icon(
                        onPressed: () => _createOpportunity(caps),
                        icon: const Icon(Icons.add),
                        label: const Text('New opportunity'),
                      ),
                    if (segment == 1 && caps.has(Perm.pipelineStagesManage))
                      FilledButton.icon(
                        onPressed: _createStage,
                        icon: const Icon(Icons.add),
                        label: const Text('New stage'),
                      ),
                  ],
                ),
                if (canOpportunities && canStages)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(
                          value: 0,
                          icon: Icon(Icons.handshake_outlined),
                          label: Text('Opportunities'),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: Icon(Icons.view_column_outlined),
                          label: Text('Stages'),
                        ),
                      ],
                      selected: {segment},
                      onSelectionChanged: (s) =>
                          setState(() => _segment = s.first),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
          sliver: segment == 0 && canOpportunities
              ? _OpportunitiesTab(canStages: canStages)
              : _StagesTab(canManage: caps.has(Perm.pipelineStagesManage)),
        ),
      ],
    );
  }

  Future<void> _createOpportunity(Capabilities caps) async {
    final pickers = await loadOpportunityPickers(ref, caps);
    if (!mounted) return;
    final created = await showOpportunityForm(
      context,
      stages: pickers.stages,
      accounts: pickers.accounts,
      leads: pickers.leads,
      onSubmit: (draft) async {
        final result = await ref
            .read(pipelineRepositoryProvider)
            .createOpportunity(draft);
        return result.failureOrNull;
      },
    );
    if (created && mounted) {
      ref.invalidate(opportunitiesProvider);
      showSnack(context, 'Opportunity created.');
    }
  }

  Future<void> _createStage() async {
    final created = await showStageForm(
      context,
      onSubmit: (draft) async {
        final result = await ref
            .read(pipelineRepositoryProvider)
            .createStage(draft);
        return result.failureOrNull;
      },
    );
    if (created && mounted) {
      ref.invalidate(pipelineStagesProvider);
      showSnack(context, 'Stage created.');
    }
  }
}

class _OpportunitiesTab extends ConsumerStatefulWidget {
  const _OpportunitiesTab({required this.canStages});
  final bool canStages;

  @override
  ConsumerState<_OpportunitiesTab> createState() => _OpportunitiesTabState();
}

class _OpportunitiesTabState extends ConsumerState<_OpportunitiesTab> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    // Debounced: typing must not fire a network request per keystroke.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        ref.read(opportunityFilterProvider.notifier).setSearch(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(opportunitiesProvider);
    final status = ref.watch(opportunityFilterProvider).$2;
    // Stage names resolve only when the session may view stages.
    final stages = widget.canStages
        ? ref.watch(pipelineStagesProvider).value ?? const <PipelineStage>[]
        : const <PipelineStage>[];
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: SearchField(
              hint: 'Search opportunities…',
              onChanged: _onSearch,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                ChoiceChip(
                  label: const Text('All statuses'),
                  selected: status == null,
                  onSelected: (_) => ref
                      .read(opportunityFilterProvider.notifier)
                      .setStatus(null),
                ),
                for (final value in opportunityStatuses)
                  ChoiceChip(
                    label: Text(Fmt.humanize(value)),
                    selected: status == value,
                    onSelected: (_) => ref
                        .read(opportunityFilterProvider.notifier)
                        .setStatus(value),
                  ),
              ],
            ),
          ),
        ),
        async.when(
          loading: () => const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: LoadingState(label: 'Loading opportunities…'),
            ),
          ),
          error: (error, _) => SliverToBoxAdapter(
            child: ErrorState(
              failure: pipelineFailure(error),
              onRetry: () => ref.invalidate(opportunitiesProvider),
            ),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.handshake_outlined,
                  title: 'No opportunities',
                  message:
                      'No opportunities match. Opportunities you create '
                      'will appear here.',
                ),
              );
            }
            return SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        page.items.length < page.total
                            ? 'Showing ${page.items.length} of ${page.total}'
                            : '${page.total} total',
                      ),
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: page.items.length,
                  itemBuilder: (context, index) {
                    final opportunity = page.items[index];
                    // A plain row, not a ListTile: ListTile caps its
                    // trailing slot at the tile height, so the
                    // status + amount column overflowed at large
                    // text sizes. This row grows with its content.
                    final theme = Theme.of(context);
                    return InkWell(
                      onTap: () => context.go(
                        '/crm/pipeline/opportunities/${opportunity.id}',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              child: Text(Fmt.initials(opportunity.name)),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    opportunity.name,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    opportunitySubtitle(
                                      opportunity,
                                      stageNameOf(stages, opportunity.stageId),
                                    ),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(Fmt.humanize(opportunity.status)),
                                if (opportunity.amountUsd != null)
                                  Text(Fmt.moneyUsd(opportunity.amountUsd)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _StagesTab extends ConsumerWidget {
  const _StagesTab({required this.canManage});
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pipelineStagesProvider);
    return async.when(
      loading: () => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: LoadingState(label: 'Loading stages…'),
        ),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: ErrorState(
          failure: pipelineFailure(error),
          onRetry: () => ref.invalidate(pipelineStagesProvider),
        ),
      ),
      data: (stages) {
        if (stages.isEmpty) {
          return const SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.view_column_outlined,
              title: 'No pipeline stages',
              message:
                  'No stages exist yet. Create the first stage to start '
                  'tracking opportunities.',
            ),
          );
        }
        return SliverList.builder(
          itemCount: stages.length,
          itemBuilder: (context, i) => ListTile(
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text(stages[i].name),
            subtitle: Text(
              [
                'Position ${stages[i].position}',
                if (stages[i].isWon) 'Won stage',
                if (stages[i].isLost) 'Lost stage',
              ].join(' · '),
            ),
            trailing: canManage
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Move stage up',
                        icon: const Icon(Icons.arrow_upward),
                        onPressed: i == 0
                            ? null
                            : () => _reorder(context, ref, stages, i, i - 1),
                      ),
                      IconButton(
                        tooltip: 'Move stage down',
                        icon: const Icon(Icons.arrow_downward),
                        onPressed: i == stages.length - 1
                            ? null
                            : () => _reorder(context, ref, stages, i, i + 1),
                      ),
                      IconButton(
                        tooltip: 'Edit stage',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _edit(context, ref, stages[i]),
                      ),
                      IconButton(
                        tooltip: 'Delete stage',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(context, ref, stages[i]),
                      ),
                    ],
                  )
                : null,
            onTap: () => _showStageDetail(context, ref, stages[i]),
          ),
        );
      },
    );
  }

  Future<void> _showStageDetail(
    BuildContext context,
    WidgetRef ref,
    PipelineStage stage,
  ) async {
    final result = await ref.read(pipelineRepositoryProvider).stage(stage.id);
    if (!context.mounted) return;
    result.fold(
      (fresh) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(fresh.name),
          // DetailRows measures its width with a LayoutBuilder,
          // which cannot answer the dialog's intrinsic-width
          // query; give it a bounded, scrollable content box
          // like the other detail dialogs.
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: DetailRows(
                rows: [
                  ('Position', '${fresh.position}'),
                  ('Won stage', fresh.isWon ? 'Yes' : 'No'),
                  ('Lost stage', fresh.isLost ? 'Yes' : 'No'),
                  ('Created', Fmt.date(fresh.createdAt)),
                  ('Updated', Fmt.date(fresh.updatedAt)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
      (failure) => showSnack(context, failure.message),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    PipelineStage stage,
  ) async {
    final saved = await showStageForm(
      context,
      existing: stage,
      onSubmit: (draft) async {
        final result = await ref
            .read(pipelineRepositoryProvider)
            .updateStage(stage.id, draft);
        return result.failureOrNull;
      },
    );
    if (saved && context.mounted) {
      ref.invalidate(pipelineStagesProvider);
      showSnack(context, 'Stage saved.');
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    PipelineStage stage,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete stage?',
      message:
          'Delete "${stage.name}"? The server refuses while '
          'opportunities or history reference it.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(pipelineRepositoryProvider)
        .deleteStage(stage.id);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(pipelineStagesProvider);
      showSnack(context, 'Stage deleted.');
    }, (failure) => showSnack(context, failure.message));
  }

  /// Positions are unique server-side, so a swap goes through a
  /// temporary free position; any failure is shown verbatim and the
  /// list refreshes to the server's real order.
  Future<void> _reorder(
    BuildContext context,
    WidgetRef ref,
    List<PipelineStage> stages,
    int from,
    int to,
  ) async {
    final repo = ref.read(pipelineRepositoryProvider);
    final a = stages[from];
    final b = stages[to];
    final temp =
        stages.map((s) => s.position).reduce((x, y) => x > y ? x : y) + 1000;
    StageDraft draftOf(PipelineStage s, int position) => StageDraft(
      name: s.name,
      position: position,
      isWon: s.isWon,
      isLost: s.isLost,
    );
    var result = await repo.updateStage(a.id, draftOf(a, temp));
    if (result.failureOrNull == null) {
      result = await repo.updateStage(b.id, draftOf(b, a.position));
    }
    if (result.failureOrNull == null) {
      result = await repo.updateStage(a.id, draftOf(a, b.position));
    }
    if (!context.mounted) return;
    ref.invalidate(pipelineStagesProvider);
    final failure = result.failureOrNull;
    showSnack(context, failure?.message ?? 'Stage order saved.');
  }
}
