import 'dart:async';

import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:material_ui/material_ui.dart';

/// RFQ creation/detail dialogs. All data is live:
/// buyer/supplier pickers come from the caller's own businesses
/// and the verified directory; nothing is pre-filled with sample
/// documents. Mutations are only offered with
/// `customer.b2b.manage` (checked by the caller); the backend
/// re-validates permission, business role and every field.

/// Parses a typed amount to minor units. A comma is
/// rejected (returns null and the caller explains) instead of
/// stripped: `19,99` must never silently become 1999.00.
int? _minorOf(String text) {
  final trimmed = text.trim();
  if (trimmed.contains(',')) return null;
  final value = double.tryParse(trimmed);
  return value == null ? null : (value * 100).round();
}

final class _LineControllers {
  _LineControllers({String name = '', String quantity = '1', String unit = ''})
    : name = TextEditingController(text: name),
      quantity = TextEditingController(text: quantity),
      unit = TextEditingController(text: unit),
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

  B2bLineDraft draft({required bool priced}) => B2bLineDraft(
    name: name.text,
    quantity: double.tryParse(quantity.text.trim()) ?? 0,
    unit: unit.text,
    unitPriceMinor: priced ? _minorOf(price.text) : null,
  );
}

Widget _lineRows(
  List<_LineControllers> lines, {
  required bool priced,
  required VoidCallback onChanged,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < lines.length; i++) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 4,
              child: TextField(
                controller: lines[i].name,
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
                controller: lines[i].quantity,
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
              child: priced
                  ? TextField(
                      controller: lines[i].price,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Unit price',
                        isDense: true,
                      ),
                    )
                  : TextField(
                      controller: lines[i].unit,
                      decoration: const InputDecoration(
                        labelText: 'Unit',
                        isDense: true,
                      ),
                    ),
            ),
            IconButton(
              tooltip: 'Remove item ${i + 1}',
              onPressed: lines.length == 1
                  ? null
                  : () {
                      lines.removeAt(i).dispose();
                      onChanged();
                    },
              icon: const Icon(Icons.remove_circle_outline),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () {
            lines.add(_LineControllers());
            onChanged();
          },
          icon: const Icon(Icons.add),
          label: const Text('Add item'),
        ),
      ),
    ],
  );
}

/// Create-RFQ form. Returns true when the server created the RFQ.
Future<bool> showCreateRfqDialog(
  BuildContext context, {
  required B2bRepository repo,
  required List<JsonMap> ownBusinesses,
  required List<JsonMap> directory,
}) async {
  final created = await showDialog<bool>(
    context: context,
    builder: (context) => _CreateRfqDialog(
      repo: repo,
      ownBusinesses: ownBusinesses,
      directory: directory,
    ),
  );
  return created ?? false;
}

class _CreateRfqDialog extends StatefulWidget {
  const _CreateRfqDialog({
    required this.repo,
    required this.ownBusinesses,
    required this.directory,
  });

  final B2bRepository repo;
  final List<JsonMap> ownBusinesses;
  final List<JsonMap> directory;

  @override
  State<_CreateRfqDialog> createState() => _CreateRfqDialogState();
}

