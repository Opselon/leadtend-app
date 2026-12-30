import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/orders/data/datasources/orders_remote_datasource.dart';
import 'package:leadtend_app/features/orders/data/models/order_models.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/repositories/orders_repository.dart';

/// Only the own-orders list is cached (per account, allowlist
/// projection: status/amounts/dates). Order detail, contract and
/// checkout payloads are live-only and never cached; free-text
/// requirements/refund reasons and contract hashes are excluded.
final class OrdersRepositoryImpl implements OrdersRepository {
  const OrdersRepositoryImpl(this._remote, {this._cache, this._accountId});
  final OrdersRemoteDataSource _remote;
  final OfflineCache? _cache;
  final String? Function()? _accountId;

  static const _cachedFields = {
    'id',
    'service_code',
    'service_name',
    'tier_key',
    'status',
    'payment_status',
    'payment_provider',
    'billing_period',
    'currency',
    'subtotal_minor',
    'total_minor',
    'invoice_id',
    'contract_version',
    'contract_accepted_at',
    'created_at',
    'updated_at',
  };

  @override
  Future<Result<Cached<Page<Order>>>> list({int limit = 100, int offset = 0}) {
    final accountId = _accountId?.call();
    return readThroughCache(
      cache: _cache,
      scope: accountId == null ? null : CacheScope.account(accountId),
      key: 'orders.list.$limit.$offset',
      maxAge: CacheTtl.accountData,
      fetch: () => _remote.list(limit, offset),
      decode: OrderModels.page,
      sanitizeForCache: (json) =>
          projectPageForCache(json, listKey: 'items', fields: _cachedFields),
    );
  }

  @override
  Future<Result<Order>> get(String id) async {
    final result = await _remote.get(id);
    return result.fold((json) => Ok(OrderModels.order(json)), Err.new);
  }

  @override
  Future<Result<Order>> create({
    required String serviceCode,
    required String tierKey,
    List<({String addonKey, int quantity, String? option})> addons = const [],
    Map<String, Object?> customization = const {},
    String? requirements,
    required bool submit,
  }) async {
    final result = await _remote.create({
      'service_code': serviceCode,
      'tier_key': tierKey,
      'addons': [
        for (final addon in addons)
          {
            'addon_key': addon.addonKey,
            'quantity': addon.quantity,
            if (addon.option != null) 'option': addon.option,
          },
      ],
      'customization': customization,
      if (requirements != null && requirements.trim().isNotEmpty)
        'requirements': requirements.trim(),
      'submit': submit,
    });
    return result.fold((json) => Ok(OrderModels.order(json)), Err.new);
  }

  @override
  Future<Result<Order>> update(
    Order order, {
    required String? requirements,
    required Map<String, String> customization,
    required bool submit,
  }) async {
    final result = await _remote.update(order.id, {
      'service_code': order.serviceCode,
      'tier_key': order.tierKey,
      'addons': [
        for (final addon in order.selectedAddons)
          {
            'addon_key': addon.addonKey,
            'quantity': addon.quantity,
            if (addon.option != null) 'option': addon.option,
          },
      ],
      'customization': customization,
      'requirements': (requirements == null || requirements.trim().isEmpty)
          ? null
          : requirements.trim(),
      'submit': submit,
    });
    return result.fold((json) => Ok(OrderModels.order(json)), Err.new);
  }

  @override
  Future<Result<JsonMap>> contract(String id) => _remote.contract(id);

  @override
  Future<Result<Order>> acceptContract(
    String id, {
    required String contractHash,
    required bool acceptAgreement,
    required bool acceptPaymentRefund,
  }) async {
    final result = await _remote.acceptContract(id, {
      'contract_hash': contractHash,
      'accept_agreement': acceptAgreement,
      'accept_payment_refund': acceptPaymentRefund,
    });
    return result.fold((json) => Ok(OrderModels.order(json)), Err.new);
  }

  @override
  Future<Result<CheckoutInfo>> checkout(String id) async {
    final result = await _remote.checkout(id);
    return result.fold((json) => Ok(CheckoutInfo(json)), Err.new);
  }

  @override
  Future<Result<Order>> cancel(String id) async {
    final result = await _remote.cancel(id);
    return result.fold((json) => Ok(OrderModels.order(json)), Err.new);
  }

  @override
  Future<Result<Order>> requestRefund(String id, String reason) async {
    final result = await _remote.requestRefund(id, reason);
    return result.fold((json) => Ok(OrderModels.order(json)), Err.new);
  }

  @override
  Future<Result<JsonRecord>> createInvoice(String id) async {
    final result = await _remote.createInvoice(id);
    return result.fold((json) => Ok(JsonRecord(json)), Err.new);
  }

  @override
  Future<Result<Order>> setStatus(
    String id,
    String status, {
    String? note,
  }) async {
    final result = await _remote.setStatus(id, {
      'status': status,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    return result.fold((json) => Ok(OrderModels.order(json)), Err.new);
  }
}
