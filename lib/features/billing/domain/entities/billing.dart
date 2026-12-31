import 'package:leadtend_app/core/domain/json_record.dart';

/// The customer's own billing records (invoices, payments, subscriptions).
final class Billing {
  Billing({
    required this.invoices,
    required this.payments,
    required this.subscriptions,
    this.customerPortalUrl,
  });
  final List<JsonRecord> invoices;
  final List<JsonRecord> payments;
  final List<JsonRecord> subscriptions;
  final String? customerPortalUrl;

  // Cached: dashboard/billing widgets read these several times per
  // build; the fold must not re-run per access.
  late final int paidTotalMinor = payments
      .where(
        (p) =>
            (p.fields.str('status') ?? '') == 'paid' ||
            (p.fields.str('status') ?? '') == 'completed' ||
            (p.fields.str('status') ?? '') == 'succeeded',
      )
      .fold(0, (sum, p) => sum + (p.fields.integer('amount_minor') ?? 0));

  late final int outstandingMinor = invoices
      .where((i) {
        final status = i.fields.str('status') ?? '';
        return status != 'paid' && status != 'void' && status != 'cancelled';
      })
      .fold(0, (sum, i) => sum + (i.fields.integer('total_minor') ?? 0));
}

/// When a cancellation takes effect (server enum, wave 72).
enum CancelEffectiveFrom {
  nextBillingPeriod('next_billing_period'),
  immediately('immediately');

  const CancelEffectiveFrom(this.wireValue);
  final String wireValue;
}

/// Proration timing for upgrade / plan change (server enum).
enum ProrationMode {
  nextPeriod('next_period'),
  immediate('immediate');

  const ProrationMode(this.wireValue);
  final String wireValue;
}

/// One higher tier the caller can upgrade to, priced from the real
/// catalog. [estimatedProratedDueMinor] is an estimate only; the
/// payment provider computes and confirms the final amount by
/// webhook. [providerReady] false means card billing for that tier
/// is not activated yet (catalog sync / provider keys pending).
final class UpgradeOption {
  const UpgradeOption({
    required this.serviceCode,
    required this.tierKey,
    required this.tierName,
    required this.billingPeriod,
    required this.priceUsd,
    required this.currency,
    required this.providerReady,
    this.estimatedProratedDueMinor,
  });
  final String serviceCode;
  final String tierKey;
  final String tierName;
  final String billingPeriod;
  final int priceUsd;
  final String currency;
  final bool providerReady;
  final int? estimatedProratedDueMinor;
}

/// `GET /customer/billing/subscriptions/{id}/upgrade-options`:
/// the caller's own subscription position plus higher tiers.
/// [note] is the server's honest availability note, shown verbatim.
final class UpgradeOptions {
  const UpgradeOptions({
    required this.providerSubscriptionId,
    required this.options,
    required this.note,
    this.serviceCode,
    this.currentTierKey,
    this.currentPriceUsd,
    this.billingPeriod,
    this.currentPeriodStart,
    this.currentPeriodEnd,
  });
  final String providerSubscriptionId;
  final String? serviceCode;
  final String? currentTierKey;
  final int? currentPriceUsd;
  final String? billingPeriod;
  final DateTime? currentPeriodStart;
  final DateTime? currentPeriodEnd;
  final List<UpgradeOption> options;
  final String note;
}

/// One catalog tier usable as a plan-change target (from the public
/// plans list of the subscription's own service).
final class PlanTierOption {
  const PlanTierOption({
    required this.tierKey,
    required this.name,
    this.priceUsd,
    this.billingPeriod,
  });
  final String tierKey;
  final String name;
  final int? priceUsd;
  final String? billingPeriod;
}

/// Server answer to cancel / plan-change / upgrade. The provider
/// webhook is the confirming record; [confirmation] is the server's
/// own wording, shown verbatim — never a client-invented success.
final class SubscriptionActionResult {
  const SubscriptionActionResult({
    this.status,
    this.confirmation,
    this.effectiveFrom,
    this.cancelAt,
    this.alreadyCanceled = false,
  });
  final String? status;
  final String? confirmation;
  final String? effectiveFrom;
  final DateTime? cancelAt;
  final bool alreadyCanceled;
}
