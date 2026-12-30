import 'package:leadtend_app/core/domain/json_record.dart';

/// A customer's own order (backend scopes list/detail to the client).
final class Order {
  const Order(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String get serviceCode => fields.str('service_code') ?? '';
  String get serviceName =>
      fields.str('service_name') ?? fields.str('service_code') ?? 'Service';
  String get tierKey => fields.str('tier_key') ?? '';
  String? get status => fields.str('status');
  String? get paymentStatus => fields.str('payment_status');
  String? get paymentProvider => fields.str('payment_provider');
  String? get billingPeriod => fields.str('billing_period');
  String get currency => fields.str('currency') ?? 'USD';
  int? get subtotalMinor => fields.integer('subtotal_minor');
  int? get totalMinor => fields.integer('total_minor');
  String? get invoiceId => fields.str('invoice_id');
  String? get contractVersion => fields.str('contract_version');
  String? get contractHash => fields.str('contract_hash');
  DateTime? get contractAcceptedAt => fields.date('contract_accepted_at');
  String? get requirements => fields.str('requirements');
  String? get clientUserId => fields.str('client_user_id');

  /// Server customization map (closed field set, string values).
  Map<String, String> get customization => {
    for (final e in fields.nested('customization').entries)
      if (e.value is String) e.key: e.value! as String,
  };

  /// Selected add-ons exactly as priced by the server.
  List<({String addonKey, int quantity, String? option})> get selectedAddons =>
      [
        for (final a in fields.nestedList('selected_addons'))
          if (a.str('addon_key') != null)
            (
              addonKey: a.str('addon_key')!,
              quantity: a.integer('quantity') ?? 1,
              option: a.str('option'),
            ),
      ];

  bool get isDraft => status == 'draft';
  bool get isPendingPayment => status == 'pending_payment';

  /// Mirrors backend `update_order`: only draft/pending_payment,
  /// and never after agreement acceptance or invoice issuance.
  bool get canEdit =>
      (isDraft || isPendingPayment) &&
      contractAcceptedAt == null &&
      invoiceId == null;
  String? get refundReason => fields.str('refund_reason');
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => record.updatedAt;

  bool get isPaid =>
      paymentStatus == 'paid' || status == 'paid' || status == 'completed';
  bool get canCancel =>
      !isPaid &&
      status != 'cancelled' &&
      status != 'canceled' &&
      status != 'completed';

  /// Staff transitions the server allows from the current status
  /// (mirrors `set_order_status` in the backend lifecycle
  /// handler exactly; the server remains the boundary and its
  /// refusal shows verbatim). Terminal/unknown statuses allow
  /// none, so no staff action renders for them.
  List<String> get staffTransitions => switch (status) {
    'draft' => const ['cancelled'],
    'pending_payment' => const ['paid', 'cancelled'],
    'paid' => const ['in_progress', 'completed', 'refunded'],
    'in_progress' => const ['completed', 'refunded'],
    'completed' => const ['refunded'],
    'refund_requested' => const [
      'refunded',
      'paid',
      'in_progress',
      'completed',
    ],
    _ => const [],
  };
}

/// Checkout payload returned by the backend. Provider availability is
/// server-decided; when disabled the UI shows that honest state.
final class CheckoutInfo {
  const CheckoutInfo(this.fields);
  final JsonMap fields;
  String get orderId => fields.str('order_id') ?? '';
  int? get amountMinor => fields.integer('amount_minor');
  String get currency => fields.str('currency') ?? 'USD';
  String? get confirmation => fields.str('confirmation');
  JsonMap get paddle => fields.nested('paddle');
  JsonMap get moonpay => fields.nested('moonpay');

  bool get paddleEnabled => paddle.boolean('enabled') ?? false;
  bool get moonpayEnabled => moonpay.boolean('enabled') ?? false;
  String? get paddleCheckoutUrl =>
      paddle.str('checkout_url') ?? paddle.str('url');
  String? get moonpayPaylinkUrl =>
      moonpay.str('paylink_url') ?? moonpay.str('url');
  bool get anyProviderEnabled => paddleEnabled || moonpayEnabled;
}
