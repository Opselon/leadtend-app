import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/billing/presentation/controllers/billing_controller.dart';
import 'package:leadtend_app/features/billing/presentation/widgets/billing_history_tabs.dart';
import 'package:leadtend_app/features/billing/presentation/widgets/subscription_manage_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class BillingPage extends ConsumerWidget {
  const BillingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billing = ref.watch(billingProvider);
    final capabilities = ref.watch(capabilitiesProvider);
    final canView = capabilities.has(Perm.customerBillingView);
    final canManage = capabilities.has(Perm.customerBillingManage);
    // NestedScrollView, not a fixed Column: at 2.0x text on a
    // 360dp phone the header plus KPI grid alone exceed the
    // viewport height and the Column overflowed by 140px
    // (measured). The header scrolls away; the tab bar pins.
    return DefaultTabController(
      length: 4,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          const SliverToBoxAdapter(
            child: PageHeader(
              eyebrow: 'Customer home',
              title: 'Billing',
              subtitle: 'Invoices, payments, services and subscriptions',
            ),
          ),
          SliverToBoxAdapter(
            child: billing.when(
              data: (cached) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: PageBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (cached.isStale) ...[
                        StaleDataBanner(
                          fetchedAt: cached.fetchedAt,
                          onRetry: () => ref.invalidate(billingProvider),
                        ),
                        const SizedBox(height: 12),
                      ],
                      KpiGrid(
                        cards: [
                          KpiCard(
                            label: 'Paid total',
                            value: Fmt.moneyMinor(cached.value.paidTotalMinor),
                            hint:
                                '${cached.value.payments.length} '
                                '${cached.value.payments.length == 1 ? 'payment' : 'payments'} recorded',
                            icon: Icons.payments_outlined,
                          ),
                          KpiCard(
                            label: 'Outstanding',
                            value: Fmt.moneyMinor(
                              cached.value.outstandingMinor,
                            ),
                            hint: cached.value.outstandingMinor > 0
                                ? 'Invoices awaiting payment'
                                : 'Nothing outstanding',
                            icon: Icons.receipt_long_outlined,
                            delta: cached.value.outstandingMinor > 0
                                ? const KpiDelta(
                                    label: 'Action needed',
                                    direction: DeltaDirection.down,
                                  )
                                : const KpiDelta(
                                    label: 'All settled',
                                    direction: DeltaDirection.flat,
                                  ),
                          ),
                          KpiCard(
                            label: 'Invoices',
                            value: '${cached.value.invoices.length}',
                            hint:
                                '${cached.value.invoices.where((r) => (r.status ?? '').toLowerCase() == 'paid').length} paid',
                            icon: Icons.description_outlined,
                          ),
                          KpiCard(
                            label: 'Subscriptions',
                            value: '${cached.value.subscriptions.length}',
                            hint: cached.value.subscriptions.isEmpty
                                ? 'No recurring plans'
                                : 'Recurring plans',
                            icon: Icons.autorenew_outlined,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              loading: () => const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: PageBody(child: SkeletonKpiGrid()),
              ),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _BillingTabBarDelegate(
              textScale: MediaQuery.textScalerOf(context).scale(1),
              tabBar: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(text: 'Invoices'),
                  Tab(text: 'Payments'),
                  Tab(text: 'Services'),
                  Tab(text: 'Subscriptions'),
                ],
              ),
            ),
          ),
        ],
        body: billing.when(
          data: (cached) => TabBarView(
            children: [
              _RecordList(
                icon: Icons.description_outlined,
                onRefresh: () async => ref.invalidate(billingProvider),
                records: cached.value.invoices,
                emptyTitle: 'No invoices yet',
                emptyMessage: 'Invoices for your orders will appear here.',
                titleOf: (r) =>
                    'Invoice ${r.fields.str('number') ?? r.id}'.trim(),
                amountOf: (r) => Fmt.moneyMinor(
                  r.fields.integer('total_minor'),
                  currency: r.fields.str('currency'),
                ),
                subtitleOf: (r) =>
                    'Issued ${Fmt.date(r.fields.date('issue_date') ?? r.createdAt)}'
                    '${r.fields.date('due_date') == null ? '' : ' · Due ${Fmt.date(r.fields.date('due_date'))}'}',
                portalUrl: cached.value.customerPortalUrl,
              ),
              //: typed lifecycle payments + purchased
              // services, live only, gated on
              // customer.billing.view (zero fetches without it).
              CustomerPaymentsTab(canView: canView),
              PurchasedServicesTab(canView: canView, canManage: canManage),
              _SubscriptionList(
                records: cached.value.subscriptions,
                isStale: cached.isStale,
                portalUrl: cached.value.customerPortalUrl,
                onRefresh: () async => ref.invalidate(billingProvider),
              ),
            ],
          ),
          loading: () => const SkeletonList(),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(billingProvider),
          ),
        ),
      ),
    );
  }
}

