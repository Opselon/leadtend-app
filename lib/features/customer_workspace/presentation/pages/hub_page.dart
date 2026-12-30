import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/workspace_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/kpi_section.dart';
import 'package:material_ui/material_ui.dart';

/// "My Business" hub: the customer's own CRM in one place —
/// business profile, accounting, inventory, marketing, KPIs and
/// support chat. Bottom navigation stays uncrowded; this hub (plus
/// dashboard shortcuts) is the entry point.
class MyBusinessPage extends ConsumerWidget {
  const MyBusinessPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    final sections = <(IconData, String, String, String)>[
      // Same capability as the route guard: without the view
      // permission there is no tile and the page fetches nothing.
      if (caps.has(Perm.customerOnboardingView))
        (
          Icons.rocket_launch_outlined,
          'Get set up',
          'Verify, claim your business, pick your needs',
          '/my-business/onboarding',
        ),
      (
        Icons.business_outlined,
        'Business profile',
        'Register and complete your business',
        '/my-business/business',
      ),
      // Same capability as the route guard: staff without it must
      // not be offered a link that lands on the forbidden page.
      if (caps.hasBusinesses)
        (
          Icons.storefront_outlined,
          'My businesses',
          'Registration, onboarding and verification',
          '/my-business/businesses',
        ),
      (
        Icons.account_balance_wallet_outlined,
        'Accounting',
        'Income, expenses and summaries',
        '/my-business/accounting',
      ),
      (
        Icons.inventory_2_outlined,
        'Inventory',
        'Stock, low-stock alerts, movements',
        '/my-business/inventory',
      ),
      (
        Icons.campaign_outlined,
        'Marketing',
        'Campaigns, cost per lead, ROI',
        '/my-business/marketing',
      ),
      (
        Icons.receipt_long_outlined,
        'Quotes & invoices',
        'Documents, payments, receipts, refunds',
        '/my-business/documents',
      ),
      (
        Icons.local_shipping_outlined,
        'Purchase & sales orders',
        'Receive and fulfill stock',
        '/my-business/orders',
      ),
      (
        Icons.warehouse_outlined,
        'Warehouses & variants',
        'Multi-warehouse stock, SKU variants',
        '/my-business/warehouses',
      ),
      (
        Icons.people_outline,
        'CRM',
        'Parties, tasks, notes, custom fields',
        '/my-business/crm',
      ),
      (
        Icons.track_changes_outlined,
        'Marketing depth',
        'Segments, content calendar, attribution',
        '/my-business/marketing-depth',
      ),
      (
        Icons.assessment_outlined,
        'Reports',
        'P&L, cash flow, AR/AP, ROI, lead scores',
        '/my-business/reports',
      ),
      (
        Icons.percent_outlined,
        'Tax rates',
        'Rates applied per document line',
        '/my-business/tax-rates',
      ),
      (
        Icons.cloud_upload_outlined,
        'Migrate your business',
        'Import customers, products, accounting',
        '/my-business/migration',
      ),
      (
        Icons.receipt_long_outlined,
        'Contacts & invoices',
        'Customers, suppliers and receivables',
        '/my-business/contacts-invoices',
      ),
      (
        Icons.insights_outlined,
        'KPIs & progress',
        'Health score and business numbers',
        '/my-business/kpis',
      ),
      (
        Icons.support_agent_outlined,
        'Support chat',
        'Message the LeadTend team',
        '/support/chat',
      ),
    ];
    return LtRefresh(
      onRefresh: () async => ref.invalidate(customerKpisProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            eyebrow: 'Customer workspace',
            title: 'My Business',
            subtitle: 'Your own CRM: profile, money, stock and marketing',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    title: 'Workspace',
                    subtitle: 'Every part of your business, one tap away',
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 900
                          ? 3
                          : constraints.maxWidth >= 600
                          ? 2
                          : 1;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          mainAxisExtent: textScaledExtent(context, 112),
                        ),
                        itemCount: sections.length,
                        itemBuilder: (context, i) {
                          final (icon, label, hint, route) = sections[i];
                          final theme = Theme.of(context);
                          return PremiumCard(
                            padding: const EdgeInsets.all(16),
                            onTap: () => context.push(route),
                            child: Row(
                              children: [
                                IconChip(icon: icon, size: 46),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        label,
                                        style: theme.textTheme.titleSmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        hint,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const SectionHeader(
                    title: 'Business KPIs',
                    subtitle: 'Health, money, stock and marketing at a glance',
                  ),
                  const SizedBox(height: 14),
                  const KpiSection(compact: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
