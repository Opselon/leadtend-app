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
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(customerDashboardProvider);
        ref.invalidate(customerKpisProvider);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: PageHeader(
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
                const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: LoadingState(label: 'Loading your dashboard…'),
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
                        onTap: capabilities.has(Perm.customerBillingView)
                            ? () => context.go('/billing')
                            : null,
                      ),
                      KpiCard(
                        label: 'Order value',
                        value: Fmt.moneyMinor(analytics.totalSpendMinor),
                        hint: 'Excluding cancelled',
                        icon: Icons.trending_up_outlined,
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
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.receipt_long_outlined),
                        title: Text(
                          'Outstanding balance '
                          '${Fmt.moneyMinor(outstanding)}',
                        ),
                        subtitle: const Text(
                          'Review and settle your invoices.',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/billing'),
                      ),
                    ),
                  ),
                section(
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.go('/my-services'),
                        icon: const Icon(Icons.workspace_premium_outlined),
                        label: const Text('My Services'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/orders'),
                        icon: const Icon(Icons.shopping_bag_outlined),
                        label: const Text('Purchases'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/notifications'),
                        icon: const Icon(Icons.notifications_outlined),
                        label: const Text('Activity'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/my-business'),
                        icon: const Icon(Icons.business_center_outlined),
                        label: const Text('My Business'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/support/chat'),
                        icon: const Icon(Icons.forum_outlined),
                        label: const Text('Support chat'),
                      ),
                      if (capabilities.has(Perm.customerBookingsView) ||
                          capabilities.has(Perm.bookingsView))
                        OutlinedButton.icon(
                          onPressed: () => context.go('/bookings'),
                          icon: const Icon(Icons.event_outlined),
                          label: const Text('Bookings'),
                        ),
                      if (capabilities.has(Perm.customerBillingView))
                        OutlinedButton.icon(
                          onPressed: () => context.go('/billing'),
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: const Text('Billing'),
                        ),
                      if (capabilities.has(Perm.customerProfileView))
                        OutlinedButton.icon(
                          onPressed: () => context.go('/profile'),
                          icon: const Icon(Icons.person_outline),
                          label: const Text('Profile'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/explore'),
                        icon: const Icon(Icons.explore_outlined),
                        label: const Text('Explore & blog'),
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
                      subtitle:
                          'Milestones from your orders, meetings, '
                          'invoices and payments',
                      child: data.timeline.isEmpty
                          ? const Text('No milestones yet.')
                          : Column(
                              children: [
                                for (final milestone in data.timeline.take(12))
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(
                                      child: Icon(
                                        _milestoneIcon(milestone.kind),
                                        size: 18,
                                      ),
                                    ),
                                    title: Text(milestone.title),
                                    subtitle: Text(
                                      '${milestone.detail} · '
                                      '${Fmt.date(milestone.at)}',
                                    ),
                                    trailing: milestone.status == null
                                        ? null
                                        : StatusChip(status: milestone.status),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ],
                if (data.upcoming.isNotEmpty)
                  section(
                    SectionCard(
                      title: 'Upcoming meetings',
                      trailing: TextButton(
                        onPressed: () => context.go('/bookings'),
                        child: const Text('All bookings'),
                      ),
                      child: Column(
                        children: [
                          for (final booking in data.upcoming.take(3))
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.event_outlined),
                              title: Text(booking.service ?? 'Consultation'),
                              subtitle: Text(Fmt.dateTime(booking.slotStart)),
                              trailing: StatusChip(status: booking.status),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (data.profile != null && !data.profile!.readyToOrder)
                  section(
                    SectionCard(
                      title: 'Complete your profile',
                      subtitle: data.profile!.missingEssentialFields
                          .map(Fmt.humanize)
                          .join(', '),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            value: data.profile!.completionPercent / 100,
                            minHeight: 10,
                            borderRadius: BorderRadius.circular(8),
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
          subtitle: ownedCodes.isEmpty
              ? 'Starting points from the published catalog — not yet ordered'
              : 'From the catalog — services you have not ordered yet',
          child: Column(
            children: [
              for (final service in picks)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(service.name),
                  subtitle: Text(service.priceLabel ?? 'See plans'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/services/${service.code}'),
                ),
            ],
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
