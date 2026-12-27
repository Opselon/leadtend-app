import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';

abstract final class OrderModels {
  static Order order(JsonMap json) {
    // Single-order responses may wrap the record; tolerate both shapes.
    final nested = json.nested('order');
    return Order(JsonRecord(nested.isEmpty ? json : nested));
  }

  static Page<Order> page(JsonMap json) => Page(
        items: json.nestedList('items').map(order).toList(growable: false),
        total: json.integer('total') ?? 0,
        limit: json.integer('limit') ?? 0,
        offset: json.integer('offset') ?? 0,
      );
}
