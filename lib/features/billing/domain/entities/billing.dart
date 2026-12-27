import 'package:leadtend_app/core/domain/json_record.dart';

/// The customer's own billing records (invoices, payments, subscriptions).
final class Billing {
  Billing({
    required this.invoices,
    required this.payments,
    required this.subscriptions,
    this.customerPortalUrl,
  });
  final List<JsonRecord> invoices;
  final List<JsonRecord> payments;
  final List<JsonRecord> subscriptions;
  final String? customerPortalUrl;

  // Cached: dashboard/billing widgets read these several times per
  // build; the fold must not re-run per access.
  late final int paidTotalMinor = payments
      .where(
        (p) =>
            (p.fields.str('status') ?? '') == 'paid' ||
            (p.fields.str('status') ?? '') == 'completed' ||
            (p.fields.str('status') ?? '') == 'succeeded',
      )
      .fold(0, (sum, p) => sum + (p.fields.integer('amount_minor') ?? 0));

  late final int outstandingMinor = invoices
      .where((i) {
        final status = i.fields.str('status') ?? '';
        return status != 'paid' && status != 'void' && status != 'cancelled';
      })
      .fold(0, (sum, i) => sum + (i.fields.integer('total_minor') ?? 0));
}
