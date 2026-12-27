import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';

abstract final class BillingModels {
  static Billing billing(JsonMap json) => Billing(
        invoices: json.nestedList('invoices').map(JsonRecord.new).toList(),
        payments: json.nestedList('payments').map(JsonRecord.new).toList(),
        subscriptions:
            json.nestedList('subscriptions').map(JsonRecord.new).toList(),
        customerPortalUrl: json.str('customer_portal_url'),
      );
}
