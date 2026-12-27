import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/charts.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_dashboard/presentation/controllers/crm_dashboard_controller.dart';
import 'package:material_ui/material_ui.dart';

class CrmDashboardPage extends ConsumerWidget {
  const CrmDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(crmSummaryProvider);
    final pipeline = ref.watch(crmPipelineProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(crmSummaryProvider);
        ref.invalidate(crmPipelineProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          PageHeader(
            title: 'CRM overview',
            subtitle: 'Pipeline, leads and follow-ups for your workspace',
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () {
                  ref.invalidate(crmSummaryProvider);
                  ref.invalidate(crmPipelineProvider);
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summary.when(
                    data: (data) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        KpiGrid(
                          cards: [
                            KpiCard(
                              label: 'Total leads',
                              value: Fmt.compact(data.totalLeads),
                              icon: Icons.people_outline,
                            ),
                            KpiCard(
                              label: 'Pipeline value',
                              value: Fmt.moneyUsd(data.pipelineValueUsd),
                              icon: Icons.trending_up_outlined,
                            ),
                            KpiCard(
                              label: 'Overdue tasks',
                              value: '${data.overdueTasks ?? '—'}',
                              icon: Icons.warning_amber_outlined,
                            ),
                            KpiCard(
                              label: 'Upcoming tasks',
                              value: '${data.upcomingTasks ?? '—'}',
                              icon: Icons.task_alt_outlined,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 860;
                            final statusCard = SectionCard(
                              title: 'Leads by status',
                              child: DonutChart(
                                slices: [
                                  for (final row in data.byStatus)
                                    ChartSlice(
                                      label: Fmt.humanize(row.label),
                                      value: row.count.toDouble(),
                                    ),
                                ],
                              ),
                            );
                            final segmentCard = SectionCard(
                              title: 'Leads by segment',
                              child: RankedBars(
                                slices: [
                                  for (final row in data.bySegment.take(8))
                                    ChartSlice(
                                      label: Fmt.humanize(row.label),
                                      value: row.count.toDouble(),
                                    ),
                                ],
                              ),
                            );
                            if (!wide) {
                              return Column(
                                children: [
                                  statusCard,
                                  const SizedBox(height: 16),
                                  segmentCard,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: statusCard),
                                const SizedBox(width: 16),
                                Expanded(child: segmentCard),
                              ],
                            );
                          },
                        ),
                        if (data.byCountry.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          SectionCard(
                            title: 'Leads by country',
                            child: RankedBars(
                              slices: [
                                for (final row in data.byCountry.take(10))
                                  ChartSlice(
                                    label: row.label,
                                    value: row.count.toDouble(),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    loading: () => const Padding(
                      padding: EdgeInsets.only(top: 50),
                      child: LoadingState(label: 'Loading CRM…'),
                    ),
                    error: (error, _) => ErrorState(
                      failure: error is Failure
                          ? error
                          : UnknownFailure(error.toString()),
                      onRetry: () => ref.invalidate(crmSummaryProvider),
                    ),
                  ),
                  const SizedBox(height: 16),
                  pipeline.when(
                    data: (data) => SectionCard(
                      title: 'Pipeline',
                      subtitle:
                          'Open value ${Fmt.moneyUsd(data.pipelineValueUsd)}',
                      trailing: TextButton(
                        onPressed: () => context.go('/crm/leads'),
                        child: const Text('All leads'),
                      ),
                      child: data.columns.isEmpty
                          ? const Text('No pipeline data yet.')
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final column in data.columns)
                                    Container(
                                      width: 190,
                                      margin: const EdgeInsets.only(right: 12),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .surfaceContainerHighest
                                            .withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          StatusChip(status: column.status),
                                          const SizedBox(height: 12),
                                          Text(
                                            '${column.count}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .headlineSmall,
                                          ),
                                          Text(
                                            column.valueUsd == null
                                                ? 'leads'
                                                : '${Fmt.moneyUsd(column.valueUsd)} value',
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                    ),
                    loading: () => const SectionCard(
                      title: 'Pipeline',
                      child: LoadingState(),
                    ),
                    error: (error, _) => SectionCard(
                      title: 'Pipeline',
                      child: ErrorState(
                        failure: error is Failure
                            ? error
                            : UnknownFailure(error.toString()),
                        onRetry: () => ref.invalidate(crmPipelineProvider),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
