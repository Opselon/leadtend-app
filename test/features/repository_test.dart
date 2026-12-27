// Repository tests with a fake datasource boundary (test fixtures only).
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/billing/data/models/billing_models.dart';
import 'package:leadtend_app/features/orders/data/models/order_models.dart';
import 'package:leadtend_app/features/profile/data/models/profile_models.dart';

void main() {
  test('order page parsing tolerates envelope', () {
    final page = OrderModels.page({
      'items': [
        {
          'id': 'o1',
          'service_code': 'website',
          'service_name': 'Website',
          'tier_key': 'basic',
          'status': 'submitted',
          'total_minor': 59000,
          'currency': 'USD',
        },
      ],
      'total': 1,
      'limit': 100,
      'offset': 0,
    });
    expect(page.items.single.serviceName, 'Website');
    expect(page.items.single.totalMinor, 59000);
    expect(page.hasMore, isFalse);
  });

  test('billing totals derive from records', () {
    final billing = BillingModels.billing({
      'invoices': [
        {'id': 'i1', 'status': 'sent', 'total_minor': 59000},
        {'id': 'i2', 'status': 'paid', 'total_minor': 10000},
      ],
      'payments': [
        {'id': 'p1', 'status': 'paid', 'amount_minor': 10000},
      ],
      'subscriptions': [],
      'customer_portal_url': null,
    });
    expect(billing.outstandingMinor, 59000);
    expect(billing.paidTotalMinor, 10000);
  });

  test('profile parsing', () {
    final profile = ProfileModels.profile({
      'profile': {'full_name': 'Test', 'business_name': 'Acme'},
      'email': 'a@b.co',
      'email_verified': true,
      'phone_verified': false,
      'phone_verification': 'not_started',
      'verification_level': 'standard',
      'completion_percent': 80,
      'missing_essential_fields': ['phone'],
      'ready_to_order': false,
    });
    expect(profile.completionPercent, 80);
    expect(profile.field('business_name'), 'Acme');
    expect(profile.missingEssentialFields, ['phone']);
  });

  test('error envelope fixture maps to validation failure', () {
    final failure = failureFromEnvelope(422, {
      'error': {'code': 'validation', 'message': 'Profile incomplete'},
    });
    expect(failure, isA<ValidationFailure>());
    expect(asJsonMap(null), isEmpty);
  });
}
