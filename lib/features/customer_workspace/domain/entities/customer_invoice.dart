import 'package:leadtend_app/core/domain/json_record.dart';

/// The customer's own sales invoice (backend ADR 0054,
/// `crm.customer_invoices`) — receivables owed TO the customer by
/// their buyers. Never LeadTend's own billing invoices, and no
/// payment capability is implied: recording a status here moves
/// no money.
///
/// Pure Dart. Field semantics mirror the real backend handler
/// (`customer_crm/invoices.rs` + `CustomerInvoiceInput`, which is
/// `deny_unknown_fields`): statuses draft/issued/paid/overdue/
/// void with overdue also derived at read time for issued
/// invoices past due; amounts are minor units 0..10^15;
/// total = subtotal + tax; due_on must not precede issued_on;
/// a paid invoice needs paid_on (or issued_on); currency is a
/// 3-letter ISO code (default USD server-side).
final class CustomerInvoice {
  const CustomerInvoice({
    required this.id,
    required this.number,
    required this.customerName,
    required this.status,
    required this.currency,
    this.contactId,
    this.customerEmail,
    this.subtotalMinor,
    this.taxMinor,
    this.totalMinor,
    this.issuedOn,
    this.dueOn,
    this.paidOn,
    this.notes,
    this.externalRef,
    this.createdAt,
    this.updatedAt,
  });

  factory CustomerInvoice.fromJson(JsonMap json) => CustomerInvoice(
    id: json.str('id') ?? '',
    contactId: json.str('contact_id'),
    number: json.str('number') ?? '',
    customerName: json.str('customer_name') ?? '',
    customerEmail: json.str('customer_email'),
    status: json.str('status') ?? '',
    currency: json.str('currency') ?? '',
    subtotalMinor: json.integer('subtotal_minor'),
    taxMinor: json.integer('tax_minor'),
    totalMinor: json.integer('total_minor'),
    issuedOn: json.str('issued_on'),
    dueOn: json.str('due_on'),
    paidOn: json.str('paid_on'),
    notes: json.str('notes'),
    externalRef: json.str('external_ref'),
    createdAt: json.str('created_at'),
    updatedAt: json.str('updated_at'),
  );

  final String id;
  final String? contactId;
  final String number;
  final String customerName;
  final String? customerEmail;

  /// Server status verbatim; `overdue` may be derived at read
  /// time from an issued invoice past its due date.
  final String status;
  final String currency;

  /// Null when the server did not send the figure — unknown is
  /// rendered as unknown, never as zero.
  final int? subtotalMinor;
  final int? taxMinor;
  final int? totalMinor;

  /// ISO dates (`YYYY-MM-DD`) verbatim from the server.
  final String? issuedOn;
  final String? dueOn;
  final String? paidOn;
  final String? notes;
  final String? externalRef;
  final String? createdAt;
  final String? updatedAt;

  CustomerInvoiceDraft toDraft() => CustomerInvoiceDraft(
    contactId: contactId,
    number: number,
    customerName: customerName,
    customerEmail: customerEmail ?? '',
    status: customerInvoiceStatuses.contains(status) ? status : 'draft',
    currency: currency.isEmpty ? 'USD' : currency,
    subtotalMinor: subtotalMinor,
    taxMinor: taxMinor,
    issuedOn: issuedOn ?? '',
    dueOn: dueOn ?? '',
    paidOn: paidOn ?? '',
    notes: notes ?? '',
    externalRef: externalRef ?? '',
  );
}

const customerInvoiceStatuses = <String>[
  'draft',
  'issued',
  'paid',
  'overdue',
  'void',
];

/// Create/update form state. [validate] mirrors the backend
/// rules so obvious mistakes are caught before the round trip;
/// the server remains the boundary and its refusals are shown
/// verbatim. [toInputJson] emits exactly the
/// `CustomerInvoiceInput` keys (the DTO denies unknown fields)
/// and always sends subtotal + tax, letting the server derive
/// the total — a client-computed total is never asserted.
final class CustomerInvoiceDraft {
  const CustomerInvoiceDraft({
    this.contactId,
    this.number = '',
    this.customerName = '',
    this.customerEmail = '',
    this.status = 'draft',
    this.currency = 'USD',
    this.subtotalMinor,
    this.taxMinor,
    this.issuedOn = '',
    this.dueOn = '',
    this.paidOn = '',
    this.notes = '',
    this.externalRef = '',
  });

