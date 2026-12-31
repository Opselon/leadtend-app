import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';

abstract interface class BillingRepository {
  /// Own billing; may be served stale from the per-account offline
  /// cache (labelled, portal URL never cached) on network failure.
  Future<Result<Cached<Billing>>> billing();

  /// Higher tiers for one of the caller's own subscriptions
  /// (`customer.billing.view`). Never cached: prices and provider
  /// readiness must be live before any action is offered.
  Future<Result<UpgradeOptions>> upgradeOptions(String providerSubscriptionId);

  /// Catalog tiers of [serviceCode] (public plans, already wired in
  /// the services context) as plan-change targets, e.g. downgrades
  /// the upgrade-options list does not carry.
  Future<Result<List<PlanTierOption>>> servicePlanTiers(String serviceCode);

  /// Upgrade own subscription to a strictly higher tier
  /// (`customer.billing.manage`). Server/provider refusals surface
  /// verbatim; success is confirmed by the provider webhook.
  Future<Result<SubscriptionActionResult>> upgradeSubscription({
    required String providerSubscriptionId,
    required String tierKey,
    required ProrationMode proration,
  });

  /// Change own subscription to another catalog tier of the same
  /// service (`customer.billing.manage`), e.g. a downgrade.
  Future<Result<SubscriptionActionResult>> changePlan({
    required String providerSubscriptionId,
    required String serviceCode,
    required String tierKey,
    required ProrationMode proration,
  });

  /// Cancel own subscription (`customer.billing.manage`), at the
  /// end of the billing period by default or immediately.
  Future<Result<SubscriptionActionResult>> cancelSubscription({
    required String providerSubscriptionId,
    required CancelEffectiveFrom effectiveFrom,
  });

  /// Own payments with canonical lifecycle states
  /// (`customer.billing.view`, wave 73). Live only, never cached:
  /// provider payment ids stay out of local storage, and a pending
  /// payment must never be shown stale as settled.
  Future<Result<CustomerPaymentsPage>> payments({
    PaymentLifecycle? status,
    int limit = 20,
    int offset = 0,
  });

  /// Own purchased services (`customer.billing.view`, wave 73):
  /// subscriptions plus paid one-time orders with catalog
  /// titles/prices and the server's upgrade-available flag. Live
  /// only, never cached (provider subscription ids).
  Future<Result<List<PurchasedService>>> purchasedServices();
}
