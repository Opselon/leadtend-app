import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/accessible_date_picker.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/checkout_catalog_refunds_sections.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/step_up_retry.dart';
import 'package:material_ui/material_ui.dart';

/// Staff payments: recorded payments against contracts,
/// the platform checkout ledger with catalog sync and refund
/// executions, and unreconciled provider webhook events with
/// reprocess.
///
/// The tab renders — and fetches — only with `payments.view`;
/// recording and reprocessing need `payments.manage`. Each segment
/// fetches lazily, only when selected. The checkout ledger and
/// unreconciled segments are platform-admin only server-side:
/// non-platform staff see the server's 403 verbatim, the segment
/// is not hidden. Recording needs a contract, so the picker reads
/// `GET /contracts` (contracts.view) only when the dialog opens;
/// without contracts.view the dialog says so and fetches nothing.
/// Nothing is cached: mutations refresh after server confirmation.
class PaymentsAdminTab extends ConsumerStatefulWidget {
  const PaymentsAdminTab({super.key});

  @override
  ConsumerState<PaymentsAdminTab> createState() => _PaymentsAdminTabState();
}

class _PaymentsAdminTabState extends ConsumerState<PaymentsAdminTab> {
  int _segment = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: PageBody(
            child: SegmentedButton<int>(
              segments: const [
                // No icons: three labelled segments must fit a
                // phone width without wrapping mid-word.
                ButtonSegment(value: 0, label: Text('Recorded')),
                ButtonSegment(value: 1, label: Text('Checkout')),
                ButtonSegment(value: 2, label: Text('Unreconciled')),
              ],
              selected: {_segment},
              onSelectionChanged: (selection) =>
                  setState(() => _segment = selection.first),
            ),
          ),
        ),
        Expanded(
          // Only the selected segment is built, so only it fetches.
          child: switch (_segment) {
            1 => const _CheckoutSegment(),
            2 => const _UnreconciledSegment(),
            _ => const _RecordedSegment(),
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Recorded payments
// ---------------------------------------------------------------------

class _RecordedSegment extends ConsumerStatefulWidget {
  const _RecordedSegment();

  @override
  ConsumerState<_RecordedSegment> createState() => _RecordedSegmentState();
}

class _RecordedSegmentState extends ConsumerState<_RecordedSegment> {
  String? _statusFilter;

  /// Pages beyond the first, appended by "Load more" (review fix:
  /// history beyond 50 payments must stay reachable).
  List<AdminPayment> _extra = const [];
  int _total = 0;
  bool _loadingMore = false;
  String? _loadMoreError;

  Future<void> _loadMore(int loaded) async {
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    final result = await ref
        .read(operationsRepositoryProvider)
        .adminPayments(status: _statusFilter, offset: loaded);
    if (!mounted) return;
    result.fold(
      (page) => setState(() {
        _extra = [..._extra, ...page.items];
        _total = page.total;
        _loadingMore = false;
      }),
      (failure) => setState(() {
        _loadingMore = false;
        _loadMoreError = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canManage = capabilities.has(Perm.paymentsManage);
    final canPickContracts = capabilities.has(Perm.contractsView);
    final payments = ref.watch(adminPaymentsProvider(_statusFilter ?? ''));
    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _extra = const [];
          _loadMoreError = null;
        });
        ref.invalidate(adminPaymentsProvider(_statusFilter ?? ''));
      },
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
                        'Recorded payments',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (canManage)
                      FilledButton.icon(
                        onPressed: () => _record(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Record payment'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Payments recorded against contracts, in whole '
                  'USD. Recording a payment does not charge anyone — '
                  'it records money already received or expected.',
                ),
                if (canManage && !canPickContracts) ...[
                  const SizedBox(height: 12),
                  const NoticeBanner(
                    message:
                        'Recording a payment needs contracts.view to '
                        'pick the contract. Your role does not include '
                        'it, so the contract picker cannot load.',
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in const [null, ...PaymentStatus.known])
                      ChoiceChip(
                        label: Text(
                          status == null ? 'All' : Fmt.humanize(status),
                        ),
                        selected: _statusFilter == status,
                        onSelected: (_) => setState(() {
                          _statusFilter = status;
                          _extra = const [];
                          _loadMoreError = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                payments.when(
                  data: (page) {
                    if (page.items.isEmpty) {
                      return const EmptyState(
                        compact: true,
                        icon: Icons.payments_outlined,
                        title: 'No recorded payments',
                        message:
                            'Payments recorded against contracts '
                            'will appear here.',
                      );
                    }
                    final items = [...page.items, ..._extra];
                    final total = _extra.isEmpty ? page.total : _total;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final payment in items) ...[
                          _PaymentCard(payment: payment),
                          const SizedBox(height: 10),
                        ],
                        if (items.length < total) ...[
                          Text(
                            'Showing ${items.length} of $total '
                            'payments.',
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _loadingMore
                                ? null
                                : () => _loadMore(items.length),
                            child: Text(
                              _loadingMore ? 'Loading…' : 'Load more payments',
                            ),
                          ),
                        ],
                        if (_loadMoreError != null) ...[
                          const SizedBox(height: 8),
                          NoticeBanner(message: _loadMoreError!, isError: true),
                        ],
                      ],
                    );
                  },
                  loading: () => const SkeletonList(shrinkWrap: true),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(
                      adminPaymentsProvider(_statusFilter ?? ''),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _record(BuildContext context) async {
    final canPickContracts = ref
        .read(capabilitiesProvider)
        .has(Perm.contractsView);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _RecordPaymentDialog(canPickContracts: canPickContracts),
    );
    if (saved == true && context.mounted) {
      ref.invalidate(adminPaymentsProvider);
      showSnack(context, 'Payment recorded.');
    }
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});
  final AdminPayment payment;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (payment.method != null) payment.method!,
      if (payment.reference != null) 'ref ${payment.reference}',
      if (payment.notes != null) payment.notes!,
    ].join(' · ');
    return Card(
      child: ListTile(
        leading: const Icon(Icons.payments_outlined),
        title: Text(
          '${Fmt.moneyUsd(payment.amountUsd)} · '
          '${Fmt.date(payment.paidAt)}',
        ),
        subtitle: Text(
          [
            if (details.isNotEmpty) details,
            if (payment.contractId != null) 'Contract ${payment.contractId}',
          ].join('\n'),
        ),
        isThreeLine: details.isNotEmpty,
        trailing: StatusChip(status: payment.status),
      ),
    );
  }
}

/// Record-payment form. The contract picker fetches `GET
/// /contracts` lazily on dialog open and only with contracts.view;
/// without it no fetch happens and the form cannot submit.
class _RecordPaymentDialog extends ConsumerStatefulWidget {
  const _RecordPaymentDialog({required this.canPickContracts});
  final bool canPickContracts;

  @override
  ConsumerState<_RecordPaymentDialog> createState() =>
      _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends ConsumerState<_RecordPaymentDialog> {
  final _amount = TextEditingController();
  final _method = TextEditingController();
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  List<AdminContract>? _contracts;
  int _contractsTotal = 0;
  bool _loadingMoreContracts = false;
  Failure? _contractsFailure;
  String? _contractId;
  String _status = PaymentStatus.recorded;
  DateTime? _paidAt;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.canPickContracts) _loadContracts();
  }

  @override
  void dispose() {
    _amount.dispose();
    _method.dispose();
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadContracts() async {
    final result = await ref
        .read(operationsRepositoryProvider)
        .adminContracts();
    if (!mounted) return;
    result.fold(
      (page) => setState(() {
        _contracts = page.items;
        _contractsTotal = page.total;
        _contractsFailure = null;
      }),
      (failure) => setState(() => _contractsFailure = failure),
    );
  }

  /// Review fix: contracts beyond the first page (50) must stay
  /// selectable, so the picker can append further pages.
  Future<void> _loadMoreContracts() async {
    final loaded = _contracts?.length ?? 0;
    setState(() => _loadingMoreContracts = true);
    final result = await ref
        .read(operationsRepositoryProvider)
        .adminContracts(offset: loaded);
    if (!mounted) return;
    result.fold(
      (page) => setState(() {
        _contracts = [...?_contracts, ...page.items];
        _contractsTotal = page.total;
        _loadingMoreContracts = false;
      }),
      (failure) => setState(() {
        _loadingMoreContracts = false;
        _error = failure.message;
      }),
    );
  }

  Future<void> _submit() async {
    final amount = parsePositiveInt(_amount.text);
    if (_contractId == null) {
      setState(() => _error = 'Pick a contract.');
      return;
    }
    if (amount == null) {
      setState(() => _error = 'Amount must be greater than 0 USD.');
      return;
    }
    final input = PaymentInput(
      contractId: _contractId!,
      amountUsd: amount,
      status: _status,
      paidAt: _paidAt,
      method: _method.text,
      reference: _reference.text,
      notes: _notes.text,
    );
    final problem = input.validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Recording a payment',
      action: () =>
          ref.read(operationsRepositoryProvider).recordAdminPayment(input),
    );
    if (!mounted) return;
    result.fold((_) => Navigator.of(context).pop(true), (failure) {
      setState(() {
        _busy = false;
        _error = failure.message;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final contracts = _contracts;
    return AlertDialog(
      title: const Text('Record payment'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              if (!widget.canPickContracts)
                const NoticeBanner(
                  message:
                      'Recording a payment needs contracts.view to '
                      'pick the contract. Your role does not include '
                      'it, so no contract list was loaded.',
                )
              else if (_contractsFailure != null)
                ErrorState(failure: _contractsFailure!, onRetry: _loadContracts)
              else if (contracts == null)
                const LoadingState(label: 'Loading contracts…')
              else if (contracts.isEmpty)
                const EmptyState(
                  compact: true,
                  icon: Icons.description_outlined,
                  title: 'No contracts',
                  message:
                      'There is no contract to record a payment '
                      'against yet.',
                )
              else
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _contractId,
                  decoration: const InputDecoration(labelText: 'Contract'),
                  items: [
                    for (final contract in contracts)
                      DropdownMenuItem(
                        value: contract.id,
                        child: Text(
                          '${contract.title ?? contract.id} · '
                          '${Fmt.moneyUsd(contract.contractValueUsd)}'
                          '${contract.status == null ? '' : ' · ${Fmt.humanize(contract.status)}'}',
                        ),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _contractId = value),
                ),
              if (contracts != null && contracts.length < _contractsTotal) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _loadingMoreContracts ? null : _loadMoreContracts,
                  child: Text(
                    _loadingMoreContracts
                        ? 'Loading…'
                        : 'Load more contracts '
                              '(${contracts.length} of $_contractsTotal)',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              AdminIntField(
                controller: _amount,
                label: 'Amount (whole USD)',
                helperText: 'Must be greater than 0.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: [
                  for (final status in PaymentStatus.known)
                    DropdownMenuItem(
                      value: status,
                      child: Text(Fmt.humanize(status)),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _status = value);
                        }
                      },
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(
                  _paidAt == null
                      ? 'Paid date: today (server default)'
                      : 'Paid ${Fmt.date(_paidAt)}',
                ),
                trailing: TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final picked = await showAccessibleDatePicker(
                            context: context,
                            initialDate: _paidAt ?? DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                          );
                          if (picked != null && mounted) {
                            setState(() => _paidAt = picked);
                          }
                        },
                  child: const Text('Change'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _method,
                decoration: const InputDecoration(
                  labelText: 'Method (optional)',
                  hintText: 'e.g. bank transfer',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reference,
                decoration: const InputDecoration(
                  labelText: 'Reference (optional)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: _busy || !widget.canPickContracts ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Record payment'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Checkout ledger (platform-admin only server-side)
// ---------------------------------------------------------------------

class _CheckoutSegment extends ConsumerStatefulWidget {
  const _CheckoutSegment();

  @override
  ConsumerState<_CheckoutSegment> createState() => _CheckoutSegmentState();
}

class _CheckoutSegmentState extends ConsumerState<_CheckoutSegment> {
  /// Bumped on pull-to-refresh so the catalog-sync and refund
  /// sections reload with the ledger.
  int _epoch = 0;

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(checkoutLedgerProvider);
    return RefreshIndicator(
      onRefresh: () async {
        setState(() => _epoch++);
        ref.invalidate(checkoutLedgerProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Checkout ledger',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Provider checkout payments and subscriptions for '
                  'LeadTend products only. This ledger is '
                  'platform-admin only; other staff roles are '
                  'refused by the server. Card checkout stays '
                  'disabled until a provider (Paddle or MoonPay) is '
                  'approved and activated — nothing here can charge '
                  'a customer.',
                ),
                const SizedBox(height: 16),
                ledger.when(
                  data: (data) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ledgerBody(context, data),
                      const SizedBox(height: 20),
                      // Catalog sync + refunds load only once the
                      // platform-admin ledger loaded, so a refused
                      // role sees one honest error, not three.
                      CatalogSyncSection(epoch: _epoch),
                      const SizedBox(height: 16),
                      RefundExecutionsSection(epoch: _epoch),
                      const SizedBox(height: 16),
                      BillingNoticeDispatchSection(epoch: _epoch),
                    ],
                  ),
                  loading: () => const SkeletonList(shrinkWrap: true),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(checkoutLedgerProvider),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ledgerBody(BuildContext context, CheckoutLedger data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NoticeBanner(
          message:
              '${data.unreconciledCount} unreconciled webhook '
              '${data.unreconciledCount == 1 ? 'event' : 'events'} '
              'waiting in the Unreconciled segment.',
        ),
        const SizedBox(height: 16),
        Text(
          'Checkout payments (${data.total})',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        if (data.payments.isEmpty)
          const EmptyState(
            compact: true,
            icon: Icons.receipt_long_outlined,
            title: 'No checkout payments',
            message:
                'Verified provider payments will appear here once '
                'checkout is activated.',
          )
        else
          for (final payment in data.payments) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(
                  '${Fmt.humanize(payment.provider)} · '
                  '${Fmt.moneyMinor(payment.amountMinor, currency: payment.currency)}'
                  '${payment.planKey == null ? '' : ' · ${payment.planKey}'}',
                ),
                subtitle: Text(
                  [
                    if (payment.buyerEmail != null) payment.buyerEmail!,
                    if (payment.orderId != null) 'order ${payment.orderId}',
                    Fmt.dateTime(payment.createdAt),
                    if ((payment.refundedMinor ?? 0) > 0)
                      'refunded ${Fmt.moneyMinor(payment.refundedMinor, currency: payment.currency)}',
                    if (payment.reconciliationNote != null)
                      payment.reconciliationNote!,
                  ].join(' · '),
                ),
                trailing: StatusChip(status: payment.status),
              ),
            ),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 8),
        Text('Subscriptions', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (data.subscriptions.isEmpty)
          const EmptyState(
            compact: true,
            icon: Icons.autorenew_outlined,
            title: 'No subscriptions',
            message: 'Provider subscriptions will appear here.',
          )
        else
          for (final subscription in data.subscriptions) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.autorenew_outlined),
                title: Text(
                  '${Fmt.humanize(subscription.provider)} · '
                  '${subscription.planKey ?? '—'}',
                ),
                subtitle: Text(
                  [
                    if (subscription.buyerEmail != null)
                      subscription.buyerEmail!,
                    if (subscription.currentPeriodEnd != null)
                      'period ends ${Fmt.date(subscription.currentPeriodEnd)}',
                    if (subscription.nextBilledAt != null)
                      'next billed ${Fmt.date(subscription.nextBilledAt)}',
                    if (subscription.cancelAt != null)
                      'cancels ${Fmt.date(subscription.cancelAt)}',
                  ].join(' · '),
                ),
                trailing: StatusChip(status: subscription.status),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Unreconciled webhook events (platform-admin only server-side)
// ---------------------------------------------------------------------

class _UnreconciledSegment extends ConsumerWidget {
  const _UnreconciledSegment();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref.watch(capabilitiesProvider).has(Perm.paymentsManage);
    final events = ref.watch(unreconciledEventsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(unreconciledEventsProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Unreconciled events',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Provider webhook events that did not reconcile '
                  'yet. This list is platform-admin only; other '
                  'staff roles are refused by the server. '
                  'Reprocessing replays the stored payload on the '
                  'server and is idempotent — it never double-applies '
                  'a payment.',
                ),
                const SizedBox(height: 16),
                events.when(
                  data: (page) {
                    if (page.items.isEmpty) {
                      return const EmptyState(
                        compact: true,
                        icon: Icons.verified_outlined,
                        title: 'Nothing unreconciled',
                        message:
                            'Every provider webhook event has '
                            'reconciled.',
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final event in page.items) ...[
                          _EventCard(event: event, canManage: canManage),
                          const SizedBox(height: 10),
                        ],
                        if (page.hasMore)
                          Text(
                            'Showing ${page.items.length} of '
                            '${page.total} events.',
                          ),
                      ],
                    );
                  },
                  loading: () => const SkeletonList(shrinkWrap: true),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(unreconciledEventsProvider),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EventCard extends ConsumerWidget {
  const _EventCard({required this.event, required this.canManage});
  final UnreconciledEvent event;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.sync_problem_outlined),
        title: Text(
          '${Fmt.humanize(event.provider)} · ${event.eventType ?? '—'}',
        ),
        subtitle: Text(
          [
            if (event.eventId != null) event.eventId!,
            'received ${Fmt.dateTime(event.receivedAt)}',
            if ((event.reprocessCount ?? 0) > 0)
              'reprocessed ${event.reprocessCount}×',
            if (event.processingNote != null) event.processingNote!,
          ].join('\n'),
        ),
        isThreeLine: true,
        // Bounded so the status chip wraps at large text
        // instead of overflowing the row on a narrow phone.
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: StatusChip(status: event.reconciliationStatus)),
              if (canManage &&
                  event.provider != null &&
                  event.eventId != null) ...[
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () => _reprocess(context, ref),
                  child: const Text('Reprocess'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reprocess(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reprocess webhook event?'),
        content: Text(
          'Replay the stored ${event.provider} event '
          '${event.eventId} through reconciliation on the server. '
          'This is idempotent and never double-applies a payment.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reprocess'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Reprocessing a payment event',
      action: () => ref
          .read(operationsRepositoryProvider)
          .reprocessUnreconciled(event.provider!, event.eventId!),
    );
    if (!context.mounted) return;
    result.fold((outcome) {
      ref.invalidate(unreconciledEventsProvider);
      ref.invalidate(checkoutLedgerProvider);
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Reprocess result'),
          content: Text(
            [
              if (outcome.status != null) 'Status: ${outcome.status}',
              if (outcome.reconciliation != null) outcome.reconciliation!,
            ].join('\n'),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    }, (failure) => showSnack(context, failure.message));
  }
}
