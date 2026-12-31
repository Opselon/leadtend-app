import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/billing/presentation/widgets/subscription_manage_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// Own payments with canonical lifecycle states (wave 73,
/// `GET /customer/payments`, `customer.billing.view`). Live only:
/// nothing is cached, a pending payment is never shown as paid,
/// and without the view permission nothing is fetched at all.
class CustomerPaymentsTab extends ConsumerStatefulWidget {
  const CustomerPaymentsTab({super.key, required this.canView});
  final bool canView;

  @override
  ConsumerState<CustomerPaymentsTab> createState() =>
      _CustomerPaymentsTabState();
}

class _CustomerPaymentsTabState extends ConsumerState<CustomerPaymentsTab> {
  PaymentLifecycle? _filter;
  List<CustomerPayment> _items = const [];
  int _total = 0;
  bool _loading = false;
  bool _loadingMore = false;
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    if (widget.canView) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    final result = await ref
        .read(billingRepositoryProvider)
        .payments(status: _filter);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _items = result.valueOrNull?.items ?? const [];
      _total = result.valueOrNull?.total ?? 0;
      _failure = result.failureOrNull;
    });
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    final result = await ref
        .read(billingRepositoryProvider)
        .payments(status: _filter, offset: _items.length);
    if (!mounted) return;
    setState(() {
      _loadingMore = false;
      final page = result.valueOrNull;
      if (page != null) {
        _items = [..._items, ...page.items];
        _total = page.total;
      } else {
        _failure = result.failureOrNull;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canView) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message: 'Your role does not include billing access.',
        compact: true,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _filter == null,
                onSelected: (_) {
                  setState(() => _filter = null);
                  _load();
                },
              ),
              for (final state in PaymentLifecycle.filters) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(Fmt.humanize(state.wireValue)),
                  selected: _filter == state,
                  onSelected: (_) {
                    setState(() => _filter = state);
                    _load();
                  },
                ),
              ],
            ],
          ),
        ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_loading) return const SkeletonList();
    if (_failure != null && _items.isEmpty) {
      return ErrorState(failure: _failure!, onRetry: _load);
    }
    if (_items.isEmpty) {
      return LtRefresh(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyState(
              icon: Icons.payments_outlined,
              title: _filter == null
                  ? 'No payments yet'
                  : 'No ${Fmt.humanize(_filter!.wireValue).toLowerCase()} '
                        'payments',
              message: _filter == null
                  ? 'Payments for your LeadTend orders will appear here '
                        'with their real state.'
                  : 'No payments are in this state right now.',
              compact: true,
            ),
          ],
        ),
      );
    }
    final hasMore = _items.length < _total;
    return LtRefresh(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        itemCount: _items.length + 1,
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Showing ${_items.length} of $_total payments. '
                      'A payment is confirmed only by the provider '
                      'webhook — pending is not paid.',
                      textAlign: TextAlign.center,
                    ),
                    if (hasMore) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _loadingMore ? null : _loadMore,
                        child: Text(_loadingMore ? 'Loading…' : 'Load more'),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }
          final payment = _items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PageBody(
              child: LtListCard(
                icon: Icons.payments_outlined,
                title: payment.planKey == null
                    ? Fmt.humanize(payment.provider)
                    : Fmt.humanize(payment.planKey),
                subtitle: [
                  Fmt.humanize(payment.provider),
                  Fmt.dateTime(payment.createdAt),
                  if (payment.status.isNotEmpty &&
                      payment.status != payment.lifecycle.wireValue)
                    'Provider status: ${Fmt.humanize(payment.status)}',
                ].join(' · '),
                showChevron: false,
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    PriceText(
                      amount: Fmt.moneyMinor(
                        payment.amountMinor,
                        currency: payment.currency,
                      ),
                    ),
                    const SizedBox(height: 4),
                    StatusChip(
                      status: payment.lifecycle == PaymentLifecycle.unknown
                          ? payment.status
                          : payment.lifecycle.wireValue,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Own purchased services (wave 73, `GET /customer/services`,
/// `customer.billing.view`): subscriptions plus paid one-time
/// orders with real catalog titles/prices. When the server flags
/// `upgrade_available`, the action opens the wave-72 manage sheet;
/// without the view permission nothing is fetched.
class PurchasedServicesTab extends ConsumerStatefulWidget {
  const PurchasedServicesTab({
    super.key,
    required this.canView,
    required this.canManage,
  });
  final bool canView;
  final bool canManage;

  @override
  ConsumerState<PurchasedServicesTab> createState() =>
      _PurchasedServicesTabState();
}

class _PurchasedServicesTabState extends ConsumerState<PurchasedServicesTab> {
  List<PurchasedService> _items = const [];
  bool _loading = false;
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    if (widget.canView) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    final result = await ref
        .read(billingRepositoryProvider)
        .purchasedServices();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _items = result.valueOrNull ?? const [];
      _failure = result.failureOrNull;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canView) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message: 'Your role does not include billing access.',
        compact: true,
      );
    }
    if (_loading) return const SkeletonList();
    if (_failure != null) {
      return ErrorState(failure: _failure!, onRetry: _load);
    }
    if (_items.isEmpty) {
      return LtRefresh(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            EmptyState(
              icon: Icons.workspace_premium_outlined,
              title: 'No purchased services yet',
              message:
                  'Subscriptions and paid one-time orders will appear '
                  'here with their real catalog plan and price.',
              compact: true,
            ),
          ],
        ),
      );
    }
    return LtRefresh(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final service = _items[index];
          final canUpgrade =
              service.upgradeAvailable &&
              service.providerSubscriptionId != null;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PageBody(
              child: LtListCard(
                icon: service.isSubscription
                    ? Icons.autorenew_outlined
                    : Icons.workspace_premium_outlined,
                title:
                    service.serviceTitle ??
                    (service.serviceCode == null
                        ? 'Service'
                        : Fmt.humanize(service.serviceCode)),
                subtitle: [
                  if (service.tierName != null) service.tierName!,
                  service.isSubscription ? 'Subscription' : 'One-time order',
                  if (service.provider != null) Fmt.humanize(service.provider),
                  if (service.cancelAt != null)
                    'Cancellation scheduled ${Fmt.date(service.cancelAt)}'
                  else if (service.nextBilledAt != null)
                    'Next billed ${Fmt.date(service.nextBilledAt)}'
                  else if (service.currentPeriodEnd != null)
                    'Renews ${Fmt.date(service.currentPeriodEnd)}',
                  if (service.accessState != null)
                    'Access: ${Fmt.humanize(service.accessState)}',
                  if (service.dunningState != null)
                    'Dunning: ${Fmt.humanize(service.dunningState)}',
                ].join(' · '),
                showChevron: false,
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (service.priceUsd != null)
                      PriceText(
                        amount: Fmt.moneyUsd(service.priceUsd),
                        period: service.billingPeriod == null
                            ? null
                            : '/${Fmt.humanize(service.billingPeriod).toLowerCase()}',
                      ),
                    const SizedBox(height: 4),
                    StatusChip(status: service.status),
                    if (canUpgrade) ...[
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (sheetContext) => SubscriptionManageSheet(
                            subscription: JsonRecord({
                              'provider': service.provider,
                              'provider_subscription_id':
                                  service.providerSubscriptionId,
                              'plan_key': service.tierKey,
                              'status': service.status,
                            }),
                            canView: widget.canView,
                            canManage: widget.canManage,
                          ),
                        ),
                        child: const Text('Upgrade'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