/// Pinned tab bar for the billing NestedScrollView. Height grows
/// with the text scale so tab labels are never clipped.
class _BillingTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _BillingTabBarDelegate({required this.tabBar, required this.textScale});
  final TabBar tabBar;
  final double textScale;

  double get _extent =>
      tabBar.preferredSize.height * (1 + (textScale - 1).clamp(0, 1));

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final height = _extent;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SizedBox(height: height, child: tabBar),
    );
  }

  @override
  bool shouldRebuild(_BillingTabBarDelegate oldDelegate) =>
      oldDelegate.tabBar != tabBar || oldDelegate.textScale != textScale;
}

class _RecordList extends StatelessWidget {
  const _RecordList({
    required this.icon,
    required this.onRefresh,
    required this.records,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.titleOf,
    required this.amountOf,
    required this.subtitleOf,
    this.portalUrl,
  });
  final IconData icon;
  final Future<void> Function() onRefresh;
  final List<JsonRecord> records;
  final String emptyTitle;
  final String emptyMessage;
  final String Function(JsonRecord) titleOf;
  final String Function(JsonRecord) amountOf;
  final String Function(JsonRecord) subtitleOf;
  final String? portalUrl;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      // Scrollable even when empty so pull-to-refresh still works.
      return LtRefresh(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyState(
              icon: icon,
              title: emptyTitle,
              message: emptyMessage,
              compact: true,
            ),
          ],
        ),
      );
    }
    return LtRefresh(
      onRefresh: onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        itemCount: records.length + (portalUrl == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (portalUrl != null && index == records.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PageBody(
                child: OutlinedButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse(_absolute(portalUrl!)),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open billing portal'),
                ),
              ),
            );
          }
          final record = records[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PageBody(
              child: LtListCard(
                icon: icon,
                title: titleOf(record),
                subtitle: subtitleOf(record),
                showChevron: false,
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    PriceText(amount: amountOf(record)),
                    const SizedBox(height: 4),
                    StatusChip(status: record.status),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _absolute(String url) =>
      url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';
}

/// Own subscriptions with a Manage action. The action is
/// offered only on live (non-stale) data carrying a provider
/// subscription id and only with `customer.billing.view`; the
/// sheet itself gates every mutation on
/// `customer.billing.manage`. Stale cached records never carry the
/// provider id (cache allowlist), so no action can start offline.
class _SubscriptionList extends ConsumerWidget {
  const _SubscriptionList({
    required this.records,
    required this.isStale,
    required this.onRefresh,
    this.portalUrl,
  });
  final List<JsonRecord> records;
  final bool isStale;
  final Future<void> Function() onRefresh;
  final String? portalUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canView = capabilities.has(Perm.customerBillingView);
    final canManage = capabilities.has(Perm.customerBillingManage);
    if (records.isEmpty) {
      return LtRefresh(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            EmptyState(
              icon: Icons.autorenew_outlined,
              title: 'No subscriptions',
              message: 'Recurring plans will appear here when active.',
              compact: true,
            ),
          ],
        ),
      );
    }
    return LtRefresh(
      onRefresh: onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        itemCount: records.length + (portalUrl == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (portalUrl != null && index == records.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PageBody(
                child: OutlinedButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse(_absolute(portalUrl!)),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open billing portal'),
                ),
              ),
            );
          }
          final record = records[index];
          final providerId = record.fields.str('provider_subscription_id');
          final showManage = !isStale && canView && providerId != null;
          final cancelAt = record.fields.date('cancel_at');
          final periodEnd =
              record.fields.date('current_period_end') ??
              record.fields.date('renews_at');
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PageBody(
              child: LtListCard(
                icon: Icons.autorenew_outlined,
                title:
                    record.fields.str('service_name') ??
                    record.fields.str('plan_name') ??
                    (record.fields.str('plan_key') == null
                        ? 'Subscription'
                        : Fmt.humanize(record.fields.str('plan_key'))),
                subtitle: [
                  if (record.fields.str('provider') != null)
                    Fmt.humanize(record.fields.str('provider')),
                  if (cancelAt != null)
                    'Cancellation scheduled ${Fmt.date(cancelAt)}'
                  else if (periodEnd != null)
                    'Renews ${Fmt.date(periodEnd)}',
                ].join(' · '),
                showChevron: false,
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StatusChip(status: record.status),
                    if (showManage) ...[
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (sheetContext) => SubscriptionManageSheet(
                            subscription: record,
                            canView: canView,
                            canManage: canManage,
                          ),
                        ),
                        child: const Text('Manage'),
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

  String _absolute(String url) =>
      url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';
}
