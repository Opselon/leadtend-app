import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/presentation/controllers/orders_controller.dart';
import 'package:material_ui/material_ui.dart';

class OrdersPage extends ConsumerStatefulWidget {
  const OrdersPage({super.key});

  @override
  ConsumerState<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends ConsumerState<OrdersPage> {
  String _query = '';
  String? _status;

  // Memoized derivation: status extraction + filtering re-run only
  // when the data or the filter actually changes.
  List<Order>? _memoItems;
  String? _memoKey;
  List<String> _memoStatuses = const [];
  List<Order> _memoFiltered = const [];

  ({List<String> statuses, List<Order> filtered}) _derive(List<Order> items) {
    final key = '$_query|$_status';
    if (!identical(_memoItems, items) || _memoKey != key) {
      _memoItems = items;
      _memoKey = key;
      _memoStatuses = <String>{
        for (final order in items)
          if (order.status != null) order.status!,
      }.toList()..sort();
      _memoFiltered = items.where((order) {
        if (_status != null && order.status != _status) return false;
        if (_query.isEmpty) return true;
        final needle = _query.toLowerCase();
        return order.serviceName.toLowerCase().contains(needle) ||
            order.serviceCode.toLowerCase().contains(needle) ||
            order.id.toLowerCase().contains(needle);
      }).toList();
    }
    return (statuses: _memoStatuses, filtered: _memoFiltered);
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider);
    return Column(
      children: [
        const PageHeader(
          eyebrow: 'Customer home',
          title: 'Purchases',
          subtitle: 'Your orders, agreements and payment status',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: PageBody(
            child: Row(
              children: [
                Expanded(
                  child: SearchField(
                    hint: 'Search orders…',
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => context.go('/services'),
                  icon: const Icon(Icons.add),
                  label: const Text('New order'),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: orders.when(
            data: (cached) {
              final page = cached.value;
              final (:statuses, :filtered) = _derive(page.items);
              // Virtualized: header sliver + lazy order cards
              // (previously every order card was built up front).
              return LtRefresh(
                onRefresh: () async => ref.invalidate(ordersProvider),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: PageBody(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (cached.isStale) ...[
                                StaleDataBanner(
                                  fetchedAt: cached.fetchedAt,
                                  onRetry: () => ref.invalidate(ordersProvider),
                                ),
                                const SizedBox(height: 14),
                              ],
                              if (statuses.isNotEmpty)
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      ChoiceChip(
                                        label: const Text('All'),
                                        selected: _status == null,
                                        onSelected: (_) =>
                                            setState(() => _status = null),
                                      ),
                                      for (final status in statuses) ...[
                                        const SizedBox(width: 10),
                                        ChoiceChip(
                                          label: Text(Fmt.humanize(status)),
                                          selected: _status == status,
                                          onSelected: (_) =>
                                              setState(() => _status = status),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 14),
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  filtered.length == page.items.length
                                      ? '${page.items.length} orders'
                                      : '${filtered.length} of '
                                            '${page.items.length} orders',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (filtered.isEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                        sliver: SliverToBoxAdapter(
                          child: PageBody(
                            child: EmptyState(
                              icon: Icons.shopping_bag_outlined,
                              title: page.items.isEmpty
                                  ? 'No orders yet'
                                  : 'No matching orders',
                              message: page.items.isEmpty
                                  ? 'When you order a LeadTend service it '
                                        'will appear here with its agreement '
                                        'and payment status.'
                                  : 'Try a different search or filter.',
                              action: page.items.isEmpty
                                  ? FilledButton.icon(
                                      onPressed: () => context.go('/services'),
                                      icon: const Icon(
                                        Icons.storefront_outlined,
                                      ),
                                      label: const Text('Browse services'),
                                    )
                                  : OutlinedButton.icon(
                                      onPressed: () => setState(() {
                                        _query = '';
                                        _status = null;
                                      }),
                                      icon: const Icon(
                                        Icons.filter_alt_off_outlined,
                                      ),
                                      label: const Text(
                                        'Clear search & filters',
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                        sliver: SliverList.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) => PageBody(
                            child: OrderCard(order: filtered[index]),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
            loading: () => const SkeletonList(),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(ordersProvider),
            ),
          ),
        ),
      ],
    );
  }
}

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    return LtListCard(
      key: Key('order-${order.id}'),
      icon: Icons.shopping_bag_outlined,
      title: order.serviceName,
      subtitle:
          '${Fmt.humanize(order.tierKey)} plan · '
          '${Fmt.date(order.createdAt)}'
          '${order.paymentStatus == null ? '' : ' · Payment ${Fmt.humanize(order.paymentStatus)}'}',
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          PriceText(
            amount: Fmt.moneyMinor(order.totalMinor, currency: order.currency),
          ),
          const SizedBox(height: 4),
          StatusChip(status: order.status),
        ],
      ),
      onTap: () => context.push('/orders/${order.id}'),
    );
  }
}
