// Public shared documents: checkout provider state, a tokenized
// invoice, and a shareable business analysis report.
//
// Why: LeadTend emails private links for invoices and analysis
// reports, and publishes which payment providers are live. Until
// now those links only worked on the website; these entities let
// the app open them with no account. Provider publishable keys in
// the payloads are deliberately never read or shown here — only
// the honest enabled/disabled state the server reports.
//
// Depends on: core JsonMap accessors only (pure Dart, no Flutter,
// no network). Wire shapes verified against the private backend:
// GET /api/v1/public/checkout/config (brand, plans,
// paddle/moonpay/coinremitter {enabled,...}),
// GET /api/v1/public/invoices/{token} ({invoice, checkout}),
// GET /api/v1/public/analysis/{token} (business, scores,
// sections, services). Tokens are credentials: callers keep them
// in memory only, never persisted, cached or logged.
import 'package:leadtend_app/core/domain/json_record.dart';

/// One payment provider's honest availability.
final class PaymentProviderState {
  const PaymentProviderState({required this.name, required this.enabled});

  final String name;
  final bool enabled;

  String get label => switch (name) {
    'paddle' => 'Paddle (card)',
    'moonpay' => 'MoonPay',
    'coinremitter' => 'CoinRemitter (Bitcoin)',
    _ => name,
  };

  String get stateLabel => enabled ? 'Available' : 'Not available yet';
}

List<PaymentProviderState> _providers(JsonMap fields) => [
  for (final name in const ['paddle', 'moonpay', 'coinremitter'])
    if (fields[name] is Map)
      PaymentProviderState(
        name: name,
        enabled: fields.nested(name).boolean('enabled') ?? false,
      ),
];

/// `GET /api/v1/public/checkout/config`: published plans plus the
/// real provider availability. Plan prices themselves already
/// render on the Pricing page from the catalog; this carries the
/// provider state and the published plan count.
final class PublicCheckoutConfig {
  const PublicCheckoutConfig(this.fields);
  final JsonMap fields;

  String? get brand => fields.str('brand');
  int get planCount => fields.nestedList('plans').length;
  List<PaymentProviderState> get providers => _providers(fields);
  bool get anyProviderEnabled => providers.any((p) => p.enabled);
}

/// `GET /api/v1/public/invoices/{token}`: the invoice plus its
/// exact-amount checkout state. Provider routing ids inside
/// `checkout.payable` are never read here, except the MoonPay
/// paylink URL the server offers for payment when enabled.
final class PublicInvoice {
  const PublicInvoice(this.fields);
  final JsonMap fields;

  JsonMap get invoice => fields.nested('invoice');
  JsonMap get checkout => fields.nested('checkout');

  String? get number => invoice.str('number');
  String? get status => invoice.str('status');
  String? get customerName => invoice.str('customer_name');
  String? get customerCompany => invoice.str('customer_company');
  String? get currency => invoice.str('currency');
  int? get totalMinor => invoice.integer('total_minor');
  int? get subtotalMinor => invoice.integer('subtotal_minor');
  DateTime? get issueDate => invoice.date('issue_date');
  DateTime? get dueDate => invoice.date('due_date');
  DateTime? get paidAt => invoice.date('paid_at');
  String? get notes => invoice.str('notes');
  List<JsonMap> get items => invoice.nestedList('items');

  bool get isPaid => status == 'paid' || paidAt != null;
  bool get isPayable =>
      const {'sent', 'unpaid', 'overdue'}.contains(status) &&
      (totalMinor ?? 0) > 0;

  List<PaymentProviderState> get providers => _providers(checkout);

  /// Server-offered MoonPay paylink, only when MoonPay is enabled
  /// for this exact invoice amount and the URL is https.
  String? get moonpayPaylinkUrl {
    final moonpay = checkout.nested('moonpay');
    if (moonpay.boolean('enabled') != true) return null;
    final url = checkout.nested('payable').str('moonpay_paylink_url');
    if (url == null || !url.startsWith('https://')) return null;
    return url;
  }
}

/// One section of the shareable analysis report.
final class AnalysisSection {
  const AnalysisSection(this.fields);
  final JsonMap fields;

  String? get eyebrow => fields.str('eyebrow');
  String? get title => fields.str('title');
  String? get summary => fields.str('summary');
  List<String> get bullets => fields.stringList('bullets');
  List<JsonMap> get metrics => fields.nestedList('metrics');
}

/// `GET /api/v1/public/analysis/{token}`: the 16-section public
/// report. Business public facts only — the server never sends
/// contact values, notes or proposed prices in this payload.
final class PublicAnalysisReport {
  const PublicAnalysisReport(this.fields);
  final JsonMap fields;

  JsonMap get business => fields.nested('business');
  String? get businessName => business.str('name');
  String? get category => business.str('category');
  String? get place {
    final parts = [
      business.str('city'),
      business.str('country_code'),
    ].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(', ');
  }

  double? get rating => business.decimal('rating');
  int? get reviewCount => business.integer('review_count');
  DateTime? get generatedAt => fields.date('generated_at');
  DateTime? get expiresAt => fields.date('expires_at');

  /// Score name -> value (0-100), in server order.
  List<(String, int)> get scores => [
    for (final entry in fields.nested('scores').entries)
      if (entry.value is num) (entry.key, (entry.value as num).toInt()),
  ];

  List<AnalysisSection> get sections =>
      fields.nestedList('sections').map(AnalysisSection.new).toList();

  List<JsonMap> get services => fields.nestedList('services');
}
