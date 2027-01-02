// Why: buyers could list and act on purchase orders but never
// create one in the app; this dialog wires the last unwired B2B
// document creation (`POST /customer/b2b/purchase-orders`,
// `customer.b2b.manage`, no step-up — verified in the private
// backend) with the server's two honest paths: against an
// active contract (empty items copy the accepted proposal,
// contract currency wins) or direct to a qualified/active
// supplier relationship with priced items.
// Depends on: B2bRepository port + buildPurchaseOrderPayload
// (domain), the page's already-loaded own businesses, active
// contracts and relationships (no extra fetch), design system.
import 'package:leadtend_app/core/design_system/accessible_date_picker.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:material_ui/material_ui.dart';

/// Parses a typed unit price to minor units. A comma is
/// rejected (returns null and the caller explains) instead of
/// stripped: `19,99` must never silently become 1999.00.
int? _minorOf(String text) {
  final trimmed = text.trim();
  if (trimmed.contains(',')) return null;
  final value = double.tryParse(trimmed);
  return value == null ? null : (value * 100).round();
}

final class _PricedLineControllers {
  _PricedLineControllers()
    : name = TextEditingController(),
      quantity = TextEditingController(text: '1'),
      unit = TextEditingController(),
      price = TextEditingController();

  final TextEditingController name;
  final TextEditingController quantity;
  final TextEditingController unit;
  final TextEditingController price;

  void dispose() {
    name.dispose();
    quantity.dispose();
    unit.dispose();
    price.dispose();
  }

  bool get isBlank =>
      name.text.trim().isEmpty &&
      price.text.trim().isEmpty &&
      unit.text.trim().isEmpty;

  B2bLineDraft get draft => B2bLineDraft(
    name: name.text,
    quantity: double.tryParse(quantity.text.trim()) ?? 0,
    unit: unit.text,
    unitPriceMinor: _minorOf(price.text),
  );
}

/// Create-purchase-order form. Returns the server-created order,
/// or null when cancelled. Only offered with
/// `customer.b2b.manage` (checked by the caller); the backend
/// re-validates permission, buyer write role, verified supplier
/// and the contract/relationship state, and refusals render
/// verbatim in the dialog.
Future<JsonMap?> showCreatePurchaseOrderDialog(
  BuildContext context, {
  required B2bRepository repo,
  required List<JsonMap> ownBusinesses,
  required List<JsonMap> contracts,
  required List<JsonMap> relationships,
}) {
  return showDialog<JsonMap>(
    context: context,
    builder: (context) => _CreatePurchaseOrderDialog(
      repo: repo,
      ownBusinesses: ownBusinesses,
      contracts: contracts,
      relationships: relationships,
    ),
  );
}

class _CreatePurchaseOrderDialog extends StatefulWidget {
  const _CreatePurchaseOrderDialog({
    required this.repo,
    required this.ownBusinesses,
    required this.contracts,
    required this.relationships,
  });

  final B2bRepository repo;
  final List<JsonMap> ownBusinesses;
  final List<JsonMap> contracts;
  final List<JsonMap> relationships;

  @override
  State<_CreatePurchaseOrderDialog> createState() =>
      _CreatePurchaseOrderDialogState();
}

