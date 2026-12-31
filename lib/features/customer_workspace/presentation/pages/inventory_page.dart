import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/workspace_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/record_detail_dialog.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Inventory: the customer's own stock with summary, low-stock
/// alerts, search, add/edit/delete, stock in/out movements and
/// movement history. No on-device cache.
class InventoryPage extends ConsumerStatefulWidget {
  const InventoryPage({super.key});

  @override
  ConsumerState<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends ConsumerState<InventoryPage> {
  String _query = '';
  bool _lowStockOnly = false;

  InventoryFilter get _filter =>
      (query: _query.trim(), lowStockOnly: _lowStockOnly);

  void _refresh() {
    ref.invalidate(inventoryItemsProvider);
    ref.invalidate(inventorySummaryProvider);
    ref.invalidate(customerKpisProvider);
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(inventoryItemsProvider(_filter));
    final summary = ref.watch(inventorySummaryProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(null),
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(
              child: PageHeader(
                title: 'Inventory',
                subtitle: 'Your stock, counted by you',
              ),
            ),
            SliverToBoxAdapter(
              child: PageBody(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      summary.when(
                        loading: () =>
                            const SkeletonList(rows: 2, shrinkWrap: true),
                        error: (error, _) => WorkspaceUnavailable(
                          section: 'Inventory',
                          failure: asFailure(
                            error,
                            'Could not load inventory.',
                          ),
                          onRetry: _refresh,
                        ),
                        data: (data) => _SummarySection(summary: data),
                      ),
                      const SizedBox(height: 16),
                      SearchField(
                        hint: 'Search items…',
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          ChoiceChip(
                            label: const Text('All items'),
                            selected: !_lowStockOnly,
                            onSelected: (_) =>
                                setState(() => _lowStockOnly = false),
                          ),
                          ChoiceChip(
                            label: const Text('Low stock only'),
                            selected: _lowStockOnly,
                            onSelected: (_) =>
                                setState(() => _lowStockOnly = true),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
            items.when(
              loading: () => const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: SkeletonList(rows: 4, shrinkWrap: true),
                ),
              ),
              error: (error, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: WorkspaceUnavailable(
                    section: 'Inventory items',
                    failure: asFailure(error, 'Could not load items.'),
                    onRetry: _refresh,
                  ),
                ),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                      child: EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: _lowStockOnly
                            ? 'Nothing is low on stock'
                            : 'No items yet',
                        message: _lowStockOnly
                            ? 'Items at or below their threshold will '
                                  'appear here.'
                            : 'Add your first item and track stock in '
                                  'and out from here.',
                        action: _lowStockOnly
                            ? null
                            : FilledButton.icon(
                                onPressed: () => _openEditor(null),
                                icon: const Icon(Icons.add),
                                label: const Text('Add item'),
                              ),
                      ),
                    ),
                  );
                }
                final width = MediaQuery.sizeOf(context).width;
                final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, 96),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) => _ItemTile(
                      item: list[i],
                      onTap: () => _openDetail(list[i]),
                      onEdit: () => _openEditor(list[i]),
                      onDelete: () => _delete(list[i]),
                      onMovement: () => _openMovement(list[i]),
                      onHistory: () => _openHistory(list[i]),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Tap a row: fresh single-record detail, gated on the exact
  /// `customer.inventory.view` key (no key = zero fetch).
  Future<void> _openDetail(InventoryItem item) async {
    if (!ref.read(capabilitiesProvider).has(Perm.customerInventoryView)) {
      return;
    }
    ref.invalidate(inventoryItemDetailProvider(item.id));
    final InventoryItem fresh;
    try {
      fresh = await ref.read(inventoryItemDetailProvider(item.id).future);
    } on Object catch (error) {
      if (!mounted) return;
      await showRecordRefusalDialog(
        context,
        title: 'Item details',
        message: asFailure(error, 'Could not load item.').message,
      );
      return;
    }
    if (!mounted) return;
    await showRecordDetailDialog(
      context,
      title: 'Item details',
      lines: [
        ('Name', fresh.name),
        ('SKU', fresh.sku ?? '—'),
        ('Category', fresh.category ?? '—'),
        ('Quantity', '${fresh.quantity ?? '—'} ${fresh.unit ?? ''}'.trim()),
        (
          'Unit cost',
          Fmt.moneyMinor(fresh.unitCostMinor, currency: fresh.currency),
        ),
        ('Low-stock threshold', fresh.lowStockThreshold?.toString() ?? '—'),
        ('Low stock', fresh.isLowStock ? 'yes' : 'no'),
        ('Reorder note', fresh.reorderNote ?? '—'),
        ('Created', fresh.createdAt?.toIso8601String() ?? '—'),
        ('Updated', fresh.updatedAt?.toIso8601String() ?? '—'),
      ],
    );
  }

  Future<void> _openEditor(InventoryItem? item) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => InventoryItemForm(item: item),
    );
    if (saved == true) _refresh();
  }

  Future<void> _openMovement(InventoryItem item) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StockMovementForm(item: item),
    );
    if (saved == true) _refresh();
  }

  Future<void> _openHistory(InventoryItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => MovementHistorySheet(item: item),
    );
  }

  Future<void> _delete(InventoryItem item) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete item?',
      message:
          '"${item.name}" and its movement history will be removed. '
          'This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final result = await ref
        .read(customerWorkspaceRepositoryProvider)
        .deleteInventoryItem(item.id);
    if (!mounted) return;
    result.fold((_) {
      showSnack(context, 'Item deleted');
      _refresh();
    }, (failure) => showSnack(context, failure.message));
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.summary});
  final InventorySummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiGrid(
          cards: [
            KpiCard(
              label: 'Items',
              value: summary.itemCount?.toString() ?? '—',
              icon: Icons.inventory_2_outlined,
            ),
            KpiCard(
              label: 'Total units',
              value: summary.totalUnits?.toString() ?? '—',
              icon: Icons.numbers_outlined,
            ),
            KpiCard(
              label: 'Inventory value',
              value: Fmt.moneyMinor(
                summary.inventoryValueMinor,
                currency: summary.currency,
              ),
              icon: Icons.savings_outlined,
            ),
            KpiCard(
              label: 'Low stock',
              value: summary.lowStockCount?.toString() ?? '—',
              hint: (summary.lowStockCount ?? 0) > 0
                  ? 'Needs reordering'
                  : 'All stocked',
              icon: Icons.warning_amber_outlined,
            ),
          ],
        ),
        if (summary.lowStockItems.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Low-stock alerts',
            subtitle: 'At or below their reorder threshold',
            child: Column(
              children: [
                for (final item in summary.lowStockItems)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: Text(item.name),
                    subtitle: Text(
                      '${item.quantity ?? '—'} ${item.unit ?? ''} left'
                      '${item.reorderNote == null ? '' : ' · ${item.reorderNote}'}',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.item,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onMovement,
    required this.onHistory,
  });
  final InventoryItem item;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMovement;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name, style: theme.textTheme.titleSmall),
                        Text(
                          [
                            if (item.sku != null) 'SKU ${item.sku}',
                            if (item.category != null) item.category!,
                            if (item.valueMinor != null)
                              'Value ${Fmt.moneyMinor(item.valueMinor, currency: item.currency)}',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.isLowStock) ...[
                    const StatusChip(status: 'Low stock'),
                    const SizedBox(width: 12),
                  ],
                  Text(
                    '${item.quantity ?? '—'} ${item.unit ?? ''}',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: onMovement,
                    icon: const Icon(Icons.swap_vert_outlined),
                    label: const Text('Stock in/out'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onHistory,
                    icon: const Icon(Icons.history_outlined),
                    label: const Text('History'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Add/edit inventory item with validation.
class InventoryItemForm extends ConsumerStatefulWidget {
  const InventoryItemForm({super.key, this.item});
  final InventoryItem? item;

  @override
  ConsumerState<InventoryItemForm> createState() => _InventoryItemFormState();
}

class _InventoryItemFormState extends ConsumerState<InventoryItemForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _sku;
  late final TextEditingController _category;
  late final TextEditingController _quantity;
  late final TextEditingController _unit;
  late final TextEditingController _unitCost;
  late final TextEditingController _currency;
  late final TextEditingController _threshold;
  late final TextEditingController _reorderNote;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    _name = TextEditingController(text: i?.name ?? '');
    _sku = TextEditingController(text: i?.sku ?? '');
    _category = TextEditingController(text: i?.category ?? '');
    _quantity = TextEditingController(text: i?.quantity?.toString() ?? '0');
    _unit = TextEditingController(text: i?.unit ?? '');
    _unitCost = TextEditingController(text: minorToInput(i?.unitCostMinor));
    _currency = TextEditingController(text: i?.currency ?? 'USD');
    _threshold = TextEditingController(
      text: i?.lowStockThreshold?.toString() ?? '',
    );
    _reorderNote = TextEditingController(text: i?.reorderNote ?? '');
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _sku,
      _category,
      _quantity,
      _unit,
      _unitCost,
      _currency,
      _threshold,
      _reorderNote,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _optionalText(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = InventoryItemDraft(
      name: _name.text.trim(),
      sku: _optionalText(_sku),
      category: _optionalText(_category),
      quantity: int.parse(_quantity.text.trim()),
      unit: _optionalText(_unit),
      unitCostMinor: _unitCost.text.trim().isEmpty
          ? null
          : parseMoneyToMinor(_unitCost.text),
      currency: _currency.text.trim().toUpperCase(),
      lowStockThreshold: _threshold.text.trim().isEmpty
          ? null
          : int.parse(_threshold.text.trim()),
      reorderNote: _optionalText(_reorderNote),
    );
    final repo = ref.read(customerWorkspaceRepositoryProvider);
    final result = widget.item == null
        ? await repo.createInventoryItem(draft)
        : await repo.updateInventoryItem(widget.item!.id, draft);
    if (!mounted) return;
    result.fold(
      (_) {
        showSnack(context, widget.item == null ? 'Item added' : 'Item updated');
        Navigator.of(context).pop(true);
      },
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(
              widget.item == null ? 'Add item' : 'Edit item',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 16),
            ],
            WorkspaceField(
              controller: _name,
              label: 'Name *',
              validator: (v) => requiredField(v, 'Name'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: WorkspaceField(controller: _sku, label: 'SKU'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WorkspaceField(
                    controller: _category,
                    label: 'Category',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: WorkspaceField(
                    controller: _quantity,
                    label: 'Quantity *',
                    keyboardType: TextInputType.number,
                    validator: (v) => intField(v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WorkspaceField(
                    controller: _unit,
                    label: 'Unit',
                    hint: 'pcs, kg, box…',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: WorkspaceField(
                    controller: _unitCost,
                    label: 'Unit cost',
                    hint: '12.50',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) => moneyField(v, required: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WorkspaceField(
                    controller: _currency,
                    label: 'Currency *',
                    validator: currencyField,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            WorkspaceField(
              controller: _threshold,
              label: 'Low-stock threshold',
              hint: 'Alert at or below this quantity',
              keyboardType: TextInputType.number,
              validator: (v) => intField(v, required: false),
            ),
            const SizedBox(height: 12),
            WorkspaceField(
              controller: _reorderNote,
              label: 'Reorder note',
              hint: 'Supplier, lead time…',
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving…' : 'Save item'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stock in/out dialog: signed delta + reason.
class StockMovementForm extends ConsumerStatefulWidget {
  const StockMovementForm({super.key, required this.item});
  final InventoryItem item;

  @override
  ConsumerState<StockMovementForm> createState() => _StockMovementFormState();
}

class _StockMovementFormState extends ConsumerState<StockMovementForm> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  bool _stockIn = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final magnitude = int.parse(_amount.text.trim());
    final result = await ref
        .read(customerWorkspaceRepositoryProvider)
        .addStockMovement(
          widget.item.id,
          delta: _stockIn ? magnitude : -magnitude,
          reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
        );
    if (!mounted) return;
    result.fold(
      (_) {
        showSnack(context, _stockIn ? 'Stock added' : 'Stock removed');
        Navigator.of(context).pop(true);
      },
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(
              'Stock movement · ${widget.item.name}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Current quantity: ${widget.item.quantity ?? '—'} '
              '${widget.item.unit ?? ''}',
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 16),
            ],
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: true,
                  label: Text('Stock in'),
                  icon: Icon(Icons.add),
                ),
                ButtonSegment(
                  value: false,
                  label: Text('Stock out'),
                  icon: Icon(Icons.remove),
                ),
              ],
              selected: {_stockIn},
              onSelectionChanged: (selection) =>
                  setState(() => _stockIn = selection.first),
            ),
            const SizedBox(height: 16),
            WorkspaceField(
              controller: _amount,
              label: 'Quantity *',
              keyboardType: TextInputType.number,
              validator: (v) => intField(v, min: 1),
            ),
            const SizedBox(height: 12),
            WorkspaceField(
              controller: _reason,
              label: 'Reason',
              hint: 'Delivery, sale, damage…',
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving…' : 'Record movement'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Movement history for one item.
class MovementHistorySheet extends ConsumerWidget {
  const MovementHistorySheet({super.key, required this.item});
  final InventoryItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movements = ref.watch(stockMovementsProvider(item.id));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'History · ${item.name}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          movements.when(
            loading: () => const SkeletonList(rows: 3, shrinkWrap: true),
            error: (error, _) => WorkspaceUnavailable(
              section: 'Movement history',
              failure: asFailure(error, 'Could not load history.'),
              onRetry: () => ref.invalidate(stockMovementsProvider(item.id)),
            ),
            data: (list) => list.isEmpty
                ? const EmptyState(
                    icon: Icons.history_outlined,
                    title: 'No movements yet',
                    message: 'Stock in/out records will appear here.',
                  )
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final movement = list[i];
                        final delta = movement.delta ?? 0;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            delta >= 0
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                          ),
                          title: Text(
                            '${delta >= 0 ? '+' : ''}$delta'
                            '${movement.reason == null ? '' : ' · ${movement.reason}'}',
                          ),
                          subtitle: Text(Fmt.dateTime(movement.createdAt)),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
