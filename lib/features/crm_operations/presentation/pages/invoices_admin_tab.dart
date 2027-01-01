import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/public_widgets.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/step_up_retry.dart';
import 'package:material_ui/material_ui.dart';

/// Staff invoice lifecycle: list, detail, create, full
/// edit (PUT), notes patch (PATCH — the server takes the full
/// record, there is no partial body), draft-only delete, status
/// transitions, send (rotates the share link, emails when SMTP is
/// configured) and the printable HTML document.
///
/// The tab renders — and fetches — only with `payments.view`; every
/// write needs `payments.manage`. Only drafts can be edited or
/// deleted and order-linked invoices are refused by the server;
/// those errors surface verbatim. Paid/void are terminal. Nothing
/// is cached: every mutation refreshes from the server response.
class InvoicesAdminTab extends ConsumerStatefulWidget {
  const InvoicesAdminTab({super.key});

  @override
  ConsumerState<InvoicesAdminTab> createState() => _InvoicesAdminTabState();
}

class _InvoicesAdminTabState extends ConsumerState<InvoicesAdminTab> {
  String? _statusFilter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canManage = capabilities.has(Perm.paymentsManage);
    final invoices = ref.watch(adminInvoicesProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminInvoicesProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Staff invoices',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (canManage)
                      FilledButton.icon(
                        onPressed: () => _create(context),
                        icon: const Icon(Icons.add),
                        label: const Text('New invoice'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Drafts can be edited or deleted. Sending rotates '
                  'the customer share link and emails it when mail '
                  'is configured; the server reports the outcome.',
                ),
                const SizedBox(height: 14),
                SearchField(
                  hint: 'Search number, customer, company or email',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in const [
                      null,
                      'draft',
                      'sent',
                      'unpaid',
                      'overdue',
                      'paid',
                      'void',
                    ])
                      ChoiceChip(
                        label: Text(status ?? 'All'),
                        selected: _statusFilter == status,
                        onSelected: (_) =>
                            setState(() => _statusFilter = status),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                invoices.when(
                  data: (page) {
                    final visible = [
                      for (final invoice in page.items)
                        if (_matches(invoice)) invoice,
                    ];
                    if (page.items.isEmpty) {
                      return const EmptyState(
                        compact: true,
                        icon: Icons.receipt_long_outlined,
                        title: 'No invoices',
                        message:
                            'Invoices you create or issue from orders '
                            'will appear here.',
                      );
                    }
                    if (visible.isEmpty) {
                      return const EmptyState(
                        compact: true,
                        icon: Icons.search_off_outlined,
                        title: 'No matches',
                        message:
                            'No loaded invoice matches this filter. '
                            'Clear the search or pick another status.',
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final invoice in visible) ...[
                          _InvoiceCard(invoice: invoice, canManage: canManage),
                          const SizedBox(height: 10),
                        ],
                        if (page.hasMore)
                          Text(
                            'Showing ${page.items.length} of '
                            '${page.total} invoices.',
                          ),
                      ],
                    );
                  },
                  loading: () => const SkeletonList(shrinkWrap: true),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(adminInvoicesProvider),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _matches(AdminInvoice invoice) {
    if (_statusFilter != null && invoice.status != _statusFilter) {
      return false;
    }
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    final haystack = [
      invoice.number,
      invoice.customerName,
      invoice.customerCompany,
      invoice.customerEmail,
    ].whereType<String>().join(' ').toLowerCase();
    return haystack.contains(query);
  }

  Future<void> _create(BuildContext context) async {
    final saved = await _showInvoiceForm(
      context,
      ref,
      title: 'New invoice',
      submitLabel: 'Create draft',
      initial: null,
      onSubmit: (input) async {
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Creating an invoice',
          action: () =>
              ref.read(operationsRepositoryProvider).createAdminInvoice(input),
        );
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (saved && context.mounted) {
      ref.invalidate(adminInvoicesProvider);
      showSnack(context, 'Invoice created as draft.');
    }
  }
}

class _InvoiceCard extends ConsumerWidget {
  const _InvoiceCard({required this.invoice, required this.canManage});
  final AdminInvoice invoice;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.receipt_long_outlined),
        title: Text(
          'Invoice ${invoice.number ?? ''} · ${invoice.customerName ?? ''}',
        ),
        subtitle: Text(
          '${Fmt.moneyMinor(invoice.totalMinor, currency: invoice.currency)}'
          ' · ${Fmt.date(invoice.createdAt)}'
          '${invoice.dueDate == null ? '' : ' · due ${invoice.dueDate}'}',
        ),
        trailing: StatusChip(status: invoice.status),
        onTap: () => _openDetail(context, ref, invoice, canManage),
      ),
    );
  }
}