class _CreatePurchaseOrderDialogState
    extends State<_CreatePurchaseOrderDialog> {
  bool _againstContract = true;
  bool _issued = true;
  bool _busy = false;
  String? _error;
  String? _contractId;
  String? _buyerId;
  String? _supplierId;
  DateTime? _expectedDelivery;
  final _lines = [_PricedLineControllers()];
  final _reference = TextEditingController();
  final _currency = TextEditingController(text: 'USD');

  /// Active contracts where the caller is the buyer: the only
  /// contracts the server accepts a purchase order against.
  List<JsonMap> get _activeBuyerContracts => [
    for (final contract in widget.contracts)
      if (contract.str('status') == 'active' &&
          contract.str('side') == 'buyer' &&
          contract.str('id') != null)
        contract,
  ];

  /// Qualified/active relationships for the chosen buyer: the
  /// only direct suppliers the server accepts.
  List<JsonMap> get _eligibleSuppliers => [
    for (final rel in widget.relationships)
      if ((rel.str('status') == 'qualified' || rel.str('status') == 'active') &&
          rel.str('buyer_business_id') == _buyerId &&
          rel.str('supplier_business_id') != null)
        rel,
  ];

  JsonMap? get _contract {
    for (final contract in _activeBuyerContracts) {
      if (contract.str('id') == _contractId) return contract;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    if (_activeBuyerContracts.length == 1) {
      _contractId = _activeBuyerContracts.single.str('id');
    }
    if (widget.ownBusinesses.length == 1) {
      _buyerId = widget.ownBusinesses.single.str('id');
    }
    if (_activeBuyerContracts.isEmpty) _againstContract = false;
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    _reference.dispose();
    _currency.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final contract = _againstContract ? _contract : null;
    if (_againstContract && contract == null) {
      setState(() => _error = 'Choose an active contract first.');
      return;
    }
    if (_lines.any((line) => line.price.text.contains(','))) {
      setState(
        () => _error =
            'Use a dot for decimal prices (for example 19.99), '
            'not a comma.',
      );
      return;
    }
    // Fully blank rows are dropped so a contract order with no
    // typed items copies the accepted proposal server-side.
    final items = [
      for (final line in _lines)
        if (!line.isBlank) line.draft,
    ];
    final payload = buildPurchaseOrderPayload(
      buyerBusinessId: contract?.str('buyer_business_id') ?? _buyerId,
      supplierBusinessId: contract?.str('supplier_business_id') ?? _supplierId,
      contractId: contract?.str('id'),
      reference: _reference.text,
      currency: _currency.text,
      expectedDeliveryAt: _expectedDelivery,
      issued: _issued,
      items: items,
    );
    if (payload.error != null) {
      setState(() => _error = payload.error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repo.createPurchaseOrder(payload.body!);
    if (!mounted) return;
    result.fold(
      (created) => Navigator.pop(context, created),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contracts = _activeBuyerContracts;
    final suppliers = _eligibleSuppliers;
    return AlertDialog(
      title: const Text('New purchase order'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Against contract')),
                  ButtonSegment(value: false, label: Text('Direct order')),
                ],
                selected: {_againstContract},
                onSelectionChanged: _busy
                    ? null
                    : (value) => setState(() => _againstContract = value.first),
              ),
              const SizedBox(height: 12),
              if (_againstContract) ...[
                if (contracts.isEmpty)
                  const Text(
                    'No active contract where you are the buyer yet. '
                    'A contract becomes active once both sides accept '
                    'it; until then, order directly from a qualified '
                    'or active supplier.',
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _contractId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Active contract',
                    ),
                    items: [
                      for (final contract in contracts)
                        DropdownMenuItem(
                          value: contract.str('id'),
                          child: Text(
                            '${contract.str('title') ?? 'Contract'} — '
                            '${contract.str('supplier_name') ?? 'Supplier'}',
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() => _contractId = value),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Leave the items empty to copy the accepted '
                  'proposal items and the contract currency.',
                ),
              ] else ...[
                if (widget.ownBusinesses.isEmpty)
                  const Text(
                    'You have no registered business yet. Register '
                    'and verify a business before ordering.',
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _buyerId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Buying business',
                    ),
                    items: [
                      for (final business in widget.ownBusinesses)
                        if (business.str('id') != null)
                          DropdownMenuItem(
                            value: business.str('id'),
                            child: Text(business.str('name') ?? 'Business'),
                          ),
                    ],
                    onChanged: (value) => setState(() {
                      _buyerId = value;
                      _supplierId = null;
                    }),
                  ),
                const SizedBox(height: 12),
                if (suppliers.isEmpty)
                  const Text(
                    'No qualified or active supplier relationship '
                    'for this business yet. Qualify a supplier on '
                    'the Suppliers tab, or order against an active '
                    'contract.',
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _supplierId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Supplier'),
                    items: [
                      for (final rel in suppliers)
                        DropdownMenuItem(
                          value: rel.str('supplier_business_id'),
                          child: Text(
                            '${rel.str('supplier_name') ?? 'Supplier'} '
                            '(${Fmt.humanize(rel.str('status'))})',
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() => _supplierId = value),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: _currency,
                  maxLength: 3,
                  decoration: const InputDecoration(labelText: 'Currency'),
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _reference,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Reference (optional, auto-generated)',
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _expectedDelivery == null
                          ? 'No expected delivery date'
                          : 'Expected delivery '
                                '${Fmt.date(_expectedDelivery)}',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            final picked = await showAccessibleDatePicker(
                              context: context,
                              initialDate: DateTime.now().add(
                                const Duration(days: 14),
                              ),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 3650),
                              ),
                            );
                            if (picked != null) {
                              setState(() => _expectedDelivery = picked);
                            }
                          },
                    child: const Text('Pick date'),
                  ),
                  if (_expectedDelivery != null)
                    TextButton(
                      onPressed: () => setState(() => _expectedDelivery = null),
                      child: const Text('Clear'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _againstContract ? 'Priced items (optional)' : 'Priced items',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < _lines.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: TextField(
                        controller: _lines[i].name,
                        decoration: InputDecoration(
                          labelText: 'Item ${i + 1} name',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _lines[i].quantity,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Quantity',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _lines[i].price,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Unit price',
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove item ${i + 1}',
                      onPressed: _lines.length == 1
                          ? null
                          : () => setState(() => _lines.removeAt(i).dispose()),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _lines.add(_PricedLineControllers())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add item'),
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Save draft')),
                  ButtonSegment(value: true, label: Text('Issue now')),
                ],
                selected: {_issued},
                onSelectionChanged: _busy
                    ? null
                    : (value) => setState(() => _issued = value.first),
              ),
              const SizedBox(height: 8),
              Text(
                _issued
                    ? 'Issued orders are visible to the supplier.'
                    : 'Drafts stay private to your business until '
                          'you issue them.',
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_issued ? 'Issue purchase order' : 'Save draft'),
        ),
      ],
    );
  }
}
