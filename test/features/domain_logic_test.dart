import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/domain/usecases/bookings_usecases.dart';
import 'package:leadtend_app/features/crm_leads/domain/usecases/leads_usecases.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/usecases/services_usecases.dart';
import 'package:leadtend_app/features/support/domain/usecases/support_usecases.dart';

void main() {
  test('lead pipeline offers only forward moves plus lost', () {
    expect(nextLeadStatuses('new'), contains('qualified'));
    expect(nextLeadStatuses('won'), ['follow_up']);
    expect(nextLeadStatuses('lost'), ['new']);
    expect(nextLeadStatuses('proposal'), ['won', 'lost']);
  });

  test('service filter searches name/tagline and group', () {
    final services = [
      const ServiceOffering(
        JsonRecord({
          'service_code': 'website',
          'service_name': 'Website Design',
          'service_group': 'presence',
          'tagline': 'Fast site',
        }),
      ),
      const ServiceOffering(
        JsonRecord({
          'service_code': 'seo',
          'service_name': 'SEO Audit',
          'service_group': 'growth',
          'tagline': 'Rank higher',
        }),
      ),
    ];
    expect(filterServices(services, query: 'website').length, 1);
    expect(filterServices(services, group: 'growth').single.code, 'seo');
    expect(serviceGroups(services), ['growth', 'presence']);
  });

  test('upcoming bookings sorted soonest first', () {
    Booking fixture(DateTime start, String status) => Booking(
          JsonRecord({
            'id': start.toIso8601String(),
            'status': status,
            'slot_start': start.toUtc().toIso8601String(),
            'slot_end':
                start.add(const Duration(hours: 1)).toUtc().toIso8601String(),
          }),
        );
    final now = DateTime.now();
    final upcoming = upcomingBookings([
      fixture(now.add(const Duration(days: 2)), 'confirmed'),
      fixture(now.add(const Duration(days: 1)), 'confirmed'),
      fixture(now.subtract(const Duration(days: 1)), 'confirmed'),
      fixture(now.add(const Duration(days: 3)), 'cancelled'),
    ]);
    expect(upcoming.length, 2);
    expect(
      upcoming.first.slotStart!.isBefore(upcoming.last.slotStart!),
      isTrue,
    );
  });

  test('legal markdown becomes safe plain lines', () {
    final lines = legalPlainLines(
      '# Terms\n\n- **Be** fair\n\nSee [site](https://leadtend.tech)',
    );
    expect(lines.first, 'Terms');
    expect(lines, contains('• Be fair'));
    expect(lines.last, contains('site (https://leadtend.tech)'));
  });
}
