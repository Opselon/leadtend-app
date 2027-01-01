import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/charts.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_analytics/presentation/controllers/analytics_controller.dart';
import 'package:material_ui/material_ui.dart';

class AnalyticsPage extends ConsumerStatefulWidget {
  const AnalyticsPage({super.key});

  @override
  ConsumerState<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends ConsumerState<AnalyticsPage> {
  String _dimension = 'status';

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(executiveSummaryProvider);
    final coverage = ref.watch(coverageProvider);
    final funnel = ref.watch(funnelProvider(_dimension));
    final capabilities = ref.watch(capabilitiesProvider);
    final showRevenue = capabilities.has(Perm.revenueView);
    final revenue = showRevenue ? ref.watch(revenueProvider) : null;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(executiveSummaryProvider);
        ref.invalidate(coverageProvider);
        ref.invalidate(funnelProvider(_dimension));
        if (showRevenue) ref.invalidate(revenueProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          const PageHeader(
            title: 'Analytics',
            subtitle: 'Executive summary, coverage and funnel',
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
                              label: 'Analyzed leads',
                              value: Fmt.compact(data.analyzedLeads),
                              icon: Icons.psychology_outlined,
                            ),
                            KpiCard(
                              label: 'Enriched leads',
                              value: Fmt.compact(data.enrichedLeads),
                              icon: Icons.auto_awesome_outlined,
                            ),
                            KpiCard(
                              label: 'Awaiting approval',
                              value: '${data.awaitingApproval ?? '—'}',
                              icon: Icons.rate_review_outlined,
                            ),
                            KpiCard(
                              label: 'Close rate',
                              value: Fmt.percent(data.closeRatePct),
                              icon: Icons.emoji_events_outlined,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SectionCard(
                          title: 'Leads by status',
                          child: DonutChart(
                            slices: [
                              for (final row in data.leadsByStatus)
                                ChartSlice(
                                  label: Fmt.humanize(row.label),
                                  value: row.count.toDouble(),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    loading: () => const LoadingState(),
                    error: (error, _) => ErrorState(
                      failure: error is Failure
                          ? error
                          : UnknownFailure(error.toString()),
                      onRetry: () => ref.invalidate(executiveSummaryProvider),
                    ),
                  ),
                  const SizedBox(height: 16),
                  coverage.when(
                    data: (data) => SectionCard(
                      title: 'Coverage',
                      subtitle: '${Fmt.compact(data.totalLeads)} total leads',
                      child: Column(
                        children: [
                          _CoverageRow(
                            label: 'Analysis coverage',
                            percent: data.analysisCoveragePct,
                            detail:
                                '${Fmt.compact(data.analyzedLeads)} analyzed',
                          ),
                          _CoverageRow(
                            label: 'Enrichment coverage',
                            percent: data.enrichmentCoveragePct,
                            detail:
                                '${Fmt.compact(data.enrichedLeads)} enriched',
                          ),
                          DetailRows(
                            rows: [
                              (
                                'Decision-maker leads',
                                Fmt.compact(data.decisionMakerLeads),
                              ),
                              (
                                'Contactable leads',
                                Fmt.compact(data.contactableLeads),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    loading: () => const SectionCard(
                      title: 'Coverage',
                      child: LoadingState(),
                    ),
                    error: (error, _) => SectionCard(
                      title: 'Coverage',
                      child: ErrorState(
                        failure: error is Failure
                            ? error
                            : UnknownFailure(error.toString()),
                        onRetry: () => ref.invalidate(coverageProvider),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Funnel',
                    trailing: DropdownButton<String>(
                      value: _dimension,
                      items: const [
                        DropdownMenuItem(
                          value: 'status',
                          child: Text('By status'),
                        ),
                        DropdownMenuItem(
                          value: 'segment',
                          child: Text('By segment'),
                        ),
                        DropdownMenuItem(
                          value: 'country',
                          child: Text('By country'),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _dimension = value ?? 'status'),
                    ),
                    child: funnel.when(
                      data: (rows) => RankedBars(
                        slices: [
                          for (final row in rows.take(12))
                            ChartSlice(
                              label: Fmt.humanize(row.label),
                              value: row.count.toDouble(),
                            ),
                        ],
                      ),
                      loading: () => const LoadingState(),
                      error: (error, _) => ErrorState(
                        failure: error is Failure
                            ? error
                            : UnknownFailure(error.toString()),
                        onRetry: () =>
                            ref.invalidate(funnelProvider(_dimension)),
                      ),
                    ),
                  ),
                  if (revenue != null) ...[
                    const SizedBox(height: 16),
                    SectionCard(
                      title: 'Revenue',
                      child: revenue.when(
                        data: (data) => _RevenueView(data: data),
                        loading: () => const LoadingState(),
                        error: (error, _) => ErrorState(
                          failure: error is Failure
                              ? error
                              : UnknownFailure(error.toString()),
                          onRetry: () => ref.invalidate(revenueProvider),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverageRow extends StatelessWidget {
  const _CoverageRow({
    required this.label,
    required this.percent,
    required this.detail,
  });
  final String label;
  final double? percent;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(label)),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  '${Fmt.percent(percent)} · $detail',
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: ((percent ?? 0) / 100).clamp(0, 1),
            minHeight: 10,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      ),
    );
  }
}

class _RevenueView extends StatelessWidget {
  const _RevenueView({required this.data});
  final JsonMap data;

  @override
  Widget build(BuildContext context) {
    final numeric = <(String, String)>[];
    for (final entry in data.entries) {
      final value = entry.value;
      if (value is num) {
        numeric.add((
          Fmt.humanize(entry.key),
          entry.key.contains('minor')
              ? Fmt.moneyMinor(value.toInt())
              : entry.key.contains('usd')
              ? Fmt.moneyUsd(value)
              : Fmt.compact(value),
        ));
      }
    }
    if (numeric.isEmpty) {
      return const Text('No revenue data yet.');
    }
    return DetailRows(rows: numeric);
  }
}
