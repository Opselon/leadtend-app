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
class MyServicesPage extends ConsumerWidget {
  const MyServicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(customerDashboardProvider);
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(customerDashboardProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            title: 'My Services',
            subtitle: 'Services from your own orders and subscriptions',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: dashboard.when(
                loading: () => const SkeletonList(rows: 3, shrinkWrap: true),
                error: (error, _) => ErrorState(
                  failure: error is Failure
                      ? error
                      : UnknownFailure(error.toString()),
                  onRetry: () => ref.invalidate(customerDashboardProvider),
                ),
                data: (cached) {
                  final data = cached.value;
                  final subscriptions = data.billing?.subscriptions ?? const [];
                  if (data.orders.isEmpty &&
                      subscriptions.isEmpty &&
                      !cached.isStale) {
                    return EmptyState(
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
                    );
                  }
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
                      if (subscriptions.isNotEmpty) ...[
                        Text(
                          'Subscriptions',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 10),
                        for (final sub in subscriptions)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Card(
                              child: ListTile(
                                leading: const Icon(Icons.autorenew_outlined),
                                title: Text(
                                  sub.fields.str('plan_name') ??
                                      sub.fields.str('service_name') ??
                                      sub.fields.str('name') ??
                                      'Subscription',
                                ),
                                subtitle: Text(
                                  [
                                    Fmt.humanize(sub.fields.str('status')),
                                    if (sub.fields.date('current_period_end') !=
                                        null)
                                      'Renews ${Fmt.date(sub.fields.date('current_period_end'))}',
                                    if (sub.fields.date('ends_at') != null)
                                      'Ends ${Fmt.date(sub.fields.date('ends_at'))}',
                                  ].join(' · '),
                                ),
                                trailing: StatusChip(
                                  status: sub.fields.str('status'),
                                ),
                                onTap: () => context.go('/billing'),
                              ),
                            ),
                          ),
                        const SizedBox(height: 18),
                      ],
                      Text(
                        'Purchased services',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 10),
                      for (final order in data.orders)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            child: ListTile(
                              leading: const Icon(
                                Icons.workspace_premium_outlined,
                              ),
                              title: Text(order.serviceName),
                              subtitle: Text(
                                [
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
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  StatusChip(status: order.status),
                                  const SizedBox(height: 4),
                                  Text(
                                    Fmt.moneyMinor(
                                      order.totalMinor,
                                      currency: order.currency,
                                    ),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                              onTap: () => context.push('/orders/${order.id}'),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Wrap(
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
