import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/presentation/controllers/orders_controller.dart';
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
    result.fold(
      (_) {
        if (success != null) showSnack(context, success);
        ref.invalidate(orderDetailProvider(widget.orderId));
        ref.invalidate(ordersProvider);
      },
      (failure) => showSnack(context, failure.message),
    );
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
                      onContract: () => _showContract(order),
                      onCheckout: () => _checkout(order),
                      onInvoice: () => _run(
                        () async {
                          final result = await ref
                              .read(ordersRepositoryProvider)
                              .createInvoice(order.id);
                          return result.fold(
                            (invoice) => Ok<Object?>(invoice),
                            Err.new,
                          );
                        },
                        success: 'Invoice created. See Billing.',
                      ),
                      onCancel: () async {
                        final confirmed = await confirmDialog(
                          context,
                          title: 'Cancel this order?',
                          message: 'Only unpaid orders can be cancelled. This '
                              'cannot be undone.',
                          confirmLabel: 'Cancel order',
                          destructive: true,
                        );
                        if (!confirmed) return;
                        await _run(
                          () async {
                            final result = await ref
                                .read(ordersRepositoryProvider)
                                .cancel(order.id);
                            return result.fold(
                              (o) => Ok<Object?>(o),
                              Err.new,
                            );
                          },
                          success: 'Order cancelled.',
                        );
                      },
                      onRefund: () => _refund(order),
                    ),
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
    final body = _contractText(snapshot) ??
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
    await _run(
      () async {
        final result = await ref.read(ordersRepositoryProvider).acceptContract(
              order.id,
              contractHash: hash,
              acceptAgreement: true,
              acceptPaymentRefund: true,
            );
        return result.fold((o) => Ok<Object?>(o), Err.new);
      },
      success: 'Agreement accepted.',
    );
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
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || reason.isEmpty || !mounted) return;
    await _run(
      () async {
        final result = await ref
            .read(ordersRepositoryProvider)
            .requestRefund(order.id, reason);
        return result.fold((o) => Ok<Object?>(o), Err.new);
      },
      success: 'Refund request sent.',
    );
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
  });
  final Order order;
  final bool busy;
  final VoidCallback onContract;
  final VoidCallback onCheckout;
  final VoidCallback onInvoice;
  final VoidCallback onCancel;
  final VoidCallback onRefund;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Actions',
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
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