  final String? contactId;
  final String number;
  final String customerName;
  final String customerEmail;
  final String status;
  final String currency;
  final int? subtotalMinor;
  final int? taxMinor;
  final String issuedOn;
  final String dueOn;
  final String paidOn;
  final String notes;
  final String externalRef;

  static const maxMinor = 1000000000000000;

  int? get totalMinor => subtotalMinor == null && taxMinor == null
      ? null
      : (subtotalMinor ?? 0) + (taxMinor ?? 0);

  /// First validation problem, or null when the draft is
  /// sendable. Messages name the field like the backend does.
  String? validate() {
    if (number.trim().isEmpty) return 'Invoice number is required.';
    if (number.trim().length > 80) {
      return 'Invoice number is too long (max 80 characters).';
    }
    if (customerName.trim().isEmpty) return 'Customer name is required.';
    if (customerName.trim().length > 200) {
      return 'Customer name is too long (max 200 characters).';
    }
    final email = customerEmail.trim();
    if (email.isNotEmpty && !_looksLikeEmail(email)) {
      return 'Customer email must be an email address.';
    }
    if (!customerInvoiceStatuses.contains(status)) {
      return 'Status must be draft, issued, paid, overdue or void.';
    }
    final code = currency.trim().toUpperCase();
    if (code.length != 3 || !RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
      return 'Currency must be a 3-letter ISO 4217 code.';
    }
    for (final (value, label) in [
      (subtotalMinor, 'Subtotal'),
      (taxMinor, 'Tax'),
    ]) {
      if (value != null && (value < 0 || value > maxMinor)) {
        return '$label must be between 0 and $maxMinor minor units.';
      }
    }
    for (final (value, label) in [
      (issuedOn, 'Issued date'),
      (dueOn, 'Due date'),
      (paidOn, 'Paid date'),
    ]) {
      if (value.trim().isNotEmpty && !_isIsoDate(value.trim())) {
        return '$label must be a date (YYYY-MM-DD).';
      }
    }
    final issued = issuedOn.trim();
    final due = dueOn.trim();
    if (issued.isNotEmpty && due.isNotEmpty && due.compareTo(issued) < 0) {
      return 'Due date must not be before the issued date.';
    }
    if (status == 'paid' && paidOn.trim().isEmpty && issued.isEmpty) {
      return 'Paid invoices need a paid date (or an issued date).';
    }
    if (notes.trim().length > 2000) {
      return 'Notes are too long (max 2000 characters).';
    }
    if (externalRef.trim().length > 200) {
      return 'External reference is too long (max 200 characters).';
    }
    return null;
  }

  JsonMap toInputJson() => {
    'contact_id': ?contactId,
    'number': number.trim(),
    'customer_name': customerName.trim(),
    if (customerEmail.trim().isNotEmpty) 'customer_email': customerEmail.trim(),
    'status': status,
    'currency': currency.trim().toUpperCase(),
    'subtotal_minor': subtotalMinor ?? 0,
    'tax_minor': taxMinor ?? 0,
    if (issuedOn.trim().isNotEmpty) 'issued_on': issuedOn.trim(),
    if (dueOn.trim().isNotEmpty) 'due_on': dueOn.trim(),
    if (paidOn.trim().isNotEmpty) 'paid_on': paidOn.trim(),
    if (notes.trim().isNotEmpty) 'notes': notes.trim(),
    if (externalRef.trim().isNotEmpty) 'external_ref': externalRef.trim(),
  };

  static bool _looksLikeEmail(String value) {
    if ('@'.allMatches(value).length != 1) return false;
    final parts = value.split('@');
    return parts.every(
      (part) => part.isNotEmpty && !part.contains(RegExp(r'\s')),
    );
  }

  static bool _isIsoDate(String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match == null) return false;
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return false;
    // DateTime normalizes overflow (2026-02-31 -> Mar 3); the
    // backend NaiveDate rejects it, so reject it here too.
    return parsed.year == int.parse(match.group(1)!) &&
        parsed.month == int.parse(match.group(2)!) &&
        parsed.day == int.parse(match.group(3)!);
  }
}
