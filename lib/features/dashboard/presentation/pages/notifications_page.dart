import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Activity / notifications center derived honestly from the customer's
/// own real records (orders, invoices, payments, bookings). There is no
/// push-notification endpoint yet — see the tracked issue — so nothing
/// here pretends to be a delivered push.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(customerDashboardProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(customerDashboardProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            title: 'Activity',
            subtitle: 'Updates from your orders, invoices and bookings',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: dashboard.when(
                loading: () => const SkeletonList(rows: 4, shrinkWrap: true),
                error: (error, _) => ErrorState(
                  failure: error is Failure
                      ? error
                      : UnknownFailure(error.toString()),
                  onRetry: () => ref.invalidate(customerDashboardProvider),
                ),
                data: (cached) {
                  final data = cached.value;
                  final outstanding = data.billing?.outstandingMinor ?? 0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (cached.isStale) ...[
                        StaleDataBanner(
                          fetchedAt: cached.fetchedAt,
                          onRetry: () =>
                              ref.invalidate(customerDashboardProvider),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (outstanding > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            child: ListTile(
                              leading: const Icon(Icons.receipt_long_outlined),
                              title: Text(
                                'Outstanding balance '
                                '${Fmt.moneyMinor(outstanding)}',
                              ),
                              subtitle: const Text(
                                'Review your invoices in Billing.',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.go('/billing'),
                            ),
                          ),
                        ),
                      if (data.upcoming.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            child: ListTile(
                              leading: const Icon(Icons.event_outlined),
                              title: Text(
                                'Next meeting '
                                '${Fmt.dateTime(data.upcoming.first.slotStart)}',
                              ),
                              subtitle: Text(
                                data.upcoming.first.service ?? 'Consultation',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.go('/bookings'),
                            ),
                          ),
                        ),
                      if (data.timeline.isEmpty)
                        const EmptyState(
                          icon: Icons.notifications_outlined,
                          title: 'No activity yet',
                          message:
                              'Order, invoice, payment and booking '
                              'updates will appear here.',
                        )
                      else
                        for (final milestone in data.timeline)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  child: Icon(switch (milestone.kind) {
                                    'booking' => Icons.event_outlined,
                                    'invoice' => Icons.receipt_long_outlined,
                                    'payment' => Icons.payments_outlined,
                                    'profile' => Icons.person_outline,
                                    _ => Icons.shopping_bag_outlined,
                                  }, size: 18),
                                ),
                                title: Text(milestone.title),
                                subtitle: Text(
                                  '${milestone.detail} · '
                                  '${Fmt.dateTime(milestone.at)}',
                                ),
                                trailing: milestone.status == null
                                    ? null
                                    : StatusChip(status: milestone.status),
                              ),
                            ),
                          ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
