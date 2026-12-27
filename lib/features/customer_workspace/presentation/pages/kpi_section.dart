import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/workspace_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// KPI / progress dashboard for the customer's own business:
/// health score with server breakdown, revenue/expenses/profit,
/// inventory, campaigns, orders/bookings and completion. Honest
/// zeros stay zero, missing figures render "—", and an undeployed
/// endpoint degrades to an unavailable card (never fake numbers).
class KpiSection extends ConsumerWidget {
  const KpiSection({super.key, this.compact = false});

  /// Compact = dashboard embed (fewer cards + link to full page).
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kpis = ref.watch(customerKpisProvider);
    return kpis.when(
      loading: () => const SectionCard(
        title: 'Business KPIs',
        child: SkeletonList(rows: 2, shrinkWrap: true),
      ),
      error: (error, _) => SectionCard(
        title: 'Business KPIs',
        child: WorkspaceUnavailable(
          section: 'KPIs',
          failure: asFailure(error, 'Could not load KPIs.'),
          onRetry: () => ref.invalidate(customerKpisProvider),
        ),
      ),
      data: (data) => _KpiBody(data: data, compact: compact),
    );
  }
}

class _KpiBody extends StatelessWidget {
  const _KpiBody({required this.data, required this.compact});
  final CustomerKpis data;
  final bool compact;

  String _money(int? minor) => Fmt.moneyMinor(minor, currency: data.currency);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cards = <Widget>[
      KpiCard(
        label: 'Revenue',
        value: _money(data.revenueMinor),
        icon: Icons.trending_up_outlined,
      ),
      KpiCard(
        label: 'Expenses',
        value: _money(data.expensesMinor),
        icon: Icons.trending_down_outlined,
      ),
      KpiCard(
        label: 'Profit',
        value: _money(data.profitMinor),
        hint: data.profitMarginPercent == null
            ? null
            : '${Fmt.percent(data.profitMarginPercent)} margin',
        icon: Icons.savings_outlined,
      ),
      KpiCard(
        label: 'Inventory value',
        value: _money(data.inventoryValueMinor),
        hint: data.itemCount == null
            ? null
            : '${data.itemCount} items · ${data.lowStockCount ?? 0} low stock',
        icon: Icons.inventory_2_outlined,
      ),
      if (!compact) ...[
        KpiCard(
          label: 'Campaign spend',
          value: _money(data.campaignsSpentMinor),
          hint:
              '${data.campaignsActive ?? 0} active · '
              '${data.campaignsLeads ?? 0} leads',
          icon: Icons.campaign_outlined,
        ),
        KpiCard(
          label: 'Campaign ROI',
          value: Fmt.percent(data.campaignsRoiPercent),
          hint: data.campaignsAvgCplMinor == null
              ? 'Cost per lead —'
              : 'Avg cost per lead ${_money(data.campaignsAvgCplMinor)}',
          icon: Icons.percent_outlined,
        ),
        KpiCard(
          label: 'Orders',
          value: data.ordersTotal?.toString() ?? '—',
          hint:
              '${data.ordersActive ?? 0} active · '
              '${data.ordersCompleted ?? 0} completed',
          icon: Icons.shopping_bag_outlined,
        ),
        KpiCard(
          label: 'Bookings',
          value: data.bookingsUpcoming?.toString() ?? '—',
          hint: '${data.bookingsTotal ?? 0} total',
          icon: Icons.event_outlined,
        ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Business health',
          subtitle: 'Computed by LeadTend from your own data',
          trailing: compact
              ? TextButton(
                  onPressed: () => context.push('/my-business/kpis'),
                  child: const Text('All KPIs'),
                )
              : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CompletionRing(percent: data.healthScore?.round(), size: 92),
              const SizedBox(width: 16),
              Expanded(
                child: data.healthBreakdown.isEmpty
                    ? Text(
                        data.healthScore == null
                            ? 'Your health score appears once your '
                                  'business data is in.'
                            : 'Score ${data.healthScore} out of 100.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final item in data.healthBreakdown)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: Text(item.label)),
                                      Text(
                                        item.points == null ||
                                                item.maxPoints == null
                                            ? '—'
                                            : '${_num(item.points!)}/'
                                                  '${_num(item.maxPoints!)}',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  LinearProgressIndicator(
                                    value:
                                        (item.points == null ||
                                            item.maxPoints == null ||
                                            item.maxPoints == 0)
                                        ? 0
                                        : (item.points! / item.maxPoints!)
                                              .clamp(0, 1)
                                              .toDouble(),
                                    minHeight: 8,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  if (item.detail != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        item.detail!,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        KpiGrid(cards: cards),
        if (!compact) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Profile completion',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CompletionRow(
                  label: 'Business profile',
                  percent: data.businessCompletionPercent,
                  route: '/my-business/business',
                ),
                const SizedBox(height: 14),
                _CompletionRow(
                  label: 'Customer profile',
                  percent: data.profileCompletionPercent,
                  route: '/profile',
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _num(num value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);
}

class _CompletionRow extends StatelessWidget {
  const _CompletionRow({
    required this.label,
    required this.percent,
    required this.route,
  });
  final String label;
  final int? percent;
  final String route;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$label · ${percent == null ? '—' : '$percent%'}'),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: percent == null ? 0 : (percent! / 100).clamp(0, 1),
                minHeight: 8,
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: () => context.push(route),
          child: const Text('Complete'),
        ),
      ],
    );
  }
}

/// Full KPI page (`/my-business/kpis`).
class KpiPage extends ConsumerWidget {
  const KpiPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(customerKpisProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            title: 'KPIs & progress',
            subtitle: 'Your business numbers, computed from your own data',
          ),
          const PageBody(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: KpiSection(),
            ),
          ),
        ],
      ),
    );
  }
}
