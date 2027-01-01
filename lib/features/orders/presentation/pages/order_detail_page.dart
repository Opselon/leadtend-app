import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/step_up_retry.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/presentation/controllers/orders_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class OrderDetailPage extends ConsumerStatefulWidget {
  const OrderDetailPage({super.key, required this.orderId});
  final String orderId;

  @override
  ConsumerState<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends ConsumerState<OrderDetailPage> {
  bool _busy = false;

  Future<void> _run(
    Future<Result<Object?>> Function() action, {
    String? success,
  }) async {
    setState(() => _busy = true);
    final result = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      if (success != null) showSnack(context, success);
      ref.invalidate(orderDetailProvider(widget.orderId));
      ref.invalidate(ordersProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  @override
  Widget build(BuildContext context) {
    final orderAsync = ref.watch(orderDetailProvider(widget.orderId));
    return Scaffold(
      appBar: AppBar(title: const Text('Order details')),
      body: orderAsync.when(
        data: (order) => RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(orderDetailProvider(widget.orderId)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionCard(
                      title: order.serviceName,
                      subtitle:
                          '${Fmt.humanize(order.tierKey)} plan · ${order.serviceCode}',
                      trailing: StatusChip(status: order.status),
                      child: DetailRows(
                        rows: [
                          (
                            'Total',
                            Fmt.moneyMinor(
                              order.totalMinor,
                              currency: order.currency,
                            ),
                          ),
                          (
                            'Subtotal',
                            Fmt.moneyMinor(
                              order.subtotalMinor,
                              currency: order.currency,
                            ),
                          ),
                          ('Billing period', Fmt.humanize(order.billingPeriod)),
                          ('Payment status', Fmt.humanize(order.paymentStatus)),
                          ('Payment provider', order.paymentProvider),
                          ('Placed', Fmt.dateTime(order.createdAt)),
                          ('Updated', Fmt.dateTime(order.updatedAt)),
                          ('Agreement version', order.contractVersion),
                          (
                            'Agreement accepted',
                            order.contractAcceptedAt == null
                                ? 'Not yet'
                                : Fmt.dateTime(order.contractAcceptedAt),
                          ),
                          ('Requirements', order.requirements),
                          ('Refund reason', order.refundReason),
                          ('Order ID', order.id),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _ActionsCard(
                      order: order,
                      busy: _busy,
                      onEdit: _canEdit(order) ? () => _edit(order) : null,
                      onContract: () => _showContract(order),
                      onCheckout: () => _checkout(order),
                      onInvoice: () => _run(() async {
                        final result = await runWithStepUpRetry(
                          context,
                          reason: 'Creating an invoice for this order',
                          stepUp: ref.read(profileRepositoryProvider).stepUp,
                          action: () => ref
                              .read(ordersRepositoryProvider)
                              .createInvoice(order.id),
                        );
                        return result.fold(
                          (invoice) => Ok<Object?>(invoice),
                          Err.new,
                        );
                      }, success: 'Invoice created. See Billing.'),
                      onCancel: () async {
                        final confirmed = await confirmDialog(
                          context,
                          title: 'Cancel this order?',
                          message:
                              'Only unpaid orders can be cancelled. This '
                              'cannot be undone.',
                          confirmLabel: 'Cancel order',
                          destructive: true,
                        );
                        if (!confirmed) return;
                        await _run(() async {
                          final result = await runWithStepUpRetry(
                            context,
                            reason: 'Cancelling this order',
                            stepUp: ref.read(profileRepositoryProvider).stepUp,
                            action: () => ref
                                .read(ordersRepositoryProvider)
                                .cancel(order.id),
                          );
                          return result.fold((o) => Ok<Object?>(o), Err.new);
                        }, success: 'Order cancelled.');
                      },
                      onRefund: () => _refund(order),
                    ),
                    if (ref
                        .watch(capabilitiesProvider)
                        .has(Perm.ordersManage)) ...[
                      const SizedBox(height: 16),
                      _StaffStatusCard(
                        order: order,
                        busy: _busy,
                        onTransition: (status, note) => _run(() async {
                          final result = await runWithStepUpRetry(
                            context,
                            reason: 'Changing the order status',
                            stepUp: ref.read(profileRepositoryProvider).stepUp,
                            action: () => ref
                                .read(ordersRepositoryProvider)
                                .setStatus(order.id, status, note: note),
                          );
                          return result.fold((o) => Ok<Object?>(o), Err.new);
                        }, success: 'Order status updated.'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        loading: () => const LoadingState(),
        error: (error, _) => ErrorState(
          failure: error is Failure ? error : UnknownFailure(error.toString()),
          onRetry: () => ref.invalidate(orderDetailProvider(widget.orderId)),
        ),
      ),
    );
  }

  /// `orders.update` + server edit window. A pending order must
  /// be resubmitted after editing and only its customer may
  /// submit, so staff editing another customer's pending order
  /// get no edit control (the server would refuse); staff may
  /// still save another customer's draft.
  bool _canEdit(Order order) {
    if (!order.canEdit) return false;
    if (!ref.read(capabilitiesProvider).has(Perm.ordersUpdate)) {
      return false;
    }
    if (order.isPendingPayment && !_isOwn(order)) return false;
    return true;
  }

  bool _isOwn(Order order) =>
      order.clientUserId != null &&
      ref.read(sessionProvider)?.user.id == order.clientUserId;

  Future<void> _edit(Order order) async {
    final edited = await showDialog<_OrderEdit>(
      context: context,
      builder: (_) => _EditOrderDialog(order: order, isOwn: _isOwn(order)),
    );
    if (edited == null || !mounted) return;
    final confirmed = await confirmDialog(
      context,
      title: edited.submit ? 'Save and submit order?' : 'Save order changes?',
      message: edited.submit
          ? 'The server reprices the order and generates a new '
                'agreement snapshot from your profile. Review and '
                'accept the updated agreement afterwards.'
          : 'The server reprices the order with the same service, '
                'plan and add-ons. The order stays a draft.',
      confirmLabel: edited.submit ? 'Save and submit' : 'Save changes',
    );
    if (!confirmed || !mounted) return;
    await _run(() async {
      final result = await ref
          .read(ordersRepositoryProvider)
          .update(
            order,
            requirements: edited.requirements,
            customization: edited.customization,
            submit: edited.submit,
          );
      return result.fold((o) => Ok<Object?>(o), Err.new);
    }, success: edited.submit ? 'Order submitted.' : 'Order updated.');
  }

  Future<void> _showContract(Order order) async {
    setState(() => _busy = true);
    final result = await ref.read(ordersRepositoryProvider).contract(order.id);
    if (!mounted) return;
    setState(() => _busy = false);
    final contract = result.valueOrNull;
    if (contract == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    final hash = contract.str('contract_hash') ?? order.contractHash ?? '';
    final snapshot = contract['contract_snapshot'];
    final body =
        _contractText(snapshot) ??
        contract.str('body_markdown') ??
        contract.str('body') ??
        'Agreement snapshot is available from LeadTend support.';
    var acceptAgreement = order.contractAcceptedAt != null;
    var acceptRefund = false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Service agreement'),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(body),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    value: acceptAgreement,
                    onChanged: order.contractAcceptedAt != null
                        ? null
                        : (v) => setDialogState(
                            () => acceptAgreement = v ?? false,
                          ),
                    title: const Text('I accept the service agreement'),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  CheckboxListTile(
                    value: acceptRefund,
                    onChanged: order.contractAcceptedAt != null
                        ? null
                        : (v) =>
                              setDialogState(() => acceptRefund = v ?? false),
                    title: const Text(
                      'I accept the Payment, Cancellation and Refund Policy',
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Close'),
            ),
            if (order.contractAcceptedAt == null)
              FilledButton(
                onPressed: acceptAgreement && acceptRefund && hash.isNotEmpty
                    ? () => Navigator.of(context).pop(true)
                    : null,
                child: const Text('Accept agreement'),
              ),
          ],
        ),
      ),
    );
    if (accepted != true || !mounted) return;
    await _run(() async {
      final result = await ref
          .read(ordersRepositoryProvider)
          .acceptContract(
            order.id,
            contractHash: hash,
            acceptAgreement: true,
            acceptPaymentRefund: true,
          );
      return result.fold((o) => Ok<Object?>(o), Err.new);
    }, success: 'Agreement accepted.');
  }

  String? _contractText(Object? snapshot) {
    if (snapshot is String && snapshot.isNotEmpty) return snapshot;
    if (snapshot is Map) {
      final map = asJsonMap(snapshot);
      return map.str('body_markdown') ??
          map.str('body') ??
          map.str('text') ??
          map.entries
              .map((e) => '${Fmt.humanize(e.key)}: ${e.value}')
              .join('\n');
    }
    return null;
  }

  Future<void> _checkout(Order order) async {
    setState(() => _busy = true);
    final result = await ref.read(ordersRepositoryProvider).checkout(order.id);
    if (!mounted) return;
    setState(() => _busy = false);
    final checkout = result.valueOrNull;
    if (checkout == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    final url = checkout.paddleCheckoutUrl ?? checkout.moonpayPaylinkUrl;
    if (!checkout.anyProviderEnabled || url == null) {
      // Honest state: payment providers are not activated yet.
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Payment not available yet'),
          content: Text(
            'Online payment for this order is not activated yet. '
            'Amount due: ${Fmt.moneyMinor(checkout.amountMinor, currency: checkout.currency)}. '
            '${checkout.confirmation ?? 'LeadTend will confirm how to pay; your order and agreement are saved.'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop();
                context.go('/support');
              },
              child: const Text('Contact support'),
            ),
          ],
        ),
      );
      return;
    }
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _refund(Order order) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request a refund'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Reason',
            hintText: 'Tell us what happened',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || reason.isEmpty || !mounted) return;
    await _run(() async {
      final result = await runWithStepUpRetry(
        context,
        reason: 'Requesting a refund',
        stepUp: ref.read(profileRepositoryProvider).stepUp,
        action: () =>
            ref.read(ordersRepositoryProvider).requestRefund(order.id, reason),
      );
      return result.fold((o) => Ok<Object?>(o), Err.new);
    }, success: 'Refund request sent.');
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard({
    required this.order,
    required this.busy,
    required this.onContract,
    required this.onCheckout,
    required this.onInvoice,
    required this.onCancel,
    required this.onRefund,
    this.onEdit,
  });
  final Order order;
  final bool busy;
  final VoidCallback onContract;
  final VoidCallback onCheckout;
  final VoidCallback onInvoice;
  final VoidCallback onCancel;
  final VoidCallback onRefund;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Actions',
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          if (onEdit != null)
            FilledButton.icon(
              onPressed: busy ? null : onEdit,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit order'),
            ),
          FilledButton.icon(
            onPressed: busy ? null : onContract,
            icon: const Icon(Icons.description_outlined),
            label: Text(
              order.contractAcceptedAt == null
                  ? 'Review & accept agreement'
                  : 'View agreement',
            ),
          ),
          if (!order.isPaid)
            FilledButton.icon(
              onPressed: busy ? null : onCheckout,
              icon: const Icon(Icons.payment_outlined),
              label: const Text('Pay now'),
            ),
          OutlinedButton.icon(
            onPressed: busy ? null : onInvoice,
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Create invoice'),
          ),
          if (order.canCancel)
            OutlinedButton.icon(
              onPressed: busy ? null : onCancel,
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancel order'),
            ),
          if (order.isPaid)
            OutlinedButton.icon(
              onPressed: busy ? null : onRefund,
              icon: const Icon(Icons.undo_outlined),
              label: const Text('Request refund'),
            ),
        ],
      ),
    );
  }
}

/// Staff order-status transitions (`orders.manage`).
/// Only transitions the server allows from the current status
/// render; marking paid additionally needs the agreement
/// accepted and an invoice issued server-side, and any refusal
/// shows verbatim. Customers never see this card.
class _StaffStatusCard extends StatefulWidget {
  const _StaffStatusCard({
    required this.order,
    required this.busy,
    required this.onTransition,
  });
  final Order order;
  final bool busy;
  final Future<void> Function(String status, String? note) onTransition;

  @override
  State<_StaffStatusCard> createState() => _StaffStatusCardState();
}

class _StaffStatusCardState extends State<_StaffStatusCard> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final transitions = widget.order.staffTransitions;
    return SectionCard(
      title: 'Staff order status',
      subtitle:
          'Current: ${Fmt.humanize(widget.order.status)}. '
          'Transitions are enforced by the server.',
      child: transitions.isEmpty
          ? const Text('No staff transition is available from this status.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _note,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Decision note (optional)',
                    hintText: 'Stored with the status change',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final status in transitions)
                      OutlinedButton.icon(
                        onPressed: widget.busy
                            ? null
                            : () async {
                                final confirmed = await confirmDialog(
                                  context,
                                  title:
                                      'Move order to '
                                      '${Fmt.humanize(status)}?',
                                  message:
                                      'This changes the order status '
                                      'for the customer and syncs the '
                                      'linked invoice. It cannot be '
                                      'undone from here.',
                                  confirmLabel:
                                      'Move to ${Fmt.humanize(status)}',
                                  destructive:
                                      status == 'cancelled' ||
                                      status == 'refunded',
                                );
                                if (!confirmed || !mounted) return;
                                await widget.onTransition(status, _note.text);
                              },
                        icon: const Icon(Icons.swap_horiz_outlined),
                        label: Text('Move to ${Fmt.humanize(status)}'),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

typedef _OrderEdit = ({
  String? requirements,
  Map<String, String> customization,
  bool submit,
});

/// Edit dialog for `PATCH /orders/{id}`. Service, plan
/// and add-ons are resent unchanged by the repository (PATCH is a
/// full replace); this dialog edits requirements and the closed
/// customization field set the server validates.
class _EditOrderDialog extends StatefulWidget {
  const _EditOrderDialog({required this.order, required this.isOwn});
  final Order order;
  final bool isOwn;

  @override
  State<_EditOrderDialog> createState() => _EditOrderDialogState();
}

class _EditOrderDialogState extends State<_EditOrderDialog> {
  static const _selects = <String, List<String>>{
    'theme': [
      'Clean light',
      'Dark premium',
      'Bold colorful',
      'Minimal corporate',
      'Luxury',
      'Playful',
    ],
    'template': [
      'Modern',
      'Classic',
      'Editorial',
      'Dashboard-first',
      'Landing-first',
      'Custom',
    ],
    'timeline': ['Standard', 'Fast', 'Urgent', 'Flexible'],
    'content_ready': ['Ready', 'Partial', 'Need help'],
  };
  static const _texts = ['brand_colors', 'languages', 'goals', 'notes'];

  late final _requirements = TextEditingController(
    text: widget.order.requirements ?? '',
  );
  late final Map<String, String?> _selectValues = {
    for (final key in _selects.keys)
      key: _selects[key]!.contains(widget.order.customization[key])
          ? widget.order.customization[key]
          : null,
  };
  late final Map<String, TextEditingController> _textControllers = {
    for (final key in _texts)
      key: TextEditingController(text: widget.order.customization[key] ?? ''),
  };
  bool _submitDraft = false;

  bool get _submit =>
      widget.order.isPendingPayment || (widget.isOwn && _submitDraft);

  /// PATCH replaces customization wholesale, so values this
  /// dialog does not represent (unknown keys, or a select value
  /// outside the known options) are preserved verbatim; only
  /// represented fields the user cleared are dropped.
  Map<String, String> _resultCustomization() {
    final original = widget.order.customization;
    return {
      for (final e in original.entries)
        if (!_selects.containsKey(e.key) && !_texts.contains(e.key))
          e.key: e.value,
      for (final e in _selectValues.entries)
        if (e.value != null)
          e.key: e.value!
        else if (original[e.key] != null &&
            !_selects[e.key]!.contains(original[e.key]))
          e.key: original[e.key]!,
      for (final e in _textControllers.entries)
        if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
    };
  }

  @override
  void dispose() {
    _requirements.dispose();
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return AlertDialog(
      scrollable: true,
      title: const Text('Edit order'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${order.serviceName} · ${Fmt.humanize(order.tierKey)} plan'
                '${order.selectedAddons.isEmpty ? '' : ' · ${order.selectedAddons.length} add-on(s) kept'}'
                '. The server reprices on save.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _requirements,
                maxLines: 4,
                maxLength: 4000,
                decoration: const InputDecoration(
                  labelText: 'Requirements',
                  hintText: 'What should we build or deliver?',
                ),
              ),
              for (final entry in _selects.entries) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selectValues[entry.key],
                  decoration: InputDecoration(
                    labelText: Fmt.humanize(entry.key),
                  ),
                  items: [
                    for (final option in entry.value)
                      DropdownMenuItem(value: option, child: Text(option)),
                  ],
                  onChanged: (v) =>
                      setState(() => _selectValues[entry.key] = v),
                ),
              ],
              for (final key in _texts) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _textControllers[key],
                  maxLines: key == 'goals' || key == 'notes' ? 3 : 1,
                  maxLength: key == 'goals' || key == 'notes' ? 2000 : 200,
                  decoration: InputDecoration(labelText: Fmt.humanize(key)),
                ),
              ],
              const SizedBox(height: 8),
              if (order.isPendingPayment)
                const Text(
                  'Saving resubmits this order and generates a new '
                  'agreement snapshot to review and accept.',
                )
              else if (widget.isOwn)
                SwitchListTile(
                  value: _submitDraft,
                  onChanged: (v) => setState(() => _submitDraft = v),
                  title: const Text('Submit after saving'),
                  subtitle: const Text(
                    'Moves the draft to pending payment with an '
                    'agreement snapshot.',
                  ),
                  contentPadding: EdgeInsets.zero,
                )
              else
                const Text(
                  'Only the customer can submit this draft; saving '
                  'keeps it a draft.',
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            requirements: _requirements.text,
            customization: _resultCustomization(),
            submit: _submit,
          )),
          child: Text(_submit ? 'Review & submit' : 'Review & save'),
        ),
      ],
    );
  }
}
