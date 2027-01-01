import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/ops_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Quotes/invoices/bills/credit notes with payments, receipts and
/// refunds; purchase/sales orders; financial/inventory/marketing
/// reports and lead scores. Totals are always server-computed.

String _money(JsonMap row, String key) =>
    Fmt.moneyMinor(row.integer(key), currency: row.str('currency'));

class DocumentsPage extends ConsumerStatefulWidget {
  const DocumentsPage({super.key});

  @override
  ConsumerState<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends ConsumerState<DocumentsPage> {
  String? _kind;

  OpsFilter get _filter => (resource: 'documents', query: '', kind: _kind);

  void _refresh() => ref.invalidate(opsListProvider);

  Future<void> _action(JsonMap doc, String action) async {
    final result = await ref.read(opsRepositoryProvider).postAction(
      'documents/${doc.str('id')}/status',
      {'action': action},
    );
    if (!mounted) return;
    final failure = result.failureOrNull;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failure?.message ??
              (action == 'convert'
                  ? 'Invoice ${result.valueOrNull?.str('number') ?? ''} created from quote'
                  : 'Document updated'),
        ),
      ),
    );
    if (failure == null) _refresh();
  }

  Future<void> _payment(JsonMap doc, {required bool refund}) async {
    final amount = TextEditingController();
    final method = TextEditingController(text: 'bank_transfer');
    // One idempotency key per dialog: a double-tap or retry replays
    // the original receipt instead of double-posting.
    final idempotencyKey =
        'app-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';
    var saving = false;
    String? error;
    final done = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
            '${refund ? 'Refund' : 'Record payment'} · ${doc.str('number') ?? ''}',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Outstanding ${_money(doc, 'balance_minor')} of '
                '${_money(doc, 'total_minor')}',
              ),
              const SizedBox(height: 12),
              WorkspaceField(
                controller: amount,
                label: 'Amount',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 12),
              WorkspaceField(controller: method, label: 'Method'),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final minor = parseMoneyToMinor(amount.text);
                      if (minor == null || minor <= 0) {
                        setState(() => error = 'Enter a positive amount');
                        return;
                      }
                      setState(() {
                        saving = true;
                        error = null;
                      });
                      final result = await ref
                          .read(opsRepositoryProvider)
                          .postAction('documents/${doc.str('id')}/payments', {
                            'kind': refund ? 'refund' : 'payment',
                            'amount_minor': minor,
                            'method': method.text.trim(),
                            'idempotency_key': idempotencyKey,
                          });
                      if (!context.mounted) return;
                      final failure = result.failureOrNull;
                      if (failure == null) {
                        Navigator.pop(context, true);
                      } else {
                        setState(() {
                          saving = false;
                          error = failure.message;
                        });
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
    if (done == true) _refresh();
  }

  Future<void> _create() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _DocumentCreateDialog(),
    );
    if (created == true) _refresh();
  }

  Future<void> _openDetail(JsonMap doc) async {
    final canManage = ref
        .read(capabilitiesProvider)
        .has(Perm.customerAccountingManage);
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DocumentDetailDialog(
        documentId: doc.str('id') ?? '',
        canManage: canManage,
      ),
    );
    if (deleted == true && mounted) {
      _refresh();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Draft deleted')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = ref.watch(opsListProvider(_filter));
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('New document'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(
              child: PageHeader(
                title: 'Quotes & invoices',
                subtitle: 'Quotes, invoices, bills, payments and receipts',
              ),
            ),
            SliverToBoxAdapter(
              child: PageBody(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final (label, kind) in [
                        ('All', null),
                        ('Quotes', 'quote'),
                        ('Invoices', 'invoice'),
                        ('Bills', 'bill'),
                        ('Credit notes', 'credit_note'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _kind == kind,
                          onSelected: (_) => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            docs.when(
              loading: () => const SliverToBoxAdapter(
                child: PageBody(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: SkeletonList(rows: 4, shrinkWrap: true),
                  ),
                ),
              ),
              error: (error, _) => SliverToBoxAdapter(
                child: PageBody(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WorkspaceUnavailable(
                      section: 'Documents',
                      failure: asFailure(error, 'Could not load documents.'),
                      onRetry: _refresh,
                    ),
                  ),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return SliverToBoxAdapter(
                    child: PageBody(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'No documents yet',
                          message:
                              'Create a quote or invoice — totals and '
                              'tax are computed by the server from its lines.',
                          action: FilledButton.icon(
                            onPressed: _create,
                            icon: const Icon(Icons.add),
                            label: const Text('New document'),
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final doc = items[index];
                      final kind = doc.str('kind') ?? '';
                      final status = doc.str('status') ?? '';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          minTileHeight: 64,
                          onTap: () => _openDetail(doc),
                          title: Text(
                            '${Fmt.humanize(kind)} ${doc.str('number') ?? ''}',
                          ),
                          subtitle: Text(
                            '${Fmt.humanize(status)} · total ${_money(doc, 'total_minor')}'
                            ' · paid ${_money(doc, 'paid_minor')}'
                            ' · balance ${_money(doc, 'balance_minor')}',
                          ),
                          trailing: PopupMenuButton<String>(
                            tooltip:
                                'Actions for ${Fmt.humanize(kind)} '
                                '${doc.str('number') ?? ''}',
                            onSelected: (action) {
                              switch (action) {
                                case 'payment':
                                  _payment(doc, refund: false);
                                case 'refund':
                                  _payment(doc, refund: true);
                                default:
                                  _action(doc, action);
                              }
                            },
                            itemBuilder: (_) => [
                              if (status == 'draft')
                                const PopupMenuItem(
                                  value: 'send',
                                  child: Text('Send'),
                                ),
                              if (kind == 'quote' && status == 'sent') ...[
                                const PopupMenuItem(
                                  value: 'accept',
                                  child: Text('Accept'),
                                ),
                                const PopupMenuItem(
                                  value: 'reject',
                                  child: Text('Reject'),
                                ),
                              ],
                              if (kind == 'quote' &&
                                  (status == 'sent' || status == 'accepted'))
                                const PopupMenuItem(
                                  value: 'convert',
                                  child: Text('Convert to invoice'),
                                ),
                              if ((kind == 'invoice' || kind == 'bill') &&
                                  status != 'draft' &&
                                  status != 'void' &&
                                  status != 'paid')
                                const PopupMenuItem(
                                  value: 'payment',
                                  child: Text('Record payment'),
                                ),
                              if ((doc.integer('paid_minor') ?? 0) > 0)
                                const PopupMenuItem(
                                  value: 'refund',
                                  child: Text('Refund'),
                                ),
                              if (status != 'void' &&
                                  (doc.integer('paid_minor') ?? 0) == 0)
                                const PopupMenuItem(
                                  value: 'void',
                                  child: Text('Void'),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Document detail fetched fresh on open: lines and
/// server-computed totals (GET /customer/ops/documents/{id})
/// plus receipts (GET .../documents/{id}/payments), both
/// `customer.accounting.view`. Deleting is offered only for
/// a draft and only with `customer.accounting.manage`; the
/// server re-validates and its refusal renders verbatim.
class _DocumentDetailDialog extends ConsumerStatefulWidget {
  const _DocumentDetailDialog({
    required this.documentId,
    required this.canManage,
  });

  final String documentId;
  final bool canManage;

  @override
  ConsumerState<_DocumentDetailDialog> createState() =>
      _DocumentDetailDialogState();
}

class _DocumentDetailDialogState extends ConsumerState<_DocumentDetailDialog> {
  bool _loading = true;
  bool _deleting = false;
  JsonMap? _detail;
  List<JsonMap> _receipts = const [];
  String? _detailError;
  String? _receiptsError;
  String? _deleteError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(opsRepositoryProvider);
    // Both fetches start together; each failure renders
    // verbatim in its own section.
    final detailFuture = repo.documentDetail(widget.documentId);
    final paymentsFuture = repo.documentPayments(widget.documentId);
    final detailResult = await detailFuture;
    final paymentsResult = await paymentsFuture;
    if (!mounted) return;
    setState(() {
      _loading = false;
      detailResult.fold(
        (detail) => _detail = detail,
        (failure) => _detailError = failure.message,
      );
      paymentsResult.fold(
        (page) => _receipts = page.items,
        (failure) => _receiptsError = failure.message,
      );
    });
  }

  Future<void> _confirmDelete(JsonMap detail) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this draft?'),
        content: const Text(
          'Only draft documents can be deleted. An issued '
          'document cannot be deleted — void it instead. '
          'Deleting this draft cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete draft'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _deleting = true;
      _deleteError = null;
    });
    final result = await ref
        .read(opsRepositoryProvider)
        .deleteDocument(widget.documentId);
    if (!mounted) return;
    result.fold((_) => Navigator.pop(context, true), (failure) {
      setState(() {
        _deleting = false;
        _deleteError = failure.message;
      });
    });
  }

  String _quantity(double? value) {
    if (value == null) return '—';
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  Widget _totalRow(String label, JsonMap detail, String key) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(label), Text(_money(detail, key))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final theme = Theme.of(context);
    final party =
        detail?.str('party_name') ?? detail?.nested('party').str('name');
    final canDelete =
        widget.canManage && detail != null && detail.str('status') == 'draft';
    return AlertDialog(
      title: Text(
        detail == null
            ? 'Document'
            : '${Fmt.humanize(detail.str('kind'))} '
                  '${detail.str('number') ?? ''}',
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: _loading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_detailError != null)
                      Text(
                        _detailError!,
                        style: TextStyle(color: theme.colorScheme.error),
                      )
                    else if (detail != null) ...[
                      Text(
                        [
                          Fmt.humanize(detail.str('status')),
                          ?party,
                          if (detail.str('issued_on') != null)
                            'Issued ${Fmt.date(detail.date('issued_on'))}',
                          if (detail.str('due_on') != null)
                            'Due ${Fmt.date(detail.date('due_on'))}',
                        ].join(' · '),
                      ),
                      if (detail.str('notes') != null) ...[
                        const SizedBox(height: 8),
                        Text(detail.str('notes')!),
                      ],
                      const SizedBox(height: 16),
                      Text('Lines', style: theme.textTheme.titleSmall),
                      if (detail.nestedList('lines').isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text('No lines on this document.'),
                        ),
                      for (final line in detail.nestedList('lines'))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(line.str('description') ?? 'Item'),
                          subtitle: Text(
                            '${_quantity(line.decimal('quantity'))} × '
                            '${Fmt.moneyMinor(line.integer('unit_price_minor'), currency: detail.str('currency'))}'
                            ' · tax ${Fmt.percent((line.integer('tax_rate_bps') ?? 0) / 100)}'
                            ' (${Fmt.moneyMinor(line.integer('line_tax_minor'), currency: detail.str('currency'))})',
                          ),
                          trailing: Text(
                            Fmt.moneyMinor(
                              line.integer('line_subtotal_minor'),
                              currency: detail.str('currency'),
                            ),
                          ),
                        ),
                      const Divider(height: 24),
                      _totalRow('Subtotal', detail, 'subtotal_minor'),
                      _totalRow('Discount', detail, 'discount_minor'),
                      _totalRow('Tax', detail, 'tax_minor'),
                      _totalRow('Total', detail, 'total_minor'),
                      _totalRow('Paid', detail, 'paid_minor'),
                      _totalRow('Balance', detail, 'balance_minor'),
                    ],
                    const SizedBox(height: 16),
                    Text('Receipts', style: theme.textTheme.titleSmall),
                    if (_receiptsError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _receiptsError!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      )
                    else if (_receipts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('No payments recorded yet.'),
                      )
                    else
                      for (final receipt in _receipts)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            [
                              Fmt.humanize(receipt.str('kind')),
                              if (receipt.str('receipt_number') != null)
                                receipt.str('receipt_number')!,
                            ].join(' · '),
                          ),
                          subtitle: Text(
                            [
                              if (receipt.str('method') != null)
                                Fmt.humanize(receipt.str('method')),
                              if (receipt.str('paid_on') != null)
                                Fmt.date(receipt.date('paid_on')),
                              if (receipt.str('notes') != null)
                                receipt.str('notes')!,
                            ].join(' · '),
                          ),
                          trailing: Text(
                            Fmt.moneyMinor(
                              receipt.integer('amount_minor'),
                              currency: receipt.str('currency'),
                            ),
                          ),
                        ),
                    if (_deleteError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _deleteError!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                  ],
                ),
        ),
      ),
      actions: [
        if (canDelete)
          TextButton.icon(
            onPressed: _deleting ? null : () => _confirmDelete(detail),
            icon: const Icon(Icons.delete_outline),
            label: Text(_deleting ? 'Deleting…' : 'Delete draft'),
          ),
        TextButton(
          onPressed: _deleting ? null : () => Navigator.pop(context, false),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _DocumentCreateDialog extends ConsumerStatefulWidget {
  const _DocumentCreateDialog();

  @override
  ConsumerState<_DocumentCreateDialog> createState() =>
      _DocumentCreateDialogState();
}

class _DocumentCreateDialogState extends ConsumerState<_DocumentCreateDialog> {
  String _kind = 'invoice';
  String? _partyId;
  final _description = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _price = TextEditingController();
  final _taxPercent = TextEditingController(text: '0');
  final _discount = TextEditingController();
  final _currency = TextEditingController(text: 'USD');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _description,
      _quantity,
      _price,
      _taxPercent,
      _discount,
      _currency,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final price = parseMoneyToMinor(_price.text);
    final quantity = double.tryParse(_quantity.text.trim());
    if (_partyId == null) {
      setState(() => _error = 'Choose a customer or supplier first');
      return;
    }
    if (price == null || quantity == null || quantity <= 0) {
      setState(() => _error = 'Enter a valid quantity and unit price');
      return;
    }
    final taxPercent = double.tryParse(_taxPercent.text.trim());
    if (taxPercent == null || taxPercent < 0 || taxPercent > 100) {
      setState(() => _error = 'Enter a tax percentage between 0 and 100');
      return;
    }
    final discount = _discount.text.trim().isEmpty
        ? 0
        : parseMoneyToMinor(_discount.text);
    if (discount == null) {
      setState(() => _error = 'Enter a valid discount amount');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref.read(opsRepositoryProvider).create('documents', {
      'party_id': _partyId,
      'kind': _kind,
      'currency': _currency.text.trim().toUpperCase(),
      if (discount > 0) 'discount_minor': discount,
      'lines': [
        {
          'description': _description.text.trim().isEmpty
              ? 'Item'
              : _description.text.trim(),
          'quantity': quantity,
          'unit_price_minor': price,
          'tax_rate_bps': (taxPercent * 100).round(),
        },
      ],
    });
    if (!mounted) return;
    final failure = result.failureOrNull;
    if (failure == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final parties = ref.watch(
      opsListProvider((resource: 'parties', query: '', kind: null)),
    );
    return AlertDialog(
      title: const Text('New document'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _kind,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(value: 'quote', child: Text('Quote')),
                  DropdownMenuItem(value: 'invoice', child: Text('Invoice')),
                  DropdownMenuItem(value: 'bill', child: Text('Bill')),
                  DropdownMenuItem(
                    value: 'credit_note',
                    child: Text('Credit note'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _kind = value ?? 'invoice'),
              ),
              const SizedBox(height: 12),
              parties.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) =>
                    Text(asFailure(error, 'Could not load parties.').message),
                data: (items) => items.isEmpty
                    ? const Text(
                        'Add a customer or supplier in CRM first, then '
                        'create documents for them.',
                      )
                    : DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _partyId,
                        decoration: const InputDecoration(
                          labelText: 'Customer / supplier',
                        ),
                        items: [
                          for (final party in items)
                            DropdownMenuItem(
                              value: party.str('id'),
                              child: Text(party.str('name') ?? 'Party'),
                            ),
                        ],
                        onChanged: (value) => setState(() => _partyId = value),
                      ),
              ),
              const SizedBox(height: 12),
              WorkspaceField(
                controller: _description,
                label: 'Line description',
              ),
              const SizedBox(height: 12),
              WorkspaceField(
                controller: _quantity,
                label: 'Quantity',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 12),
              WorkspaceField(
                controller: _price,
                label: 'Unit price',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 12),
              WorkspaceField(
                controller: _taxPercent,
                label: 'Tax %',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 12),
              WorkspaceField(
                controller: _discount,
                label: 'Discount (optional)',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 12),
              WorkspaceField(controller: _currency, label: 'Currency'),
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
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Create'),
        ),
      ],
    );
  }
}

/// Purchase/sales orders with stock-moving transitions.
/// List and fresh detail need `customer.inventory.view`;
/// creating orders and stock-moving transitions need
/// `customer.inventory.manage` (exact backend RBAC keys).
/// Without the view key nothing is fetched.
class TradeOrdersPage extends ConsumerWidget {
  const TradeOrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.customerInventoryView)) {
      return const Scaffold(
        body: Padding(
          padding: EdgeInsets.all(20),
          child: EmptyState(
            icon: Icons.lock_outline,
            title: 'Not available for your account',
            message:
                'Purchase & sales orders need the '
                'customer.inventory.view permission, which your '
                'session does not hold. Nothing was loaded.',
          ),
        ),
      );
    }
    final canManage = caps.has(Perm.customerInventoryManage);
    final orders = ref.watch(
      opsListProvider((resource: 'orders', query: '', kind: null)),
    );

    Future<void> openDetail(JsonMap order) async {
      await showDialog<void>(
        context: context,
        builder: (_) => _TradeOrderDetailDialog(id: order.str('id') ?? ''),
      );
    }

    Future<void> transition(JsonMap order, String action) async {
      final result = await ref.read(opsRepositoryProvider).postAction(
        'orders/${order.str('id')}/transition',
        {'action': action},
      );
      if (!context.mounted) return;
      final failure = result.failureOrNull;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure?.message ?? 'Order updated')),
      );
      if (failure == null) ref.invalidate(opsListProvider);
    }

    Future<void> create() async {
      final created = await showDialog<bool>(
        context: context,
        builder: (_) => const _OrderCreateDialog(),
      );
      if (created == true) ref.invalidate(opsListProvider);
    }

    return Scaffold(
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: create,
              icon: const Icon(Icons.add),
              label: const Text('New order'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(opsListProvider),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(
              child: PageHeader(
                title: 'Purchase & sales orders',
                subtitle: 'Receiving and fulfilling moves stock atomically',
              ),
            ),
            orders.when(
              loading: () => const SliverToBoxAdapter(
                child: PageBody(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: SkeletonList(rows: 4, shrinkWrap: true),
                  ),
                ),
              ),
              error: (error, _) => SliverToBoxAdapter(
                child: PageBody(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WorkspaceUnavailable(
                      section: 'Orders',
                      failure: asFailure(error, 'Could not load orders.'),
                      onRetry: () => ref.invalidate(opsListProvider),
                    ),
                  ),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return SliverToBoxAdapter(
                    child: PageBody(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: EmptyState(
                          icon: Icons.local_shipping_outlined,
                          title: 'No orders yet',
                          message:
                              'Create a purchase order to receive stock '
                              'or a sales order to fulfill from inventory.',
                          action: canManage
                              ? FilledButton.icon(
                                  onPressed: create,
                                  icon: const Icon(Icons.add),
                                  label: const Text('New order'),
                                )
                              : null,
                        ),
                      ),
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final order = items[index];
                      final kind = order.str('kind') ?? '';
                      final status = order.str('status') ?? '';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          minTileHeight: 64,
                          title: Text(
                            '${Fmt.humanize(kind)} order ${order.str('number') ?? ''}',
                          ),
                          subtitle: Text(
                            '${Fmt.humanize(status)} · total ${_money(order, 'total_minor')}',
                          ),
                          onTap: () => openDetail(order),
                          trailing: PopupMenuButton<String>(
                            tooltip:
                                'Actions for ${Fmt.humanize(kind)} order '
                                '${order.str('number') ?? ''}',
                            onSelected: (action) => action == 'details'
                                ? openDetail(order)
                                : transition(order, action),
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'details',
                                child: Text('View details'),
                              ),
                              if (canManage && status == 'draft')
                                const PopupMenuItem(
                                  value: 'confirm',
                                  child: Text('Confirm'),
                                ),
                              if (canManage &&
                                  kind == 'purchase' &&
                                  status == 'confirmed')
                                const PopupMenuItem(
                                  value: 'receive',
                                  child: Text('Receive stock'),
                                ),
                              if (canManage &&
                                  kind == 'sales' &&
                                  status == 'confirmed')
                                const PopupMenuItem(
                                  value: 'fulfill',
                                  child: Text('Fulfill order'),
                                ),
                              if (canManage &&
                                  (status == 'draft' || status == 'confirmed'))
                                const PopupMenuItem(
                                  value: 'cancel',
                                  child: Text('Cancel'),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Fresh trade-order detail (GET /customer/ops/orders/{id},
/// `customer.inventory.view`): server totals and lines with
/// fulfilled quantities, fetched on open so the view never
/// renders a stale list row. Line item names are not part of
/// the contract, so lines show quantity and pricing only —
/// nothing is invented. Failures render verbatim.
class _TradeOrderDetailDialog extends ConsumerStatefulWidget {
  const _TradeOrderDetailDialog({required this.id});
  final String id;

  @override
  ConsumerState<_TradeOrderDetailDialog> createState() =>
      _TradeOrderDetailDialogState();
}

class _TradeOrderDetailDialogState
    extends ConsumerState<_TradeOrderDetailDialog> {
  JsonMap? _order;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref
        .read(opsRepositoryProvider)
        .recordDetail('orders', widget.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _order = result.valueOrNull;
      _error = result.failureOrNull?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final lines = order?['lines'];
    return AlertDialog(
      title: Text(
        order == null
            ? 'Order details'
            : '${Fmt.humanize(order.str('kind'))} order '
                  '${order.str('number') ?? ''}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: 440,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            : _error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: const Text('Retry')),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Status: ${Fmt.humanize(order!.str('status'))}'),
                    const SizedBox(height: 6),
                    Text('Subtotal: ${_money(order, 'subtotal_minor')}'),
                    Text('Tax: ${_money(order, 'tax_minor')}'),
                    Text(
                      'Total: ${_money(order, 'total_minor')}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (order.str('expected_on') != null)
                      Text('Expected: ${order.str('expected_on')}'),
                    if (order.str('notes') != null &&
                        order.str('notes')!.isNotEmpty)
                      Text('Notes: ${order.str('notes')}'),
                    const SizedBox(height: 12),
                    Text(
                      'Lines',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    if (lines is! List || lines.isEmpty)
                      const Text('No lines on this order.')
                    else
                      for (final line in lines)
                        if (line is Map)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              '${line.cast<String, Object?>().decimal('quantity') ?? 0} '
                              '× ${Fmt.moneyMinor(line.cast<String, Object?>().integer('unit_price_minor'), currency: order.str('currency'))}'
                              ' · fulfilled '
                              '${line.cast<String, Object?>().decimal('fulfilled_quantity') ?? 0}'
                              ' · tax '
                              '${((line.cast<String, Object?>().integer('tax_rate_bps') ?? 0) / 100).toStringAsFixed(0)}%',
                            ),
                          ),
                    if (order.date('created_at') != null)
                      Text(
                        'Created ${Fmt.dateTime(order.date('created_at'))}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    if (order.date('updated_at') != null)
                      Text(
                        'Updated ${Fmt.dateTime(order.date('updated_at'))}',
                        style: Theme.of(context).textTheme.bodySmall,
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

class _OrderCreateDialog extends ConsumerStatefulWidget {
  const _OrderCreateDialog();

  @override
  ConsumerState<_OrderCreateDialog> createState() => _OrderCreateDialogState();
}

class _OrderCreateDialogState extends ConsumerState<_OrderCreateDialog> {
  String _kind = 'purchase';
  String? _partyId;
  String? _itemId;
  String? _warehouseId;
  final _quantity = TextEditingController(text: '1');
  final _price = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final price = parseMoneyToMinor(_price.text);
    final quantity = double.tryParse(_quantity.text.trim());
    if (_partyId == null || _itemId == null) {
      setState(() => _error = 'Choose a party and an inventory item');
      return;
    }
    if (price == null || quantity == null || quantity <= 0) {
      setState(() => _error = 'Enter a valid quantity and unit price');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref.read(opsRepositoryProvider).create('orders', {
      'party_id': _partyId,
      'kind': _kind,
      if (_warehouseId != null) 'warehouse_id': _warehouseId,
      'lines': [
        {'item_id': _itemId, 'quantity': quantity, 'unit_price_minor': price},
      ],
    });
    if (!mounted) return;
    final failure = result.failureOrNull;
    if (failure == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final parties = ref.watch(
      opsListProvider((resource: 'parties', query: '', kind: null)),
    );
    final warehouses = ref.watch(
      opsListProvider((resource: 'warehouses', query: '', kind: null)),
    );
    final items = ref.watch(opsItemsProvider);
    Widget picker(
      AsyncValue<List<JsonMap>> source,
      String label,
      String? value,
      ValueChanged<String?> onChanged, {
      bool optional = false,
    }) {
      return source.when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) =>
            Text(asFailure(error, 'Could not load $label.').message),
        data: (rows) => rows.isEmpty && !optional
            ? Text('Add $label first (CRM / Inventory).')
            : DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: value,
                decoration: InputDecoration(labelText: label),
                items: [
                  if (optional)
                    const DropdownMenuItem<String>(child: Text('None')),
                  for (final row in rows)
                    DropdownMenuItem(
                      value: row.str('id'),
                      child: Text(row.str('name') ?? 'Record'),
                    ),
                ],
                onChanged: onChanged,
              ),
      );
    }

    return AlertDialog(
      title: const Text('New order'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _kind,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(value: 'purchase', child: Text('Purchase')),
                  DropdownMenuItem(value: 'sales', child: Text('Sales')),
                ],
                onChanged: (value) =>
                    setState(() => _kind = value ?? 'purchase'),
              ),
              const SizedBox(height: 12),
              picker(
                parties,
                'Customer / supplier',
                _partyId,
                (value) => setState(() => _partyId = value),
              ),
              const SizedBox(height: 12),
              picker(
                items,
                'Inventory item',
                _itemId,
                (value) => setState(() => _itemId = value),
              ),
              const SizedBox(height: 12),
              picker(
                warehouses,
                'Warehouse (optional)',
                _warehouseId,
                (value) => setState(() => _warehouseId = value),
                optional: true,
              ),
              const SizedBox(height: 12),
              WorkspaceField(
                controller: _quantity,
                label: 'Quantity',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 12),
              WorkspaceField(
                controller: _price,
                label: 'Unit price',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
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
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Create'),
        ),
      ],
    );
  }
}

/// Financial + inventory + marketing reports and lead scores.
class OpsReportsPage extends ConsumerWidget {
  const OpsReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final financial = ref.watch(opsReportProvider('reports/financial'));
    final valuation = ref.watch(
      opsReportProvider('reports/inventory-valuation'),
    );
    final performance = ref.watch(opsReportProvider('marketing/performance'));
    final scores = ref.watch(opsReportProvider('lead-scores'));

    Widget section(
      String title,
      AsyncValue<JsonMap> value,
      Widget Function(JsonMap data) builder,
    ) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            value.when(
              loading: () => const SkeletonList(rows: 2, shrinkWrap: true),
              error: (error, _) => WorkspaceUnavailable(
                section: title,
                failure: asFailure(error, 'Could not load $title.'),
                onRetry: () => ref.invalidate(opsReportProvider),
              ),
              data: builder,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(opsReportProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const PageHeader(
            title: 'Reports',
            subtitle: 'P&L, cash flow, AR/AP, valuation, ROI, lead scores',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  section('Profit & loss / cash flow', financial, (data) {
                    final currencies = data.nestedList('currencies');
                    if (currencies.isEmpty) {
                      return const Text('No financial activity yet.');
                    }
                    return Column(
                      children: [
                        for (final row in currencies)
                          Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              minTileHeight: 64,
                              title: Text(
                                '${row.str('currency') ?? ''} · net '
                                '${_money(row, 'net_profit_minor')}',
                              ),
                              subtitle: Text(
                                'Revenue ${_money(row, 'revenue_minor')} · '
                                'expenses ${_money(row, 'expenses_minor')} · '
                                'margin ${Fmt.percent(row.decimal('profit_margin_percent'))}\n'
                                'Receivable ${_money(row, 'accounts_receivable_minor')} · '
                                'payable ${_money(row, 'accounts_payable_minor')}',
                              ),
                            ),
                          ),
                      ],
                    );
                  }),
                  section('Inventory valuation', valuation, (data) {
                    final byCurrency = data.nestedList('by_currency');
                    final alerts = data.nestedList('low_stock_alerts');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (byCurrency.isEmpty)
                          const Text('No inventory value yet.'),
                        for (final row in byCurrency)
                          ListTile(
                            minTileHeight: 48,
                            title: Text(
                              '${row.str('currency') ?? ''} value '
                              '${_money(row, 'value_minor')}',
                            ),
                            subtitle: Text(
                              '${row.integer('items') ?? 0} items · '
                              '${row.decimal('total_units') ?? 0} units',
                            ),
                          ),
                        if (alerts.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Low-stock alerts (${alerts.length})',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          for (final alert in alerts.take(10))
                            ListTile(
                              minTileHeight: 48,
                              leading: const Icon(Icons.warning_amber_outlined),
                              title: Text(alert.str('name') ?? 'Item'),
                              subtitle: Text(
                                '${alert.decimal('quantity') ?? 0} '
                                '${alert.str('unit') ?? ''} left '
                                '(threshold ${alert.decimal('low_stock_threshold') ?? 0})',
                              ),
                            ),
                        ],
                      ],
                    );
                  }),
                  section('Marketing performance', performance, (data) {
                    final campaigns = data.nestedList('by_campaign');
                    final sources = data.nestedList('attribution_by_source');
                    if (campaigns.isEmpty && sources.isEmpty) {
                      return const Text('No campaign performance yet.');
                    }
                    return Column(
                      children: [
                        for (final row in campaigns.take(10))
                          ListTile(
                            minTileHeight: 56,
                            title: Text(row.str('name') ?? 'Campaign'),
                            subtitle: Text(
                              'Spent ${_money(row, 'spent_minor')} · '
                              'revenue ${_money(row, 'revenue_minor')} · '
                              'ROI ${Fmt.percent(row.decimal('roi_percent'))} · '
                              'conversion ${Fmt.percent(row.decimal('conversion_rate'))}',
                            ),
                          ),
                        for (final row in sources.take(10))
                          ListTile(
                            minTileHeight: 56,
                            title: Text(
                              'Source: ${row.str('source') ?? ''}'
                              '${row.str('medium') == null ? '' : ' / ${row.str('medium')}'}',
                            ),
                            subtitle: Text(
                              '${row.integer('conversions_count') ?? 0} conversions · '
                              'revenue ${_money(row, 'revenue_minor')} · '
                              'ROI ${Fmt.percent(row.decimal('roi_percent'))}',
                            ),
                          ),
                      ],
                    );
                  }),
                  section('Lead scores', scores, (data) {
                    final items = data.nestedList('items');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (data.str('formula') != null)
                          Text(
                            data.str('formula')!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        const SizedBox(height: 8),
                        if (items.isEmpty)
                          const Text('No parties to score yet.'),
                        for (final row in items.take(20))
                          ListTile(
                            minTileHeight: 56,
                            title: Text(row.str('name') ?? 'Party'),
                            subtitle: Text(
                              'Engagement ${row.integer('engagement_points') ?? 0} · '
                              'recency ${row.integer('recency_points') ?? 0} · '
                              'value ${row.integer('value_points') ?? 0} · '
                              'completeness ${row.integer('completeness_points') ?? 0}',
                            ),
                            trailing: Text(
                              '${row.integer('score') ?? 0}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
