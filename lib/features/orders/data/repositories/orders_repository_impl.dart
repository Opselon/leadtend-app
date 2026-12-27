import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/orders/data/datasources/orders_remote_datasource.dart';
import 'package:leadtend_app/features/orders/data/models/order_models.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/repositories/orders_repository.dart';

final class OrdersRepositoryImpl implements OrdersRepository {
  const OrdersRepositoryImpl(this._remote);
  final OrdersRemoteDataSource _remote;

  @override
  Future<Result<Page<Order>>> list({int limit = 100, int offset = 0}) async {
    final result = await _remote.list(limit, offset);
    return result.fold((json) => Ok(OrderModels.page(json)), Err.new);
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
}
