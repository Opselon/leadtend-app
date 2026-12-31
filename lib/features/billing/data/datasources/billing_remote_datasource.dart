import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';

final class BillingRemoteDataSource {
  const BillingRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> billing() => _api.getMap('/api/v1/customer/billing');

  static String _subscriptionPath(String providerSubscriptionId, String tail) =>
      '/api/v1/customer/billing/subscriptions/'
      '${Uri.encodeComponent(providerSubscriptionId)}/$tail';

  Future<Result<JsonMap>> upgradeOptions(String providerSubscriptionId) =>
      _api.getMap(_subscriptionPath(providerSubscriptionId, 'upgrade-options'));

  Future<Result<JsonMap>> servicePlans(String serviceCode) => _api.getMap(
    '/api/v1/public/services/${Uri.encodeComponent(serviceCode)}/plans',
  );

  Future<Result<JsonMap>> upgradeSubscription({
    required String providerSubscriptionId,
    required String tierKey,
    required ProrationMode proration,
  }) => _api.postMap(
    _subscriptionPath(providerSubscriptionId, 'upgrade'),
    body: {'tier_key': tierKey, 'proration': proration.wireValue},
  );

  Future<Result<JsonMap>> changePlan({
    required String providerSubscriptionId,
    required String serviceCode,
    required String tierKey,
    required ProrationMode proration,
  }) => _api.postMap(
    _subscriptionPath(providerSubscriptionId, 'plan-change'),
    body: {
      'service_code': serviceCode,
      'tier_key': tierKey,
      'proration': proration.wireValue,
    },
  );

  Future<Result<JsonMap>> cancelSubscription({
    required String providerSubscriptionId,
    required CancelEffectiveFrom effectiveFrom,
  }) => _api.postMap(
    _subscriptionPath(providerSubscriptionId, 'cancel'),
    body: {'effective_from': effectiveFrom.wireValue},
  );
}
