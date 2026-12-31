import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/ops_audit_stock.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/ops_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/workspace_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Wave 79: warehouse stock adjustments (POST
/// /customer/ops/stock-adjustments, `customer.inventory.manage`)
/// and the append-only ops audit trail (GET
/// /customer/ops/audit-events, `customer.crm.view`). Exact
/// backend keys gate every fetch: without the view key nothing
/// is loaded, even with the manage key. Figures are live-only,
/// never cached; refresh happens only after the server confirms.

String _qty(double? value) {
  if (value == null) return '—';
  return value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}

class _LockedCard extends StatelessWidget {
  const _LockedCard({required this.section, required this.permission});
  final String section;
  final String permission;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: SectionCard(
        title: section,
        child: EmptyState(
          icon: Icons.lock_outline,
          title: 'Not available for your account',
          message:
              'This section needs the $permission permission, which '
              'your session does not hold. Nothing was loaded.',
        ),
      ),
    );
  }
}

/// Adjust stock in one warehouse (optionally one variant).
class StockAdjustmentTab extends ConsumerStatefulWidget {
  const StockAdjustmentTab({super.key});

  @override
  ConsumerState<StockAdjustmentTab> createState() => _StockAdjustmentTabState();
}

class _StockAdjustmentTabState extends ConsumerState<StockAdjustmentTab> {
  final _delta = TextEditingController();
  final _reason = TextEditingController();
  String? _itemId;
  String? _warehouseId;
  String? _variantId;
  String _kind = 'adjustment';
  bool _saving = false;
  String? _error;
  String? _confirmed;

  @override
  void dispose() {
    _delta.dispose();
    _reason.dispose();
    super.dispose();
  }

  static const _kindHelp = <String, String>{
    'adjustment': 'Correct the warehouse level up or down.',
    'count': 'Record a physical count correction.',
    'transfer': 'Move stock in or out of this warehouse.',
    'allocation':
        'Move previously unallocated quantity into this '
        'warehouse; the item total does not change.',
  };