Future<void> _openDetail(
  BuildContext context,
  WidgetRef ref,
  AdminInvoice invoice,
  bool canManage,
) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (context) =>
        _InvoiceDetailDialog(invoiceId: invoice.id, canManage: canManage),
  );
  if (changed == true && context.mounted) {
    ref.invalidate(adminInvoicesProvider);
  }
}

/// Detail loads the single-invoice endpoint on open (line items and
/// current status), then offers exactly the actions the server
/// state machine allows for that status.
class _InvoiceDetailDialog extends ConsumerStatefulWidget {
  const _InvoiceDetailDialog({
    required this.invoiceId,
    required this.canManage,
  });
  final String invoiceId;
  final bool canManage;

  @override
  ConsumerState<_InvoiceDetailDialog> createState() =>
      _InvoiceDetailDialogState();
}

class _InvoiceDetailDialogState extends ConsumerState<_InvoiceDetailDialog> {
  AdminInvoice? _invoice;
  Failure? _failure;
  bool _busy = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await ref
        .read(operationsRepositoryProvider)
        .adminInvoice(widget.invoiceId);
    if (!mounted) return;
    result.fold(
      (invoice) => setState(() {
        _invoice = invoice;
        _failure = null;
      }),
      (failure) => setState(() => _failure = failure),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invoice = _invoice;
    return AlertDialog(
      title: Text(
        invoice == null ? 'Invoice' : 'Invoice ${invoice.number ?? invoice.id}',
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: _failure != null
              ? ErrorState(failure: _failure!, onRetry: _load)
              : invoice == null
              ? const LoadingState()
              : _detail(context, invoice),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(_changed),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _detail(BuildContext context, AdminInvoice invoice) {
    final canManage = widget.canManage;
    final nextStatuses = allowedInvoiceStatuses(invoice.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                invoice.customerName ?? '—',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            StatusChip(status: invoice.status),
          ],
        ),
        const SizedBox(height: 10),
        DetailRows(
          rows: [
            ('Email', invoice.customerEmail),
            ('Company', invoice.customerCompany),
            ('Address', invoice.customerAddress),
            ('Issued', invoice.issueDate),
            ('Due', invoice.dueDate),
            (
              'Sent',
              invoice.sentAt == null ? null : Fmt.dateTime(invoice.sentAt),
            ),
            (
              'Paid',
              invoice.paidAt == null ? null : Fmt.dateTime(invoice.paidAt),
            ),
            (
              'Subtotal',
              Fmt.moneyMinor(invoice.subtotalMinor, currency: invoice.currency),
            ),
            ('Discount', '${invoice.discountPercent}%'),
            ('Tax', '${invoice.taxPercent}%'),
            (
              'Total',
              Fmt.moneyMinor(invoice.totalMinor, currency: invoice.currency),
            ),
            ('Notes', invoice.notes),
          ],
        ),
        const SizedBox(height: 12),
        Text('Line items', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        if (invoice.items.isEmpty)
          const Text('No line items on this invoice.')
        else
          for (final item in invoice.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(child: Text(item.str('description') ?? '—')),
                  Text(
                    '${_quantity(item.decimal('quantity'))} × '
                    '${Fmt.moneyMinor(item.integer('unit_amount_minor'), currency: invoice.currency)}',
                  ),
                ],
              ),
            ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _print(invoice),
              icon: const Icon(Icons.print_outlined),
              label: const Text('Print document'),
            ),
            if (canManage && !invoice.isVoid)
              FilledButton.icon(
                onPressed: _busy ? null : () => _send(invoice),
                icon: const Icon(Icons.send_outlined),
                label: const Text('Send to customer'),
              ),
            if (canManage && invoice.isDraft) ...[
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _edit(invoice),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit draft'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _editNotes(invoice),
                icon: const Icon(Icons.note_alt_outlined),
                label: const Text('Edit notes'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _delete(invoice),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete draft'),
              ),
            ],
          ],
        ),
        if (canManage && nextStatuses.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Move status', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final status in nextStatuses)
                ChoiceChip(
                  label: Text('Mark $status'),
                  selected: false,
                  onSelected: _busy ? null : (_) => _setStatus(invoice, status),
                ),
            ],
          ),
        ],
        if (canManage && !invoice.isDraft) ...[
          const SizedBox(height: 12),
          const Text(
            'Only draft invoices can be edited or deleted; '
            'void and recreate to change amounts.',
          ),
        ],
      ],
    );
  }

  String _quantity(double? value) {
    if (value == null) return '1';
    return value == value.roundToDouble()
        ? '${value.toInt()}'
        : value.toStringAsFixed(2);
  }

  Future<void> _run(Future<Failure?> Function() action) async {
    setState(() => _busy = true);
    final failure = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    if (failure != null) showSnack(context, failure.message);
  }

  Future<void> _edit(AdminInvoice invoice) async {
    final saved = await _showInvoiceForm(
      context,
      ref,
      title: 'Edit draft invoice',
      submitLabel: 'Save draft',
      initial: invoice,
      onSubmit: (input) async {
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Editing an invoice',
          action: () => ref
              .read(operationsRepositoryProvider)
              .replaceAdminInvoice(invoice.id, input),
        );
        return result.fold((updated) {
          if (mounted) setState(() => _invoice = updated);
          return null;
        }, (failure) => failure);
      },
    );
    if (saved) _changed = true;
  }

  /// PATCH quick edit: the server accepts only the full record, so
  /// the current invoice is resent with the new notes.
  Future<void> _editNotes(AdminInvoice invoice) async {
    final notes = TextEditingController(text: invoice.notes ?? '');
    final saved = await showAdminFormDialog(
      context,
      title: 'Edit invoice notes',
      submitLabel: 'Save notes',
      onDispose: notes.dispose,
      builder: () => TextField(
        controller: notes,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Notes'),
      ),
      onSubmit: () async {
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Editing invoice notes',
          action: () => ref
              .read(operationsRepositoryProvider)
              .patchAdminInvoice(
                invoice.id,
                invoice.toInput(notes: notes.text),
              ),
        );
        return result.fold((updated) {
          if (mounted) setState(() => _invoice = updated);
          return null;
        }, (failure) => failure);
      },
    );
    if (saved) _changed = true;
  }

  Future<void> _delete(AdminInvoice invoice) async {
    final confirmed = await showAdminFormDialog(
      context,
      title: 'Delete draft invoice?',
      submitLabel: 'Delete draft',
      destructive: true,
      builder: () => Text(
        'Invoice ${invoice.number ?? invoice.id} for '
        '${invoice.customerName ?? 'this customer'} will be deleted. '
        'Only drafts can be deleted; this cannot be undone.',
      ),
      onSubmit: () async {
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Deleting an invoice',
          action: () => ref
              .read(operationsRepositoryProvider)
              .deleteAdminInvoice(invoice.id),
        );
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (confirmed && mounted) {
      _changed = true;
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _setStatus(AdminInvoice invoice, String status) async {
    final confirmed = await showAdminFormDialog(
      context,
      title: 'Mark invoice $status?',
      submitLabel: 'Mark $status',
      destructive: status == 'void',
      builder: () => Text(
        'Invoice ${invoice.number ?? invoice.id} moves from '
        '${invoice.status ?? 'unknown'} to $status. '
        '${status == 'paid' || status == 'void' ? 'This is terminal through this screen. ' : ''}'
        'The server enforces the transition and its answer is final.',
      ),
      onSubmit: () async {
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Changing an invoice status',
          action: () => ref
              .read(operationsRepositoryProvider)
              .setAdminInvoiceStatus(invoice.id, status),
        );
        return result.fold((updated) {
          if (mounted) setState(() => _invoice = updated);
          return null;
        }, (failure) => failure);
      },
    );
    if (confirmed) _changed = true;
  }

  Future<void> _send(AdminInvoice invoice) async {
    InvoiceSendResult? outcome;
    final confirmed = await showAdminFormDialog(
      context,
      title: 'Send invoice to customer?',
      submitLabel: 'Send invoice',
      builder: () => Text(
        'A new share link replaces any previous link for invoice '
        '${invoice.number ?? invoice.id}'
        '${invoice.customerEmail == null ? '. No customer email is on file, so only the link is created.' : ' and is emailed to ${invoice.customerEmail} when mail is configured.'}',
      ),
      onSubmit: () async {
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Sending an invoice',
          action: () => ref
              .read(operationsRepositoryProvider)
              .sendAdminInvoice(invoice.id),
        );
        return result.fold((sent) {
          outcome = sent;
          if (mounted) setState(() => _invoice = sent.invoice);
          return null;
        }, (failure) => failure);
      },
    );
    if (!confirmed || !mounted) return;
    _changed = true;
    final sent = outcome;
    if (sent == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Invoice send outcome'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Email status: ${sent.emailStatus ?? 'unknown'}'),
            const SizedBox(height: 10),
            const Text('Share link (shown once — sending again replaces it):'),
            const SizedBox(height: 6),
            SelectableText(sent.shareableUrl ?? 'No link returned.'),
          ],
        ),
        actions: [
          if (sent.shareableUrl != null)
            TextButton(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: sent.shareableUrl!),
                );
                if (context.mounted) showSnack(context, 'Link copied.');
              },
              child: const Text('Copy link'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  /// The print endpoint returns an HTML document. It is shown and
  /// shared as HTML exactly as the server produced it — never
  /// dressed up as a PDF.
  Future<void> _print(AdminInvoice invoice) async {
    await _run(() async {
      final result = await ref
          .read(operationsRepositoryProvider)
          .printAdminInvoice(invoice.id);
      return result.fold((html) {
        if (mounted) _showPrintDocument(invoice, html);
        return null;
      }, (failure) => failure);
    });
  }

  Future<void> _showPrintDocument(AdminInvoice invoice, String html) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Printable invoice ${invoice.number ?? ''}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'The server returns this invoice as an HTML '
                  'document. Copy or share it as-is and print or '
                  'save it from a browser.',
                ),
                const SizedBox(height: 12),
                SelectableText(
                  html,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: html));
              if (context.mounted) showSnack(context, 'HTML copied.');
            },
            child: const Text('Copy HTML'),
          ),
          TextButton(
            onPressed: () => shareText(
              html,
              subject: 'LeadTend invoice ${invoice.number ?? ''}',
            ),
            child: const Text('Share'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

/// Create/edit form over the full InvoiceInput. Provider checkout
/// ids are never edited here (Paddle/MoonPay stay disabled until
/// their providers are approved); existing ids round-trip verbatim.
Future<bool> _showInvoiceForm(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String submitLabel,
  required AdminInvoice? initial,
  required Future<Failure?> Function(InvoiceInput input) onSubmit,
}) async {
  final number = TextEditingController(text: initial?.number ?? '');
  final customerName = TextEditingController(text: initial?.customerName ?? '');
  final customerEmail = TextEditingController(
    text: initial?.customerEmail ?? '',
  );
  final customerCompany = TextEditingController(
    text: initial?.customerCompany ?? '',
  );
  final customerAddress = TextEditingController(
    text: initial?.customerAddress ?? '',
  );
  final dueDate = TextEditingController(text: initial?.dueDate ?? '');
  final discount = TextEditingController(
    text: '${initial?.discountPercent ?? 0}',
  );
  final tax = TextEditingController(text: '${initial?.taxPercent ?? 0}');
  final notes = TextEditingController(text: initial?.notes ?? '');
  final lines = <_LineControllers>[
    if (initial == null || initial.items.isEmpty)
      _LineControllers()
    else
      for (final item in initial.items)
        _LineControllers(
          description: item.str('description') ?? '',
          quantity: item.decimal('quantity') ?? 1,
          unitMinor: item.integer('unit_amount_minor') ?? 0,
          serviceCode: item.str('service_code'),
        ),
  ];
  final controllers = [
    number,
    customerName,
    customerEmail,
    customerCompany,
    customerAddress,
    dueDate,
    discount,
    tax,
    notes,
  ];

  InvoiceInput read() => InvoiceInput(
    number: initial == null ? number.text : initial.number,
    customerName: customerName.text,
    customerEmail: customerEmail.text,
    customerCompany: customerCompany.text,
    customerAddress: customerAddress.text,
    discountPercent: int.tryParse(discount.text.trim()) ?? -1,
    taxPercent: int.tryParse(tax.text.trim()) ?? -1,
    dueDate: dueDate.text,
    notes: notes.text,
    paddlePriceId: initial?.paddlePriceId,
    moonpayPaylinkId: initial?.moonpayPaylinkId,
    moonpayPaylinkUrl: initial?.moonpayPaylinkUrl,
    items: [for (final line in lines) line.read()],
  );

  return showAdminFormDialog(
    context,
    title: title,
    submitLabel: submitLabel,
    onDispose: () {
      for (final controller in controllers) {
        controller.dispose();
      }
      for (final line in lines) {
        line.dispose();
      }
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (initial == null)
            TextField(
              controller: number,
              decoration: const InputDecoration(
                labelText: 'Invoice number (optional)',
                helperText: 'Leave empty and the server generates one.',
              ),
            )
          else
            Text(
              'Invoice ${initial.number ?? initial.id} — the number '
              'cannot be changed after creation.',
            ),
          const SizedBox(height: 12),
          TextField(
            controller: customerName,
            decoration: const InputDecoration(labelText: 'Customer name *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: customerEmail,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Customer email'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: customerCompany,
            decoration: const InputDecoration(labelText: 'Customer company'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: customerAddress,
            decoration: const InputDecoration(labelText: 'Customer address'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: dueDate,
            decoration: const InputDecoration(
              labelText: 'Due date (YYYY-MM-DD, optional)',
            ),
          ),
          const SizedBox(height: 16),
          Text('Line items', style: Theme.of(context).textTheme.titleSmall),
          for (var i = 0; i < lines.length; i++) ...[
            const SizedBox(height: 10),
            // Description on its own row, quantity and unit
            // price below: squeezing all three into one row
            // left the quantity field under the 48dp tap
            // target on a narrow phone.
            TextField(
              controller: lines[i].description,
              decoration: InputDecoration(labelText: 'Description ${i + 1} *'),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: lines[i].quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Qty'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: lines[i].unitUsd,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Unit price (USD)',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove line',
                  onPressed: lines.length <= 1
                      ? null
                      : () => setState(() => lines.removeAt(i).dispose()),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ],
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: lines.length >= 100
                  ? null
                  : () => setState(() => lines.add(_LineControllers())),
              icon: const Icon(Icons.add),
              label: const Text('Add line item'),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AdminIntField(
                  controller: discount,
                  label: 'Discount % (0-100)',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AdminIntField(controller: tax, label: 'Tax % (0-100)'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: notes,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Totals are computed by the server. Card checkout stays '
            'disabled until a payment provider is approved for '
            'LeadTend products.',
          ),
        ],
      ),
    ),
    onSubmit: () async {
      final input = read();
      final problem = input.validate();
      if (problem != null) return ValidationFailure(problem);
      return onSubmit(input);
    },
  );
}

final class _LineControllers {
  _LineControllers({
    String description = '',
    double quantity = 1,
    int unitMinor = 0,
    this.serviceCode,
  }) : description = TextEditingController(text: description),
       quantity = TextEditingController(
         text: quantity == quantity.roundToDouble()
             ? '${quantity.toInt()}'
             : quantity.toStringAsFixed(2),
       ),
       unitUsd = TextEditingController(
         text: (unitMinor / 100).toStringAsFixed(2),
       );

  final TextEditingController description;
  final TextEditingController quantity;
  final TextEditingController unitUsd;
  final String? serviceCode;

  InvoiceLineInput read() => InvoiceLineInput(
    description: description.text,
    quantity: double.tryParse(quantity.text.trim()) ?? 0,
    // Dollars -> minor units, rounded to the cent the server stores.
    unitAmountMinor: ((double.tryParse(unitUsd.text.trim()) ?? -1) * 100)
        .round(),
    serviceCode: serviceCode,
  );

  void dispose() {
    description.dispose();
    quantity.dispose();
    unitUsd.dispose();
  }
}
