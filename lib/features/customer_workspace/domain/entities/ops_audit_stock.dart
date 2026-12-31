import 'package:leadtend_app/core/domain/json_record.dart';

/// Warehouse stock adjustments + the append-only ops audit trail
/// (backend ADR 0057, `customer_crm/ops_stock.rs` +
/// `ops_reports.rs`). Pure Dart; semantics mirror the real
/// handlers, verified in the private backend:
///
/// - POST /customer/ops/stock-adjustments needs
///   `customer.inventory.manage` (no step-up). The DTO
///   `StockAdjustmentInput` denies unknown fields. `delta` is
///   signed and non-zero (allocation must be positive: it moves
///   previously unallocated quantity into a warehouse without
///   changing the item total); the resulting item and warehouse
///   levels may not go negative. Non-allocation movements also
///   post a linked accounting entry valued at unit cost in the
///   same transaction. Warehouse and variant must belong to the
///   caller / the item; every row is owner-scoped.
/// - GET /customer/ops/audit-events needs `customer.crm.view`.
///   Owner-scoped, newest first, `kind` filters `entity_kind`,
///   limit clamps server-side (default 50, max 100).
const stockMovementKinds = <String>[
  'adjustment',
  'count',
  'transfer',
  'allocation',
];

/// Entity kinds the backend actually writes to the audit trail
/// (document status/payments, trade orders, stock adjustments).
const opsAuditEntityKinds = <String>[
  'document',
  'trade_order',
  'inventory_item',
];

final class StockAdjustmentDraft {
  const StockAdjustmentDraft({
    required this.itemId,
    required this.warehouseId,
    required this.delta,
    this.variantId,
    this.movementKind = 'adjustment',
    this.reason = '',
  });

  final String itemId;
  final String warehouseId;
  final String? variantId;

  /// Signed quantity change; fractional units are allowed (the
  /// server rounds levels to 3 decimals).
  final double delta;
  final String movementKind;
  final String reason;

  /// Mirrors backend validation; the server stays the boundary
  /// and its refusals are shown verbatim.
  String? validate() {
    if (itemId.isEmpty) return 'Choose an item.';
    if (warehouseId.isEmpty) return 'Choose a warehouse.';
    if (!stockMovementKinds.contains(movementKind)) {
      return 'Movement kind must be adjustment, count, transfer '
          'or allocation.';
    }
    if (!delta.isFinite || delta == 0) {
      return 'Quantity change must be non-zero.';
    }
    if (movementKind == 'allocation' && delta < 0) {
      return 'Allocation moves unallocated stock into a '
          'warehouse, so the quantity must be positive.';
    }
    if (reason.trim().length > 300) return 'Reason is too long.';
    return null;
  }

  /// Exactly the `StockAdjustmentInput` keys; optional fields
  /// are omitted rather than sent as nulls.
  JsonMap toInputJson() => {
    'item_id': itemId,
    'warehouse_id': warehouseId,
    'delta': delta,
    'movement_kind': movementKind,
    if (variantId != null && variantId!.isNotEmpty) 'variant_id': variantId,
    if (reason.trim().isNotEmpty) 'reason': reason.trim(),
  };
}

/// Server-confirmed result of a stock adjustment. Figures are
/// null when the server did not send them — unknown is never
/// rendered as zero.
final class StockAdjustmentResult {
  const StockAdjustmentResult({
    this.itemId,
    this.warehouseId,
    this.variantId,
    this.delta,
    this.quantityAfter,
    this.movementKind,
  });

  factory StockAdjustmentResult.fromJson(JsonMap json) => StockAdjustmentResult(
    itemId: json.str('item_id'),
    warehouseId: json.str('warehouse_id'),
    variantId: json.str('variant_id'),
    delta: json.decimal('delta'),
    quantityAfter: json.decimal('quantity_after'),
    movementKind: json.str('movement_kind'),
  );

  final String? itemId;
  final String? warehouseId;
  final String? variantId;
  final double? delta;
  final double? quantityAfter;
  final String? movementKind;
}

/// One append-only audit event for the customer's own ops data.
final class OpsAuditEvent {
  const OpsAuditEvent({
    required this.id,
    required this.entityKind,
    required this.action,
    this.entityId,
    this.detail = const {},
    this.createdAt,
  });

  factory OpsAuditEvent.fromJson(JsonMap json) => OpsAuditEvent(
    id: json.str('id') ?? '',
    entityKind: json.str('entity_kind') ?? '',
    entityId: json.str('entity_id'),
    action: json.str('action') ?? '',
    detail: json.nested('detail'),
    createdAt: json.str('created_at'),
  );

  final String id;
  final String entityKind;
  final String? entityId;
  final String action;
  final JsonMap detail;
  final String? createdAt;

  /// Human-readable detail pairs straight from the server
  /// payload (ids shortened, numbers verbatim); empty when the
  /// server sent no detail — nothing is invented.
  List<(String, String)> get detailPairs {
    final pairs = <(String, String)>[];
    for (final entry in detail.entries) {
      final value = entry.value;
      if (value == null) continue;
      final text = value is String && value.length > 13
          ? '${value.substring(0, 8)}…'
          : value.toString();
      pairs.add((entry.key.replaceAll('_', ' '), text));
    }
    return pairs;
  }
}