  Future<void> _submit(
    List<JsonMap> items,
    List<JsonMap> warehouses,
    List<JsonMap> variants,
  ) async {
    final delta = double.tryParse(_delta.text.trim());
    final draft = StockAdjustmentDraft(
      itemId: _itemId ?? '',
      warehouseId: _warehouseId ?? '',
      variantId: _variantId,
      delta: delta ?? 0,
      movementKind: _kind,
      reason: _reason.text,
    );
    final problem = delta == null
        ? 'Enter a signed quantity, for example 5 or -2.5.'
        : draft.validate();
    if (problem != null) {
      setState(() {
        _error = problem;
        _confirmed = null;
      });
      return;
    }
    String nameOf(List<JsonMap> rows, String? id) {
      for (final row in rows) {
        if (row.str('id') == id) return row.str('name') ?? 'Record';
      }
      return 'Record';
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apply stock adjustment?'),
        content: Text(
          '${Fmt.humanize(_kind)}: ${_qty(delta)} units of '
          '"${nameOf(items, _itemId)}" in '
          '"${nameOf(warehouses, _warehouseId)}"'
          '${_variantId == null ? '' : ' (variant ${nameOf(variants, _variantId)})'}.'
          '${_kind == 'allocation' ? '' : ' A linked accounting entry valued at unit cost is posted in the same step.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apply adjustment'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
      _confirmed = null;
    });
    final result = await ref.read(opsRepositoryProvider).stockAdjustment(draft);
    if (!mounted) return;
    result.fold(
      (applied) {
        // Refresh only after server confirmation.
        ref.invalidate(opsListProvider);
        ref.invalidate(inventoryItemsProvider);
        ref.invalidate(inventorySummaryProvider);
        setState(() {
          _saving = false;
          _confirmed =
              'Adjustment applied. Item quantity is now '
              '${_qty(applied.quantityAfter)}.';
          _delta.clear();
          _reason.clear();
        });
      },
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.customerInventoryView)) {
      return const _LockedCard(
        section: 'Adjust stock',
        permission: Perm.customerInventoryView,
      );
    }
    final canManage = caps.has(Perm.customerInventoryManage);
    final items = ref.watch(opsItemsProvider);
    final warehouses = ref.watch(
      opsListProvider((resource: 'warehouses', query: '', kind: null)),
    );
    final variants = ref.watch(
      opsListProvider((resource: 'variants', query: '', kind: null)),
    );
    final loading =
        items.isLoading || warehouses.isLoading || variants.isLoading;
    final loadError = items.error ?? warehouses.error ?? variants.error;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      children: [
        SectionCard(
          title: 'Adjust stock',
          subtitle:
              'Signed quantity change in one warehouse. Levels '
              'cannot go below zero; the server confirms the '
              'result before anything refreshes.',
          child: loading
              ? const SkeletonList(rows: 3, shrinkWrap: true)
              : loadError != null
              ? WorkspaceUnavailable(
                  section: 'Stock adjustment',
                  failure: asFailure(
                    loadError,
                    'Could not load items and warehouses.',
                  ),
                  onRetry: () {
                    ref.invalidate(opsItemsProvider);
                    ref.invalidate(opsListProvider);
                  },
                )
              : _form(
                  context,
                  canManage: canManage,
                  items: items.value ?? const [],
                  warehouses: warehouses.value ?? const [],
                  variants: variants.value ?? const [],
                ),
        ),
      ],
    );
  }

  Widget _form(
    BuildContext context, {
    required bool canManage,
    required List<JsonMap> items,
    required List<JsonMap> warehouses,
    required List<JsonMap> variants,
  }) {
    if (items.isEmpty || warehouses.isEmpty) {
      return EmptyState(
        icon: Icons.warehouse_outlined,
        title: items.isEmpty ? 'No items yet' : 'No warehouses yet',
        message: items.isEmpty
            ? 'Add an inventory item first, then adjust its '
                  'warehouse stock here.'
            : 'Create a warehouse in the Warehouses tab first, '
                  'then adjust stock into it here.',
      );
    }
    final itemVariants = [
      for (final variant in variants)
        if (variant.str('item_id') == _itemId) variant,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canManage) ...[
          const NoticeBanner(
            message:
                'Your session can view inventory but not adjust '
                'stock (customer.inventory.manage).',
          ),
          const SizedBox(height: 16),
        ],
        if (_error != null) ...[
          NoticeBanner(message: _error!, isError: true),
          const SizedBox(height: 16),
        ],
        if (_confirmed != null) ...[
          NoticeBanner(message: _confirmed!),
          const SizedBox(height: 16),
        ],
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _itemId,
          decoration: const InputDecoration(labelText: 'Item *'),
          items: [
            for (final item in items)
              DropdownMenuItem(
                value: item.str('id'),
                child: Text(
                  '${item.str('name') ?? 'Item'}'
                  '${item.str('sku') == null ? '' : ' · SKU ${item.str('sku')}'}'
                  ' · ${_qty(item.decimal('quantity'))} '
                  '${item.str('unit') ?? ''}',
                ),
              ),
          ],
          onChanged: canManage
              ? (value) => setState(() {
                  _itemId = value;
                  _variantId = null;
                })
              : null,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _warehouseId,
          decoration: const InputDecoration(labelText: 'Warehouse *'),
          items: [
            for (final warehouse in warehouses)
              DropdownMenuItem(
                value: warehouse.str('id'),
                child: Text(warehouse.str('name') ?? 'Warehouse'),
              ),
          ],
          onChanged: canManage
              ? (value) => setState(() => _warehouseId = value)
              : null,
        ),
        if (itemVariants.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            isExpanded: true,
            initialValue: _variantId,
            decoration: const InputDecoration(labelText: 'Variant (optional)'),
            items: [
              const DropdownMenuItem<String?>(child: Text('No variant')),
              for (final variant in itemVariants)
                DropdownMenuItem<String?>(
                  value: variant.str('id'),
                  child: Text(
                    '${variant.str('name') ?? 'Variant'}'
                    '${variant.str('sku') == null ? '' : ' · SKU ${variant.str('sku')}'}',
                  ),
                ),
            ],
            onChanged: canManage
                ? (value) => setState(() => _variantId = value)
                : null,
          ),
        ],
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _kind,
          decoration: InputDecoration(
            labelText: 'Movement kind *',
            helperText: _kindHelp[_kind],
          ),
          items: [
            for (final kind in stockMovementKinds)
              DropdownMenuItem(value: kind, child: Text(Fmt.humanize(kind))),
          ],
          onChanged: canManage
              ? (value) => setState(() => _kind = value ?? 'adjustment')
              : null,
        ),
        const SizedBox(height: 12),
        WorkspaceField(
          controller: _delta,
          label: 'Quantity change *',
          hint: _kind == 'allocation' ? 'e.g. 10' : 'e.g. 5 or -2.5',
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
        ),
        const SizedBox(height: 12),
        WorkspaceField(
          controller: _reason,
          label: 'Reason',
          hint: 'Delivery, damage, recount… (max 300 characters)',
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: !canManage || _saving
              ? null
              : () => _submit(items, warehouses, variants),
          icon: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.tune_outlined),
          label: Text(_saving ? 'Applying…' : 'Apply adjustment'),
        ),
      ],
    );
  }
}

