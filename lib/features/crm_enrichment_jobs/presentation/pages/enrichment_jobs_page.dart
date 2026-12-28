import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/usecases/enrichment_job_usecases.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/controllers/enrichment_jobs_controller.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/widgets/enrichment_job_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff enrichment jobs (wave 31): the durable
/// enrichment/verification queue — all 3 backend operations.
/// Exact rbac_guard keys: `enrichment_jobs.view` (list),
/// `enrichment_jobs.manage` (queue/patch). A manage-without-view
/// session reaches this page but fetches no list (it would answer
/// 403); it can still queue a job. The status filter is
/// server-side with honest totals; search applies to loaded jobs
/// only. Staff data is never cached offline.
class EnrichmentJobsPage extends ConsumerStatefulWidget {
  const EnrichmentJobsPage({super.key});

  @override
  ConsumerState<EnrichmentJobsPage> createState() => _EnrichmentJobsPageState();
}

class _EnrichmentJobsPageState extends ConsumerState<EnrichmentJobsPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasEnrichmentJobsAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include enrichment jobs. Ask a '
            'workspace admin if you need access.',
      );
    }
    final canView = caps.has(Perm.enrichmentJobsView);
    final canManage = caps.has(Perm.enrichmentJobsManage);
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 0.0;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PageHeader(
                  title: 'Enrichment jobs',
                  subtitle:
                      'The enrichment and verification queue for '
                      'this workspace, highest priority first. '
                      'Workers drain the queue on the server.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: !canView
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const NoticeBanner(
                              message:
                                  'Your role can queue enrichment '
                                  'jobs but cannot view the queue, '
                                  'so there is nothing to browse '
                                  'here. Ask a workspace admin for '
                                  'enrichment_jobs.view.',
                            ),
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: FilledButton.icon(
                                onPressed: () => showQueueEnrichmentJob(
                                  context,
                                  canView: false,
                                ),
                                icon: const Icon(Icons.add_outlined),
                                label: const Text('Queue job'),
                              ),
                            ),
                          ],
                        )
                      : _JobList(
                          canManage: canManage,
                          search: _search,
                          onSearchChanged: () => setState(() {}),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _JobList extends ConsumerWidget {
  const _JobList({
    required this.canManage,
    required this.search,
    required this.onSearchChanged,
  });
  final bool canManage;
  final TextEditingController search;
  final VoidCallback onSearchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(enrichmentJobsProvider);
    if (state.loading && !state.loaded) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: LoadingState(label: 'Loading enrichment jobs…'),
      );
    }
    if (state.failure != null && !state.loaded) {
      return ErrorState(
        failure: state.failure!,
        onRetry: () => ref.read(enrichmentJobsProvider.notifier).load(),
      );
    }
    final visible = filterEnrichmentJobs(state.jobs, query: search.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canManage) ...[
          const NoticeBanner(
            message:
                'You can view enrichment jobs but cannot queue '
                'or update them. Ask a workspace admin for '
                'enrichment_jobs.manage if you need to change '
                'them.',
          ),
          const SizedBox(height: 16),
        ],
        if (state.failure != null) ...[
          NoticeBanner(message: state.failure!.message, isError: true),
          const SizedBox(height: 16),
        ],
        SectionCard(
          title: 'Jobs (${state.total})',
          subtitle:
              'Showing ${visible.length} of ${state.jobs.length} '
              'loaded jobs; ${state.total} match the status '
              'filter on the server. Search applies to loaded '
              'jobs only.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Actions in their own row so the subtitle is never
              // squeezed on phones (wave-30 golden defect hunt).
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canManage)
                    FilledButton.icon(
                      onPressed: () =>
                          showQueueEnrichmentJob(context, canView: true),
                      icon: const Icon(Icons.add_outlined),
                      label: const Text('Queue job'),
                    ),
                  OutlinedButton.icon(
                    onPressed: state.loading
                        ? null
                        : () =>
                              ref.read(enrichmentJobsProvider.notifier).load(),
                    icon: const Icon(Icons.refresh_outlined),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: search,
                onChanged: (_) => onSearchChanged(),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: 'Search loaded jobs',
                  hintText: 'Business, kind, status, ID or error',
                  prefixIcon: Icon(Icons.search_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: state.statusFilter == null,
                    onSelected: (_) => ref
                        .read(enrichmentJobsProvider.notifier)
                        .setStatusFilter(null),
                  ),
                  for (final status in enrichmentJobStatuses)
                    ChoiceChip(
                      label: Text(Fmt.humanize(status)),
                      selected: state.statusFilter == status,
                      onSelected: (_) => ref
                          .read(enrichmentJobsProvider.notifier)
                          .setStatusFilter(status),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (state.jobs.isEmpty)
                _EmptyJobs(
                  canManage: canManage,
                  statusFilter: state.statusFilter,
                )
              else if (visible.isEmpty)
                const Text(
                  'No loaded jobs match this search. Clear the '
                  'search or load more jobs.',
                )
              else
                for (final job in visible)
                  _JobCard(job: job, canManage: canManage),
              if (state.hasMore) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: state.loadingMore
                        ? null
                        : () => ref
                              .read(enrichmentJobsProvider.notifier)
                              .loadMore(),
                    icon: const Icon(Icons.expand_more_outlined),
                    label: Text(
                      state.loadingMore
                          ? 'Loading…'
                          : 'Load more (${state.jobs.length} of '
                                '${state.total})',
                    ),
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

class _EmptyJobs extends StatelessWidget {
  const _EmptyJobs({required this.canManage, required this.statusFilter});
  final bool canManage;
  final String? statusFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          statusFilter == null
              ? 'No enrichment jobs yet'
              : 'No ${Fmt.humanize(statusFilter).toLowerCase()} jobs',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          canManage
              ? 'Queue the first enrichment or verification job '
                    'for a lead in this workspace.'
              : 'This workspace has no jobs with this status. A '
                    'user with enrichment_jobs.manage can queue '
                    'one.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (canManage) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => showQueueEnrichmentJob(context, canView: true),
            icon: const Icon(Icons.add_outlined),
            label: const Text('Queue job'),
          ),
        ],
      ],
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job, required this.canManage});
  final EnrichmentJob job;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.businessName ?? 'Lead ${job.leadId}',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${Fmt.humanize(job.kind)} · priority '
                        '${job.priority} · ${job.attempts} '
                        '${job.attempts == 1 ? 'attempt' : 'attempts'}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                StatusChip(status: job.status),
              ],
            ),
            if (job.lastError != null) ...[
              const SizedBox(height: 8),
              Text(
                'Last error: ${job.lastError}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Created ${Fmt.dateTime(job.createdAt)} · updated '
              '${Fmt.dateTime(job.updatedAt)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => showEnrichmentJobDetails(
                    context,
                    job,
                    canManage: canManage,
                  ),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('View'),
                ),
                if (canManage)
                  OutlinedButton.icon(
                    onPressed: () => showEnrichmentJobPatch(context, job),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Update status'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