class _CreateRfqDialogState extends State<_CreateRfqDialog> {
  String? _buyerId;
  bool _open = false;
  bool _busy = false;
  String? _error;
  DateTime? _deadline;
  final _selectedSuppliers = <String>{};
  final _lines = [_LineControllers()];
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController();
  final _currency = TextEditingController(text: 'USD');
  final _budget = TextEditingController();
  final _city = TextEditingController();
  final _country = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.ownBusinesses.length == 1) {
      _buyerId = widget.ownBusinesses.single.str('id');
    }
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    for (final c in [
      _title,
      _description,
      _category,
      _currency,
      _budget,
      _city,
      _country,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_budget.text.contains(',')) {
      setState(
        () => _error =
            'Use a dot for decimal amounts (for example 19.99), '
            'not a comma.',
      );
      return;
    }
    if (_budget.text.trim().isNotEmpty && _minorOf(_budget.text) == null) {
      setState(() => _error = 'Budget must be a number.');
      return;
    }
    final payload = buildRfqPayload(
      buyerBusinessId: _buyerId,
      title: _title.text,
      description: _description.text,
      category: _category.text,
      currency: _currency.text,
      budgetMinor: _budget.text.trim().isEmpty ? null : _minorOf(_budget.text),
      deliveryCountry: _country.text,
      deliveryCity: _city.text,
      deadline: _deadline,
      open: _open,
      supplierBusinessIds: _selectedSuppliers.toList(),
      items: [for (final line in _lines) line.draft(priced: false)],
    );
    if (payload.error != null) {
      setState(() => _error = payload.error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repo.createRfq(payload.body!);
    if (!mounted) return;
    result.fold(
      (_) => Navigator.pop(context, true),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final suppliers = [
      for (final entry in widget.directory)
        if (entry.str('business_id') != null &&
            entry.str('business_id') != _buyerId)
          entry,
    ];
    return AlertDialog(
      title: const Text('New request for quotation'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.ownBusinesses.isEmpty)
                const Text(
                  'You have no registered business yet. Register and '
                  'verify a business before sending RFQs.',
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
                    _selectedSuppliers.remove(value);
                  }),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _title,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: _description,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _category,
                      decoration: const InputDecoration(
                        labelText: 'Category (optional)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _currency,
                      maxLength: 3,
                      decoration: const InputDecoration(labelText: 'Currency'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _budget,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Budget (optional)',
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _city,
                      decoration: const InputDecoration(
                        labelText: 'Delivery city (optional)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _country,
                      decoration: const InputDecoration(
                        labelText: 'Delivery country (optional)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _deadline == null
                          ? 'No deadline'
                          : 'Deadline ${Fmt.date(_deadline)}',
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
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
                        setState(() => _deadline = picked);
                      }
                    },
                    child: const Text('Pick deadline'),
                  ),
                  if (_deadline != null)
                    TextButton(
                      onPressed: () => setState(() => _deadline = null),
                      child: const Text('Clear'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text('Line items', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              _lineRows(
                _lines,
                priced: false,
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: 8),
              Text(
                'Invite verified suppliers',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              if (suppliers.isEmpty)
                const Text(
                  'No other verified businesses are in the directory '
                  'yet, so this RFQ can only be saved as a draft.',
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final entry in suppliers)
                      FilterChip(
                        label: Text(entry.str('name') ?? 'Supplier'),
                        selected: _selectedSuppliers.contains(
                          entry.str('business_id'),
                        ),
                        onSelected: (selected) => setState(() {
                          final id = entry.str('business_id')!;
                          if (selected) {
                            _selectedSuppliers.add(id);
                          } else {
                            _selectedSuppliers.remove(id);
                          }
                        }),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Save draft')),
                  ButtonSegment(value: true, label: Text('Open now')),
                ],
                selected: {_open},
                onSelectionChanged: (value) =>
                    setState(() => _open = value.first),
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
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy || widget.ownBusinesses.isEmpty ? null : _submit,
          child: Text(_open ? 'Create and open' : 'Create draft'),
        ),
      ],
    );
  }
}

/// RFQ detail with line items and invitations; buyer can invite
/// more suppliers (draft/open), an invited supplier can quote
/// while the RFQ is open. Returns true when something changed.
Future<bool> showRfqDetailDialog(
  BuildContext context, {
  required B2bRepository repo,
  required String rfqId,
  required bool canManage,
  required List<JsonMap> ownBusinesses,
  required List<JsonMap> directory,
}) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (context) => _RfqDetailDialog(
      repo: repo,
      rfqId: rfqId,
      canManage: canManage,
      ownBusinesses: ownBusinesses,
      directory: directory,
    ),
  );
  return changed ?? false;
}

class _RfqDetailDialog extends StatefulWidget {
  const _RfqDetailDialog({
    required this.repo,
    required this.rfqId,
    required this.canManage,
    required this.ownBusinesses,
    required this.directory,
  });

  final B2bRepository repo;
  final String rfqId;
  final bool canManage;
  final List<JsonMap> ownBusinesses;
  final List<JsonMap> directory;

  @override
  State<_RfqDetailDialog> createState() => _RfqDetailDialogState();
}

class _RfqDetailDialogState extends State<_RfqDetailDialog> {
  bool _loading = true;
  bool _changed = false;
  bool _busy = false;
  String? _error;
  JsonMap _rfq = const {};
  List<JsonMap> _invites = const [];
  String? _inviteSupplierId;
  String? _quoteBusinessId;
  bool _quoteSubmitted = true;
  final _quoteLines = <_LineControllers>[];
  final _leadTime = TextEditingController();
  final _terms = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final line in _quoteLines) {
      line.dispose();
    }
    _leadTime.dispose();
    _terms.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      widget.repo.rfq(widget.rfqId),
      widget.repo.rfqInvites(widget.rfqId),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      results[0].fold(
        (body) => _rfq = body,
        (failure) => _error = failure.message,
      );
      _invites = results[1].fold(b2bItemsOf, (_) => const []);
      if (_quoteLines.isEmpty) {
        for (final item in _rfq.nestedList('items')) {
          _quoteLines.add(
            _LineControllers(
              name: item.str('name') ?? '',
              quantity: _quantityText(item.integer('quantity_milli')),
              unit: item.str('unit') ?? '',
            ),
          );
        }
        if (_quoteLines.isEmpty) _quoteLines.add(_LineControllers());
      }
      final own = widget.ownBusinesses;
      if (_quoteBusinessId == null && own.length == 1) {
        _quoteBusinessId = own.single.str('id');
      }
    });
  }

  String _quantityText(int? milli) {
    if (milli == null) return '1';
    final value = milli / 1000;
    return value == value.roundToDouble()
        ? '${value.round()}'
        : value.toString();
  }

  Future<void> _invite() async {
    final payload = buildRfqInvitePayload(_inviteSupplierId);
    if (payload.error != null) {
      setState(() => _error = payload.error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repo.inviteSupplier(
      widget.rfqId,
      payload.body!,
    );
    if (!mounted) return;
    result.fold((_) {
      _changed = true;
      _inviteSupplierId = null;
      unawaited(_load());
    }, (failure) => setState(() => _error = failure.message));
    setState(() => _busy = false);
  }

  Future<void> _quote() async {
    if (_quoteLines.any((line) => line.price.text.contains(','))) {
      setState(
        () => _error =
            'Use a dot for decimal prices (for example 19.99), '
            'not a comma.',
      );
      return;
    }
    if (_leadTime.text.trim().isNotEmpty &&
        int.tryParse(_leadTime.text.trim()) == null) {
      setState(() => _error = 'Lead time must be a whole number of days.');
      return;
    }
    final payload = buildQuotationPayload(
      supplierBusinessId: _quoteBusinessId,
      submitted: _quoteSubmitted,
      terms: _terms.text,
      leadTimeDays: int.tryParse(_leadTime.text.trim()),
      items: [for (final line in _quoteLines) line.draft(priced: true)],
    );
    if (payload.error != null) {
      setState(() => _error = payload.error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repo.submitQuotation(
      widget.rfqId,
      payload.body!,
    );
    if (!mounted) return;
    result.fold((_) {
      _changed = true;
      Navigator.pop(context, true);
    }, (failure) => setState(() => _error = failure.message));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final status = _rfq.str('status');
    final side = _rfq.str('side');
    final invitedIds = {
      for (final invite in _invites) invite.str('supplier_business_id'),
    };
    final inviteCandidates = [
      for (final entry in widget.directory)
        if (entry.str('business_id') != null &&
            entry.str('business_id') != _rfq.str('buyer_business_id') &&
            !invitedIds.contains(entry.str('business_id')))
          entry,
    ];
    return AlertDialog(
      title: Text(_rfq.str('title') ?? 'Request for quotation'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: _loading
              ? const LoadingState(label: 'Loading RFQ…')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        StatusChip(status: status),
                        const SizedBox(width: 8),
                        Text(
                          [
                            Fmt.humanize(side),
                            if (_rfq.str('buyer_name') != null)
                              'Buyer ${_rfq.str('buyer_name')}',
                            if (_rfq.integer('budget_minor') != null)
                              'Budget ${Fmt.moneyMinor(_rfq.integer('budget_minor'), currency: _rfq.str('currency'))}',
                            if (_rfq.date('deadline') != null)
                              'Deadline ${Fmt.date(_rfq.date('deadline'))}',
                          ].join(' · '),
                        ),
                      ],
                    ),
                    if (_rfq.str('description') != null) ...[
                      const SizedBox(height: 8),
                      Text(_rfq.str('description')!),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      'Line items',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    for (final item in _rfq.nestedList('items'))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(item.str('name') ?? 'Item'),
                        subtitle: Text(
                          [
                            '${_quantityText(item.integer('quantity_milli'))} '
                                '${item.str('unit') ?? 'unit'}',
                            if (item.str('sku') != null)
                              'SKU ${item.str('sku')}',
                            if (item.str('specification') != null)
                              item.str('specification')!,
                          ].join(' · '),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'Invited suppliers',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (_invites.isEmpty)
                      const Text('No suppliers invited yet.')
                    else
                      for (final invite in _invites)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            invite.str('supplier_name') ?? 'Supplier',
                          ),
                          trailing: StatusChip(status: invite.str('status')),
                        ),
                    if (widget.canManage &&
                        side == 'buyer' &&
                        (status == 'draft' || status == 'open')) ...[
                      const SizedBox(height: 8),
                      if (inviteCandidates.isEmpty)
                        const Text(
                          'Every directory supplier is already invited.',
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _inviteSupplierId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Invite supplier',
                                ),
                                items: [
                                  for (final entry in inviteCandidates)
                                    DropdownMenuItem(
                                      value: entry.str('business_id'),
                                      child: Text(
                                        entry.str('name') ?? 'Supplier',
                                      ),
                                    ),
                                ],
                                onChanged: (value) =>
                                    setState(() => _inviteSupplierId = value),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: _busy ? null : _invite,
                              child: const Text('Invite'),
                            ),
                          ],
                        ),
                    ],
                    if (widget.canManage &&
                        side == 'supplier' &&
                        status == 'open') ...[
                      const SizedBox(height: 16),
                      Text(
                        'Your quotation',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      if (widget.ownBusinesses.isEmpty)
                        const Text('No supplying business on your account yet.')
                      else
                        DropdownButtonFormField<String>(
                          initialValue: _quoteBusinessId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Supplying business',
                          ),
                          items: [
                            for (final business in widget.ownBusinesses)
                              if (business.str('id') != null)
                                DropdownMenuItem(
                                  value: business.str('id'),
                                  child: Text(
                                    business.str('name') ?? 'Business',
                                  ),
                                ),
                          ],
                          onChanged: (value) =>
                              setState(() => _quoteBusinessId = value),
                        ),
                      const SizedBox(height: 8),
                      _lineRows(
                        _quoteLines,
                        priced: true,
                        onChanged: () => setState(() {}),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _leadTime,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Lead time days (optional)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment(
                                  value: false,
                                  label: Text('Draft'),
                                ),
                                ButtonSegment(
                                  value: true,
                                  label: Text('Submit'),
                                ),
                              ],
                              selected: {_quoteSubmitted},
                              onSelectionChanged: (value) =>
                                  setState(() => _quoteSubmitted = value.first),
                            ),
                          ),
                        ],
                      ),
                      TextField(
                        controller: _terms,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Terms (optional)',
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _busy ? null : _quote,
                        child: Text(
                          _quoteSubmitted
                              ? 'Submit quotation'
                              : 'Save quotation draft',
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, _changed),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

/// Verified directory profile detail (`GET /b2b/directory/{id}`),
/// fetched fresh on open.
Future<void> showDirectoryEntryDialog(
  BuildContext context, {
  required B2bRepository repo,
  required String businessId,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) =>
        _DirectoryEntryDialog(repo: repo, businessId: businessId),
  );
}

