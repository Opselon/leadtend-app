import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:material_ui/material_ui.dart';

/// My Services: the customer's purchased/active services from their own
/// orders and subscriptions, with real status, dates and next actions.
///
/// Virtualized slivers: subscriptions and purchased services build
/// only when visible (benchmark at 40 orders + 6 subscriptions:
/// 46/46 cards + 3,528 elements built up front before).
class MyServicesPage extends ConsumerWidget {
  const MyServicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(customerDashboardProvider);
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
    SliverPadding pad(Widget sliver, {double top = 0, double bottom = 0}) =>
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, top, inset, bottom),
          sliver: sliver,
        );
    return LtRefresh(
      onRefresh: () async => ref.invalidate(customerDashboardProvider),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(
            child: PageHeader(
              eyebrow: 'Customer home',
              title: 'My Services',
              subtitle: 'Services from your own orders and subscriptions',
            ),
          ),
          ...dashboard.when(
            loading: () => [
              pad(
                const SliverToBoxAdapter(
                  child: SkeletonList(rows: 3, shrinkWrap: true),
                ),
                top: 4,
                bottom: 28,
              ),
            ],
            error: (error, _) => [
              pad(
                SliverToBoxAdapter(
                  child: ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(customerDashboardProvider),
                  ),
                ),
                top: 4,
                bottom: 28,
              ),
            ],
            data: (cached) {
              final data = cached.value;
              final subscriptions = data.billing?.subscriptions ?? const [];
              if (data.orders.isEmpty &&
                  subscriptions.isEmpty &&
                  !cached.isStale) {
                return [
                  pad(
                    SliverToBoxAdapter(
                      child: EmptyState(
                        icon: Icons.workspace_premium_outlined,
                        title: 'No services yet',
                        message:
                            'When you order a LeadTend service it will '
                            'appear here with its status and next steps.',
                        action: FilledButton.icon(
                          onPressed: () => context.go('/services'),
                          icon: const Icon(Icons.storefront_outlined),
                          label: const Text('Browse services'),
                        ),
                      ),
                    ),
                    top: 4,
                    bottom: 28,
                  ),
                ];
              }
              return [
                if (cached.isStale)
                  pad(
                    SliverToBoxAdapter(
                      child: StaleDataBanner(
                        fetchedAt: cached.fetchedAt,
                        onRetry: () =>
                            ref.invalidate(customerDashboardProvider),
                      ),
                    ),
                    top: 4,
                    bottom: 14,
                  ),
                pad(
                  SliverToBoxAdapter(
                    child: KpiGrid(
                      cards: [
                        KpiCard(
                          label: 'Purchased services',
                          value: '${data.orders.length}',
                          hint:
                              '${data.analytics.openOrders} open · '
                              '${data.analytics.paidOrders} paid',
                          icon: Icons.workspace_premium_outlined,
                        ),
                        KpiCard(
                          label: 'Subscriptions',
                          value: '${subscriptions.length}',
                          hint: subscriptions.isEmpty
                              ? 'No recurring plans'
                              : 'Recurring plans on billing',
                          icon: Icons.autorenew_outlined,
                          onTap: () => context.go('/billing'),
                        ),
                        KpiCard(
                          label: 'Order value',
                          value: Fmt.moneyMinor(data.analytics.totalSpendMinor),
                          hint: 'Excluding cancelled',
                          icon: Icons.trending_up_outlined,
                          delta: data.analytics.totalSpendMinor > 0
                              ? KpiDelta(
                                  label:
                                      '${(data.analytics.paidSpendMinor / data.analytics.totalSpendMinor * 100).round()}% paid',
                                  direction: DeltaDirection.flat,
                                )
                              : null,
                        ),
                        KpiCard(
                          label: 'Outstanding',
                          value: Fmt.moneyMinor(
                            data.billing?.outstandingMinor ?? 0,
                          ),
                          hint: (data.billing?.outstandingMinor ?? 0) > 0
                              ? 'Invoices awaiting payment'
                              : 'Nothing outstanding',
                          icon: Icons.receipt_long_outlined,
                          delta: (data.billing?.outstandingMinor ?? 0) > 0
                              ? const KpiDelta(
                                  label: 'Action needed',
                                  direction: DeltaDirection.down,
                                )
                              : null,
                          onTap: () => context.go('/billing'),
                        ),
                      ],
                    ),
                  ),
                  top: 4,
                  bottom: 20,
                ),
                if (subscriptions.isNotEmpty) ...[
                  pad(
                    SliverToBoxAdapter(
                      child: SectionHeader(
                        title: 'Subscriptions',
                        subtitle:
                            '${subscriptions.length} recurring '
                            '${subscriptions.length == 1 ? 'plan' : 'plans'}',
                      ),
                    ),
                    top: 4,
                    bottom: 10,
                  ),
                  pad(
                    SliverList.builder(
                      itemCount: subscriptions.length,
                      itemBuilder: (context, index) {
                        final sub = subscriptions[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: LtListCard(
                            icon: Icons.autorenew_outlined,
                            title:
                                sub.fields.str('plan_name') ??
                                sub.fields.str('service_name') ??
                                sub.fields.str('name') ??
                                'Subscription',
                            subtitle: [
                              Fmt.humanize(sub.fields.str('status')),
                              if (sub.fields.date('current_period_end') != null)
                                'Renews ${Fmt.date(sub.fields.date('current_period_end'))}',
                              if (sub.fields.date('ends_at') != null)
                                'Ends ${Fmt.date(sub.fields.date('ends_at'))}',
                            ].join(' · '),
                            trailing: StatusChip(
                              status: sub.fields.str('status'),
                            ),
                            onTap: () => context.go('/billing'),
                          ),
                        );
                      },
                    ),
                    bottom: 6,
                  ),
                ],
                pad(
                  SliverToBoxAdapter(
                    child: SectionHeader(
                      title: 'Purchased services',
                      subtitle:
                          '${data.orders.length} '
                          '${data.orders.length == 1 ? 'order' : 'orders'} '
                          'from your account',
                    ),
                  ),
                  top: 4,
                  bottom: 10,
                ),
                pad(
                  SliverList.builder(
                    itemCount: data.orders.length,
                    itemBuilder: (context, index) {
                      final order = data.orders[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: LtListCard(
                          icon: Icons.workspace_premium_outlined,
                          title: order.serviceName,
                          subtitle: [
                            if (order.tierKey.isNotEmpty)
                              Fmt.humanize(order.tierKey),
                            Fmt.humanize(order.billingPeriod),
                            'Ordered ${Fmt.date(order.createdAt)}',
                            if (order.contractAcceptedAt != null)
                              'Contract accepted '
                                  '${Fmt.date(order.contractAcceptedAt)}'
                            else if (order.contractVersion != null)
                              'Contract awaiting acceptance',
                          ].join(' · '),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              StatusChip(status: order.status),
                              const SizedBox(height: 4),
                              PriceText(
                                amount: Fmt.moneyMinor(
                                  order.totalMinor,
                                  currency: order.currency,
                                ),
                              ),
                            ],
                          ),
                          onTap: () => context.push('/orders/${order.id}'),
                        ),
                      );
                    },
                  ),
                ),
                pad(
                  SliverToBoxAdapter(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          onPressed: () => context.go('/services'),
                          icon: const Icon(Icons.add_outlined),
                          label: const Text('Add a service'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/billing'),
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: const Text('Billing & invoices'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/book'),
                          icon: const Icon(Icons.event_outlined),
                          label: const Text('Book a call'),
                        ),
                      ],
                    ),
                  ),
                  top: 4,
                  bottom: 28,
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}
