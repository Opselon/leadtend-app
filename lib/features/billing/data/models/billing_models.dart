import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';

abstract final class BillingModels {
  static Billing billing(JsonMap json) => Billing(
    invoices: json.nestedList('invoices').map(JsonRecord.new).toList(),
    payments: json.nestedList('payments').map(JsonRecord.new).toList(),
    subscriptions: json
        .nestedList('subscriptions')
        .map(JsonRecord.new)
        .toList(),
    customerPortalUrl: json.str('customer_portal_url'),
  );

  static UpgradeOptions upgradeOptions(JsonMap json) => UpgradeOptions(
    providerSubscriptionId: json.str('provider_subscription_id') ?? '',
    serviceCode: json.str('service_code'),
    currentTierKey: json.str('current_tier_key'),
    currentPriceUsd: json.integer('current_price_usd'),
    billingPeriod: json.str('billing_period'),
    currentPeriodStart: json.date('current_period_start'),
    currentPeriodEnd: json.date('current_period_end'),
    options: json
        .nestedList('options')
        .map(
          (o) => UpgradeOption(
            serviceCode: o.str('service_code') ?? '',
            tierKey: o.str('tier_key') ?? '',
            tierName: o.str('tier_name') ?? o.str('tier_key') ?? '',
            billingPeriod: o.str('billing_period') ?? '',
            priceUsd: o.integer('price_usd') ?? 0,
            currency: o.str('currency') ?? 'USD',
            providerReady: o.boolean('provider_ready') ?? false,
            estimatedProratedDueMinor: o.integer(
              'estimated_prorated_due_minor',
            ),
          ),
        )
        .where((o) => o.tierKey.isNotEmpty)
        .toList(),
    note: json.str('note') ?? '',
  );

  static List<PlanTierOption> planTiers(JsonMap json) => json
      .nestedList('tiers')
      .map(
        (t) => PlanTierOption(
          tierKey: t.str('tier_key') ?? '',
          name: t.str('name') ?? t.str('tier_key') ?? '',
          priceUsd: t.integer('price_usd'),
          billingPeriod: t.str('billing_period'),
        ),
      )
      .where((t) => t.tierKey.isNotEmpty)
      .toList();

  static SubscriptionActionResult actionResult(JsonMap json) =>
      SubscriptionActionResult(
        status: json.str('status'),
        confirmation: json.str('confirmation'),
        effectiveFrom: json.str('effective_from'),
        cancelAt: json.date('cancel_at'),
        alreadyCanceled: json.boolean('already_canceled') ?? false,
      );
}