/// Append-only audit trail of the customer's own ops records.
class OpsAuditTrailTab extends ConsumerStatefulWidget {
  const OpsAuditTrailTab({super.key});

  @override
  ConsumerState<OpsAuditTrailTab> createState() => _OpsAuditTrailTabState();
}

class _OpsAuditTrailTabState extends ConsumerState<OpsAuditTrailTab> {
  String? _kind;
  List<OpsAuditEvent> _events = const [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      if (ref.read(capabilitiesProvider).has(Perm.customerCrmView)) {
        _load(reset: true);
      } else {
        setState(() => _loading = false);
      }
    });
  }

  Future<void> _load({required bool reset}) async {
    setState(() {
      if (reset) {
        _loading = true;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    final result = await ref
        .read(opsRepositoryProvider)
        .auditEvents(kind: _kind, offset: reset ? 0 : _events.length);
    if (!mounted) return;
    result.fold(
      (page) => setState(() {
        _events = reset ? page.items : [..._events, ...page.items];
        _total = page.total;
        _loading = false;
        _loadingMore = false;
      }),
      (failure) => setState(() {
        _loading = false;
        _loadingMore = false;
        if (reset && _events.isEmpty) {
          _error = failure;
        } else {
          // Keep what is shown; load-more stays for a retry.
          showSnack(context, failure.message);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.customerCrmView)) {
      return const _LockedCard(
        section: 'Audit trail',
        permission: Perm.customerCrmView,
      );
    }
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            ChoiceChip(
              label: const Text('All records'),
              selected: _kind == null,
              onSelected: (_) {
                setState(() => _kind = null);
                _load(reset: true);
              },
            ),
            for (final kind in opsAuditEntityKinds)
              ChoiceChip(
                label: Text(Fmt.humanize(kind)),
                selected: _kind == kind,
                onSelected: (_) {
                  setState(() => _kind = kind);
                  _load(reset: true);
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          const SkeletonList(rows: 4, shrinkWrap: true)
        else if (_error != null)
          WorkspaceUnavailable(
            section: 'Audit trail',
            failure: asFailure(_error!, 'Could not load the audit trail.'),
            onRetry: () => _load(reset: true),
          )
        else if (_events.isEmpty)
          const EmptyState(
            icon: Icons.fact_check_outlined,
            title: 'No audit events yet',
            message:
                'Document, order and stock-adjustment changes '
                'to your own records will appear here, newest '
                'first. This trail is append-only.',
          )
        else ...[
          Text(
            'Showing ${_events.length} of $_total events',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          for (final event in _events)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.fact_check_outlined),
                title: Text(
                  '${Fmt.humanize(event.entityKind)} · '
                  '${Fmt.humanize(event.action)}',
                ),
                subtitle: Text(
                  [
                    Fmt.dateTime(
                      event.createdAt == null
                          ? null
                          : DateTime.tryParse(event.createdAt!)?.toLocal(),
                    ),
                    for (final (key, value) in event.detailPairs)
                      '${Fmt.humanize(key)}: $value',
                  ].join('\n'),
                ),
              ),
            ),
          if (_events.length < _total)
            OutlinedButton.icon(
              onPressed: _loadingMore ? null : () => _load(reset: false),
              icon: _loadingMore
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_outlined),
              label: Text(_loadingMore ? 'Loading…' : 'Load more'),
            ),
        ],
      ],
    );
  }
}
