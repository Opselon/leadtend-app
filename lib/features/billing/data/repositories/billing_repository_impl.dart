import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/billing/data/datasources/billing_remote_datasource.dart';
import 'package:leadtend_app/features/billing/data/models/billing_models.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/billing/domain/repositories/billing_repository.dart';

/// Own billing summary, cached per account with an allowlist projection:
/// amounts/statuses/dates only. The customer-portal URL and any other
/// link or free-text field never reaches local storage.
final class BillingRepositoryImpl implements BillingRepository {
  const BillingRepositoryImpl(this._remote, {this._cache, this._accountId});
  final BillingRemoteDataSource _remote;
  final OfflineCache? _cache;
  final String? Function()? _accountId;

  static const _invoiceFields = {
    'id',
    'number',
    'status',
    'currency',
    'total_minor',
    'amount_minor',
    'issue_date',
    'due_date',
    'due_at',
    'paid_at',
    'created_at',
    'updated_at',
  };
  static const _paymentFields = {
    'id',
    'status',
    'currency',
    'amount_minor',
    'provider',
    'payment_provider',
    'paid_at',
    'completed_at',
    'created_at',
    'updated_at',
  };
  static const _subscriptionFields = {
    'id',
    'status',
    'plan_name',
    'service_name',
    'name',
    'currency',
    'amount_minor',
    'total_minor',
    'billing_period',
    'current_period_end',
    'renews_at',
    'ends_at',
    'created_at',
    'updated_at',
  };

  static JsonMap _sanitize(JsonMap json) => {
    'invoices': projectPageForCache(
      json,
      listKey: 'invoices',
      fields: _invoiceFields,
    )['invoices'],
    'payments': projectPageForCache(
      json,
      listKey: 'payments',
      fields: _paymentFields,
    )['payments'],
    'subscriptions': projectPageForCache(
      json,
      listKey: 'subscriptions',
      fields: _subscriptionFields,
    )['subscriptions'],
    // customer_portal_url intentionally dropped: never cached.
  };

  @override
  Future<Result<Cached<Billing>>> billing() {
    final accountId = _accountId?.call();
    return readThroughCache(
      cache: _cache,
      scope: accountId == null ? null : CacheScope.account(accountId),
      key: 'billing.summary',
      maxAge: CacheTtl.accountData,
      fetch: _remote.billing,
      decode: BillingModels.billing,
      sanitizeForCache: _sanitize,
    );
  }

  // Wave 72 subscription actions: live only, never cached. The
  // provider subscription id is deliberately absent from the cache
  // allowlist above, so stale billing never offers an action.

  @override
  Future<Result<UpgradeOptions>> upgradeOptions(
    String providerSubscriptionId,
  ) async {
    final result = await _remote.upgradeOptions(providerSubscriptionId);
    return result.fold(
      (json) => Ok(BillingModels.upgradeOptions(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<PlanTierOption>>> servicePlanTiers(
    String serviceCode,
  ) async {
    final result = await _remote.servicePlans(serviceCode);
    return result.fold((json) => Ok(BillingModels.planTiers(json)), Err.new);
  }

  @override
  Future<Result<SubscriptionActionResult>> upgradeSubscription({
    required String providerSubscriptionId,
    required String tierKey,
    required ProrationMode proration,
  }) async {
    final result = await _remote.upgradeSubscription(
      providerSubscriptionId: providerSubscriptionId,
      tierKey: tierKey,
      proration: proration,
    );
    return result.fold((json) => Ok(BillingModels.actionResult(json)), Err.new);
  }

  @override
  Future<Result<SubscriptionActionResult>> changePlan({
    required String providerSubscriptionId,
    required String serviceCode,
    required String tierKey,
    required ProrationMode proration,
  }) async {
    final result = await _remote.changePlan(
      providerSubscriptionId: providerSubscriptionId,
      serviceCode: serviceCode,
      tierKey: tierKey,
      proration: proration,
    );
    return result.fold((json) => Ok(BillingModels.actionResult(json)), Err.new);
  }

  @override
  Future<Result<SubscriptionActionResult>> cancelSubscription({
    required String providerSubscriptionId,
    required CancelEffectiveFrom effectiveFrom,
  }) async {
    final result = await _remote.cancelSubscription(
      providerSubscriptionId: providerSubscriptionId,
      effectiveFrom: effectiveFrom,
    );
    return result.fold((json) => Ok(BillingModels.actionResult(json)), Err.new);
  }

  @override
  Future<Result<CustomerPaymentsPage>> payments({
    PaymentLifecycle? status,
    int limit = 20,
    int offset = 0,
  }) async {
    final result = await _remote.payments(
      status: status,
      limit: limit,
      offset: offset,
    );
    return result.fold((json) => Ok(BillingModels.paymentsPage(json)), Err.new);
  }

  @override
  Future<Result<List<PurchasedService>>> purchasedServices() async {
    final result = await _remote.purchasedServices();
    return result.fold(
      (json) => Ok(BillingModels.purchasedServices(json)),
      Err.new,
    );
  }
}