class _DirectoryEntryDialog extends StatefulWidget {
  const _DirectoryEntryDialog({required this.repo, required this.businessId});

  final B2bRepository repo;
  final String businessId;

  @override
  State<_DirectoryEntryDialog> createState() => _DirectoryEntryDialogState();
}

class _DirectoryEntryDialogState extends State<_DirectoryEntryDialog> {
  bool _loading = true;
  String? _error;
  JsonMap _entry = const {};

  @override
  void initState() {
    super.initState();
    widget.repo.directoryEntry(widget.businessId).then((result) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        result.fold(
          (body) => _entry = body,
          (failure) => _error = failure.message,
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    String? join(String key) {
      final values = _entry.stringList(key);
      return values.isEmpty ? null : values.join(', ');
    }

    final rows = <(String, String?)>[
      ('Headline', _entry.str('headline')),
      ('Category', _entry.str('category')),
      ('Industry', _entry.str('industry')),
      (
        'Location',
        [
          _entry.str('city'),
          _entry.str('country'),
        ].whereType<String>().join(', '),
      ),
      ('Website', _entry.str('website')),
      ('About', _entry.str('description')),
      ('Capabilities', join('capabilities')),
      ('Service areas', join('service_areas')),
      (
        'Minimum order',
        _entry.integer('min_order_minor') == null
            ? null
            : Fmt.moneyMinor(
                _entry.integer('min_order_minor'),
                currency: _entry.str('currency'),
              ),
      ),
      (
        'Lead time',
        _entry.integer('lead_time_days') == null
            ? null
            : '${_entry.integer('lead_time_days')} days',
      ),
    ];
    return AlertDialog(
      title: Text(_entry.str('name') ?? 'Supplier profile'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: _loading
              ? const LoadingState(label: 'Loading profile…')
              : _error != null
              ? Text(_error!)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_entry.boolean('verified') == true)
                      const Row(
                        children: [
                          Icon(Icons.verified_outlined, size: 18),
                          SizedBox(width: 6),
                          Text('Verified business'),
                        ],
                      ),
                    for (final (label, value) in rows)
                      if (value != null && value.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('$label: $value'),
                        ),
                  ],
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
