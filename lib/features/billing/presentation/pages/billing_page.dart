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
            title: 'Billing',
            subtitle: 'Invoices, payments and subscriptions',
          ),
          billing.when(
            data: (data) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: PageBody(
                child: KpiGrid(
                  cards: [
                    KpiCard(
                      label: 'Paid total',
                      value: Fmt.moneyMinor(data.paidTotalMinor),
                      icon: Icons.payments_outlined,
                    ),
                    KpiCard(
                      label: 'Outstanding',
                      value: Fmt.moneyMinor(data.outstandingMinor),
                      icon: Icons.receipt_long_outlined,
                    ),
                    KpiCard(
                      label: 'Invoices',
                      value: '${data.invoices.length}',
                      icon: Icons.description_outlined,
                    ),
                    KpiCard(
                      label: 'Subscriptions',
                      value: '${data.subscriptions.length}',
                      icon: Icons.autorenew_outlined,
                    ),
                  ],
                ),
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'Invoices'),
              Tab(text: 'Payments'),
              Tab(text: 'Subscriptions'),
            ],
          ),
          Expanded(
            child: billing.when(
              data: (data) => TabBarView(
                children: [
                  _RecordList(
                    records: data.invoices,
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
                    portalUrl: data.customerPortalUrl,
                  ),
                  _RecordList(
                    records: data.payments,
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
                    records: data.subscriptions,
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
                    portalUrl: data.customerPortalUrl,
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
    required this.records,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.titleOf,
    required this.amountOf,
    required this.subtitleOf,
    this.portalUrl,
  });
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
      return EmptyState(
        icon: Icons.receipt_long_outlined,
        title: emptyTitle,
        message: emptyMessage,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      itemCount: records.length + (portalUrl == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (portalUrl != null && index == records.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse(_absolute(portalUrl!)),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open billing portal'),
            ),
          );
        }
        final record = records[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PageBody(
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                title: Text(titleOf(record)),
                subtitle: Text(subtitleOf(record)),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      amountOf(record),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    StatusChip(status: record.status),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _absolute(String url) =>
      url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';
}
