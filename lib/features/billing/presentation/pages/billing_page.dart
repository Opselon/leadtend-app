import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/billing/presentation/controllers/billing_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class BillingPage extends ConsumerWidget {
  const BillingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billing = ref.watch(billingProvider);
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const PageHeader(
            eyebrow: 'Customer home',
            title: 'Billing',
            subtitle: 'Invoices, payments and subscriptions',
          ),
          billing.when(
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
                          value: Fmt.moneyMinor(cached.value.outstandingMinor),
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
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Invoices'),
              Tab(text: 'Payments'),
              Tab(text: 'Subscriptions'),
            ],
          ),
          Expanded(
            child: billing.when(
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
                  _RecordList(
                    icon: Icons.payments_outlined,
                    onRefresh: () async => ref.invalidate(billingProvider),
                    records: cached.value.payments,
                    emptyTitle: 'No payments yet',
                    emptyMessage: 'Completed payments will appear here.',
                    titleOf: (r) =>
                        Fmt.humanize(r.fields.str('provider') ?? 'Payment'),
                    amountOf: (r) => Fmt.moneyMinor(
                      r.fields.integer('amount_minor'),
                      currency: r.fields.str('currency'),
                    ),
                    subtitleOf: (r) => Fmt.dateTime(r.createdAt),
                  ),
                  _RecordList(
                    icon: Icons.autorenew_outlined,
                    onRefresh: () async => ref.invalidate(billingProvider),
                    records: cached.value.subscriptions,
                    emptyTitle: 'No subscriptions',
                    emptyMessage:
                        'Recurring plans will appear here when active.',
                    titleOf: (r) =>
                        r.fields.str('service_name') ??
                        r.fields.str('plan_name') ??
                        'Subscription',
                    amountOf: (r) => Fmt.moneyMinor(
                      r.fields.integer('amount_minor') ??
                          r.fields.integer('total_minor'),
                      currency: r.fields.str('currency'),
                    ),
                    subtitleOf: (r) =>
                        'Renews ${Fmt.date(r.fields.date('current_period_end') ?? r.fields.date('renews_at'))}',
                    portalUrl: cached.value.customerPortalUrl,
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
        ],
      ),
    );
  }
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
