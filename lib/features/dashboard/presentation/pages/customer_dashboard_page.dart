import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/charts.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:leadtend_app/features/services/services.dart';
import 'package:material_ui/material_ui.dart';

/// Customer home. Sections are slivers so below-fold charts/timeline
/// build when scrolled to, not up front (benchmark: 2,076 elements
/// built eagerly before).
class CustomerDashboardPage extends ConsumerWidget {
  const CustomerDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final capabilities = ref.watch(capabilitiesProvider);
    final dashboard = ref.watch(customerDashboardProvider);
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
    SliverPadding section(Widget child, {double top = 0, double bottom = 16}) =>
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, top, inset, bottom),
          sliver: SliverToBoxAdapter(child: child),
        );
    return LtRefresh(
      onRefresh: () async {
        ref.invalidate(customerDashboardProvider);
        ref.invalidate(customerKpisProvider);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: PageHeader(
              eyebrow: 'Customer home',
              title: 'Hello, ${session?.user.displayName ?? 'there'}',
              subtitle: session == null
                  ? null
                  : '${session.workspace.name} · ${session.roleName}',
              actions: [
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: () => ref.invalidate(customerDashboardProvider),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          ...dashboard.when(
            loading: () => [
              section(
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SkeletonKpiGrid(),
                    SizedBox(height: 16),
                    SectionCard(
                      title: 'Business KPIs',
                      icon: Icons.insights_outlined,
                      child: SkeletonList(rows: 2, shrinkWrap: true),
                    ),
                  ],
                ),
                top: 8,
                bottom: 28,
              ),
            ],
            error: (error, _) => [
              section(
                ErrorState(
                  failure: error is Failure
                      ? error
                      : UnknownFailure(error.toString()),
                  onRetry: () => ref.invalidate(customerDashboardProvider),
                ),
                top: 8,
                bottom: 28,
              ),
            ],
            data: (cached) {
              final data = cached.value;
              final analytics = data.analytics;
              final outstanding = data.billing?.outstandingMinor ?? 0;
              return [
                if (cached.isStale)
                  section(
                    StaleDataBanner(
                      fetchedAt: cached.fetchedAt,
                      onRetry: () => ref.invalidate(customerDashboardProvider),
                    ),
                    top: 8,
                    bottom: 14,
                  ),
                section(
                  KpiGrid(
                    cards: [
                      KpiCard(
                        label: 'Total orders',
                        value: '${analytics.totalOrders}',
                        hint: '${analytics.openOrders} open',
                        icon: Icons.shopping_bag_outlined,
                        onTap: capabilities.has(Perm.ordersView)
                            ? () => context.go('/orders')
                            : null,
                      ),
                      KpiCard(
                        label: 'Paid',
                        value: Fmt.moneyMinor(analytics.paidSpendMinor),
                        hint: '${analytics.paidOrders} paid orders',
                        icon: Icons.payments_outlined,
                        delta: analytics.totalSpendMinor > 0
                            ? KpiDelta(
                                label:
                                    '${(analytics.paidSpendMinor / analytics.totalSpendMinor * 100).round()}% of order value',
                                direction: DeltaDirection.flat,
                              )
                            : null,
                        onTap: capabilities.has(Perm.customerBillingView)
                            ? () => context.go('/billing')
                            : null,
                      ),
                      KpiCard(
                        label: 'Order value',
                        value: Fmt.moneyMinor(analytics.totalSpendMinor),
                        hint: 'Excluding cancelled',
                        icon: Icons.trending_up_outlined,
                        // Real monthly series from own orders; the
                        // delta is last month vs the month before,
                        // shown only when both months exist.
                        delta: spendDelta(analytics.spendByMonth),
                        sparkline: [
                          for (final (_, minor) in analytics.spendByMonth)
                            minor / 100,
                        ],
                        sparklineLabel:
                            'Monthly order value, '
                            '${analytics.spendByMonth.length} months',
                      ),
                      KpiCard(
                        label: 'Profile',
                        value: data.profile == null
                            ? '—'
                            : '${data.profile!.completionPercent}%',
                        hint: data.profile?.readyToOrder == true
                            ? 'Ready to order'
                            : 'Complete to order',
                        icon: Icons.person_outline,
                        footer: data.profile == null
                            ? null
                            : ProgressMeter(
                                label: 'Completion',
                                percent: data.profile!.completionPercent,
                              ),
                        onTap: capabilities.has(Perm.customerProfileView)
                            ? () => context.go('/profile')
                            : null,
                      ),
                    ],
                  ),
                  top: cached.isStale ? 0 : 8,
                ),
                if (outstanding > 0)
                  section(
                    PremiumCard(
                      hero: true,
                      onTap: () => context.go('/billing'),
                      child: Row(
                        children: [
                          const IconChip(
                            icon: Icons.receipt_long_outlined,
                            size: 46,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Outstanding balance',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                                PriceText(
                                  amount: Fmt.moneyMinor(outstanding),
                                  period: 'Review and settle your invoices',
                                  large: true,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                section(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        title: 'Quick actions',
                        subtitle: 'Everything for your plan, one tap away',
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 900
                              ? 4
                              : constraints.maxWidth >= 560
                              ? 3
                              : 2;
                          final tiles = <Widget>[
                            LtActionTile(
                              icon: Icons.workspace_premium_outlined,
                              label: 'My Services',
                              hint: 'Purchased & active',
                              onTap: () => context.go('/my-services'),
                            ),
                            LtActionTile(
                              icon: Icons.shopping_bag_outlined,
                              label: 'Purchases',
                              hint: 'Orders & agreements',
                              onTap: () => context.go('/orders'),
                            ),
                            LtActionTile(
                              icon: Icons.notifications_outlined,
                              label: 'Activity',
                              hint: 'Latest updates',
                              onTap: () => context.go('/notifications'),
                            ),
                            LtActionTile(
                              icon: Icons.business_center_outlined,
                              label: 'My Business',
                              hint: 'CRM, money & stock',
                              onTap: () => context.go('/my-business'),
                            ),
                            LtActionTile(
                              icon: Icons.forum_outlined,
                              label: 'Support chat',
                              hint: 'Message the team',
                              onTap: () => context.go('/support/chat'),
                            ),
                            if (capabilities.has(Perm.customerBookingsView) ||
                                capabilities.has(Perm.bookingsView))
                              LtActionTile(
                                icon: Icons.event_outlined,
                                label: 'Bookings',
                                hint: 'Meetings & calls',
                                onTap: () => context.go('/bookings'),
                              ),
                            if (capabilities.has(Perm.customerBillingView))
                              LtActionTile(
                                icon: Icons.receipt_long_outlined,
                                label: 'Billing',
                                hint: 'Invoices & payments',
                                onTap: () => context.go('/billing'),
                              ),
                            if (capabilities.has(Perm.customerProfileView))
                              LtActionTile(
                                icon: Icons.person_outline,
                                label: 'Profile',
                                hint: 'Business details',
                                onTap: () => context.go('/profile'),
                              ),
                            LtActionTile(
                              icon: Icons.explore_outlined,
                              label: 'Explore & blog',
                              hint: 'Guides & news',
                              onTap: () => context.go('/explore'),
                            ),
                          ];
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  mainAxisExtent: textScaledExtent(
                                    context,
                                    122,
                                  ),
                                ),
                            itemCount: tiles.length,
                            itemBuilder: (_, i) => tiles[i],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                section(const KpiSection(compact: true)),
                section(
                  _Recommendations(
                    ownedCodes: {
                      for (final order in data.orders) order.serviceCode,
                    },
                  ),
                ),
                if (data.orders.isEmpty)
                  section(
                    SectionCard(
                      title: 'Your plan starts here',
                      icon: Icons.rocket_launch_outlined,
                      child: EmptyState(
                        icon: Icons.rocket_launch_outlined,
                        title: 'No orders yet',
                        message:
                            'Browse LeadTend services, pick a plan and '
                            'your work timeline will appear here.',
                        action: FilledButton.icon(
                          onPressed: () => context.go('/services'),
                          icon: const Icon(Icons.storefront_outlined),
                          label: const Text('Browse services'),
                        ),
                      ),
                    ),
                  )
                else ...[
                  section(
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 860;
                        final spend = SectionCard(
                          title: 'Spend trend',
                          icon: Icons.bar_chart_outlined,
                          subtitle: 'Order value by month (own orders)',
                          child: BarChart(
                            points: [
                              for (final (label, minor)
                                  in analytics.spendByMonth)
                                BarPoint(label: label, value: minor / 100),
                            ],
                            valueFormatter: (v) => Fmt.moneyUsd(v.round()),
                          ),
                        );
                        final status = SectionCard(
                          title: 'Orders by status',
                          icon: Icons.pie_chart_outline,
                          child: DonutChart(
                            slices: [
                              for (final entry in analytics.byStatus.entries)
                                ChartSlice(
                                  label: Fmt.humanize(entry.key),
                                  value: entry.value.toDouble(),
                                  color: statusColor(context, entry.key),
                                ),
                            ],
                          ),
                        );
                        if (!wide) {
                          return Column(
                            children: [
                              spend,
                              const SizedBox(height: 16),
                              status,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: spend),
                            const SizedBox(width: 16),
                            Expanded(child: status),
                          ],
                        );
                      },
                    ),
                  ),
                  section(
                    SectionCard(
                      title: 'Plan & work done',
                      icon: Icons.timeline_outlined,
                      subtitle:
                          'Milestones from your orders, meetings, '
                          'invoices and payments',
                      child: data.timeline.isEmpty
                          ? const Text('No milestones yet.')
                          : Column(
                              children: [
                                for (
                                  var i = 0;
                                  i < data.timeline.take(12).length;
                                  i++
                                ) ...[
                                  if (i > 0) const Divider(height: 20),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      IconChip(
                                        icon: _milestoneIcon(
                                          data.timeline[i].kind,
                                        ),
                                        size: 38,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              data.timeline[i].title,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall,
                                            ),
                                            Text(
                                              '${data.timeline[i].detail} · '
                                              '${Fmt.date(data.timeline[i].at)}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (data.timeline[i].status != null) ...[
                                        const SizedBox(width: 10),
                                        StatusChip(
                                          status: data.timeline[i].status,
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ),
                ],
                if (data.upcoming.isNotEmpty)
                  section(
                    SectionCard(
                      title: 'Upcoming meetings',
                      icon: Icons.event_outlined,
                      trailing: TextButton(
                        onPressed: () => context.go('/bookings'),
                        child: const Text('All bookings'),
                      ),
                      child: Column(
                        children: [
                          for (final booking in data.upcoming.take(3))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: LtListCard(
                                icon: Icons.event_outlined,
                                title: booking.service ?? 'Consultation',
                                subtitle: Fmt.dateTime(booking.slotStart),
                                trailing: StatusChip(status: booking.status),
                                showChevron: false,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (data.profile != null && !data.profile!.readyToOrder)
                  section(
                    SectionCard(
                      title: 'Complete your profile',
                      icon: Icons.person_outline,
                      subtitle: data.profile!.missingEssentialFields
                          .map(Fmt.humanize)
                          .join(', '),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ProgressMeter(
                            label: 'Profile completion',
                            percent: data.profile!.completionPercent,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => context.go('/profile'),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Complete profile'),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 12)),
              ];
            },
          ),
        ],
      ),
    );
  }

  IconData _milestoneIcon(String kind) => switch (kind) {
    'booking' => Icons.event_outlined,
    'invoice' => Icons.receipt_long_outlined,
    'payment' => Icons.payments_outlined,
    'profile' => Icons.person_outline,
    _ => Icons.shopping_bag_outlined,
  };
}

/// Recommendations derived only from the customer's own orders plus the
/// real published catalog, with the reason labelled. Never invented.
class _Recommendations extends ConsumerWidget {
  const _Recommendations({required this.ownedCodes});
  final Set<String> ownedCodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    return catalog.maybeWhen(
      data: (cached) {
        final picks = cached.value.items
            .where((s) => !ownedCodes.contains(s.code))
            .take(3)
            .toList();
        if (picks.isEmpty) return const SizedBox.shrink();
        return SectionCard(
          title: 'Recommended next',
          icon: Icons.storefront_outlined,
          subtitle: ownedCodes.isEmpty
              ? 'Starting points from the published catalog — not yet ordered'
              : 'From the catalog — services you have not ordered yet',
          child: Column(
            children: [
              for (final service in picks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: LtListCard(
                    icon: Icons.storefront_outlined,
                    title: service.name,
                    subtitle: service.tagline,
                    trailing: PriceText(
                      amount: service.priceLabel ?? 'See plans',
                    ),
                    onTap: () => context.push('/services/${service.code}'),
                  ),
                ),
            ],
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

/// Last month vs the month before, from the customer's own monthly
/// order value. Null when either month is missing or the previous
/// month is zero (a percent against zero would be invented).
KpiDelta? spendDelta(List<(String, int)> spendByMonth) {
  if (spendByMonth.length < 2) return null;
  final previous = spendByMonth[spendByMonth.length - 2].$2;
  final latest = spendByMonth.last.$2;
  if (previous <= 0) return null;
  final percent = ((latest - previous) / previous * 100).round();
  return KpiDelta(
    label:
        '${percent >= 0 ? '+' : ''}$percent% vs '
        '${spendByMonth[spendByMonth.length - 2].$1}',
    direction: percent > 0
        ? DeltaDirection.up
        : percent < 0
        ? DeltaDirection.down
        : DeltaDirection.flat,
  );
}
