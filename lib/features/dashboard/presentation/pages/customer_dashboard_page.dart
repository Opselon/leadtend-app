import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/charts.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/dashboard_controller.dart';

class CustomerDashboardPage extends ConsumerWidget {
  const CustomerDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final dashboard = ref.watch(customerDashboardProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(customerDashboardProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PageHeader(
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
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: dashboard.when(
                data: (data) {
                  final analytics = data.analytics;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      KpiGrid(
                        cards: [
                          KpiCard(
                            label: 'Total orders',
                            value: '${analytics.totalOrders}',
                            hint: '${analytics.openOrders} open',
                            icon: Icons.shopping_bag_outlined,
                          ),
                          KpiCard(
                            label: 'Paid',
                            value: Fmt.moneyMinor(analytics.paidSpendMinor),
                            hint: '${analytics.paidOrders} paid orders',
                            icon: Icons.payments_outlined,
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
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (data.orders.isEmpty)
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
                        )
                      else ...[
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
                                    BarPoint(
                                      label: label,
                                      value: minor / 100,
                                    ),
                                ],
                                valueFormatter: (v) => Fmt.moneyUsd(v.round()),
                              ),
                            );
                            final status = SectionCard(
                              title: 'Orders by status',
                              child: DonutChart(
                                slices: [
                                  for (final entry
                                      in analytics.byStatus.entries)
                                    ChartSlice(
                                      label: Fmt.humanize(entry.key),
                                      value: entry.value.toDouble(),
                                      color: statusColorFor(context, entry.key),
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
                        const SizedBox(height: 16),
                        SectionCard(
                          title: 'Plan & work done',
                          subtitle: 'Milestones from your orders, meetings, '
                              'invoices and payments',
                          child: data.timeline.isEmpty
                              ? const Text('No milestones yet.')
                              : Column(
                                  children: [
                                    for (final milestone
                                        in data.timeline.take(12))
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
                                            : StatusChip(
                                                status: milestone.status,
                                              ),
                                      ),
                                  ],
                                ),
                        ),
                      ],
                      if (data.upcoming.isNotEmpty) ...[
                        const SizedBox(height: 16),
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
                                  leading: const Icon(
                                    Icons.event_outlined,
                                  ),
                                  title: Text(
                                    booking.service ?? 'Consultation',
                                  ),
                                  subtitle: Text(
                                    Fmt.dateTime(booking.slotStart),
                                  ),
                                  trailing: StatusChip(status: booking.status),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (data.profile != null &&
                          !data.profile!.readyToOrder) ...[
                        const SizedBox(height: 16),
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
                      ],
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: LoadingState(label: 'Loading your dashboard…'),
                ),
                error: (error, _) => ErrorState(
                  failure: error is Failure
                      ? error
                      : UnknownFailure(error.toString()),
                  onRetry: () => ref.invalidate(customerDashboardProvider),
                ),
              ),
            ),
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

Color statusColorFor(BuildContext context, String status) {
  // Reuse the design-system status palette via a chip-colored lookup.
  return switch (status.toLowerCase()) {
    'paid' || 'completed' || 'accepted' => const Color(0xFF10B981),
    'cancelled' || 'canceled' || 'failed' => const Color(0xFFEF4444),
    'draft' || 'new' => const Color(0xFF38BDF8),
    _ => const Color(0xFFF59E0B),
  };
}
