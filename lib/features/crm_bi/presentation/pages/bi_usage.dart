import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/charts.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_bi/presentation/controllers/bi_controller.dart';
import 'package:leadtend_app/features/crm_bi/presentation/widgets/bi_common.dart';
import 'package:material_ui/material_ui.dart';

/// Usage analytics tab (`usage.view`; own scope for customers).
/// Dimensions the backend does not track are named as missing —
/// storage bytes render unavailable, never zero.
class BiUsageTab extends ConsumerStatefulWidget {
  const BiUsageTab({super.key});

  @override
  ConsumerState<BiUsageTab> createState() => _BiUsageTabState();
}

class _BiUsageTabState extends ConsumerState<BiUsageTab> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(usageSummaryProvider(_days));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 7, label: Text('7 days')),
            ButtonSegment(value: 30, label: Text('30 days')),
            ButtonSegment(value: 90, label: Text('90 days')),
          ],
          selected: {_days},
          onSelectionChanged: (value) => setState(() => _days = value.first),
        ),
        const SizedBox(height: 16),
        summary.when(
          data: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: 'Usage summary',
                subtitle: data.scope == 'workspace'
                    ? 'Workspace scope, last ${data.windowDays ?? _days} days'
                    : 'Your account only, last '
                          '${data.windowDays ?? _days} days',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KpiGrid(
                      cards: [
                        KpiCard(
                          label: 'Active users',
                          value: Fmt.compact(data.activeUsers),
                        ),
                        KpiCard(
                          label: 'Usage events',
                          value: Fmt.compact(data.totalEvents),
                        ),
                        KpiCard(
                          label: 'Leads created',
                          value: Fmt.compact(data.leadsCreated),
                        ),
                        KpiCard(
                          label: 'Activities',
                          value: Fmt.compact(data.activitiesCreated),
                        ),
                        KpiCard(
                          label: 'Orders',
                          value: Fmt.compact(data.orders),
                        ),
                        KpiCard(
                          label: 'Orders paid',
                          value: Fmt.compact(data.ordersPaid),
                        ),
                        KpiCard(
                          label: 'AI events',
                          value: Fmt.compact(data.aiEvents),
                        ),
                        KpiCard(
                          label: 'AI tokens',
                          value: Fmt.compact(data.aiTokens),
                        ),
                        KpiCard(
                          label: 'Provider units',
                          value: Fmt.compact(data.providerUnits),
                        ),
                        KpiCard(
                          label: 'Media assets',
                          value: Fmt.compact(data.mediaAssets),
                        ),
                        KpiCard(
                          label: 'Storage',
                          value: data.storageBytes == null
                              ? 'Unavailable'
                              : Fmt.compact(data.storageBytes),
                          hint: data.storageBytes == null
                              ? 'Byte size is not tracked'
                              : 'bytes',
                        ),
                      ],
                    ),
                    if (data.missingDimensions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      NoticeBanner(
                        message:
                            'Not tracked by the backend (shown as '
                            'missing, never zero): '
                            '${data.missingDimensions.join(', ')}.',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Events by type',
                child: data.byEventType.isEmpty
                    ? const Text('No usage events in this window.')
                    : RankedBars(
                        slices: [
                          for (final bucket in data.byEventType)
                            ChartSlice(
                              label: Fmt.humanize(bucket.key),
                              value: bucket.events.toDouble(),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Events by feature',
                child: data.byFeature.isEmpty
                    ? const Text('No usage events in this window.')
                    : RankedBars(
                        slices: [
                          for (final bucket in data.byFeature)
                            ChartSlice(
                              label: Fmt.humanize(bucket.key),
                              value: bucket.events.toDouble(),
                            ),
                        ],
                      ),
              ),
            ],
          ),
          loading: () =>
              const SectionCard(title: 'Usage summary', child: LoadingState()),
          error: (error, _) => SectionCard(
            title: 'Usage summary',
            child: biErrorState(
              error,
              () => ref.invalidate(usageSummaryProvider(_days)),
            ),
          ),
        ),
      ],
    );
  }
}
