import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/customer_dashboard.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/usecases/orders_usecases.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';

/// Builds the customer dashboard + work timeline from own records only.
abstract final class BuildCustomerDashboard {
  static CustomerDashboard call({
    required List<Order> orders,
    Billing? billing,
    List<Booking> bookings = const [],
    CustomerProfile? profile,
    DateTime? now,
  }) {
    final timeline = <WorkMilestone>[];
    for (final order in orders) {
      final created = order.createdAt;
      if (created != null) {
        timeline.add(
          WorkMilestone(
            title: order.serviceName,
            detail:
                'Order placed'
                '${order.tierKey.isEmpty ? '' : ' · ${order.tierKey} plan'}',
            at: created,
            kind: 'order',
            status: order.status,
          ),
        );
      }
      final accepted = order.contractAcceptedAt;
      if (accepted != null) {
        timeline.add(
          WorkMilestone(
            title: 'Agreement accepted',
            detail: order.serviceName,
            at: accepted,
            kind: 'order',
            status: 'accepted',
          ),
        );
      }
    }
    for (final booking in bookings) {
      final start = booking.slotStart;
      if (start != null) {
        timeline.add(
          WorkMilestone(
            title: booking.service ?? 'Consultation',
            detail: booking.isUpcoming ? 'Upcoming meeting' : 'Meeting',
            at: start,
            kind: 'booking',
            status: booking.status,
          ),
        );
      }
    }
    if (billing != null) {
      for (final invoice in billing.invoices) {
        final at =
            invoice.fields.date('created_at') ??
            invoice.fields.date('issue_date');
        if (at != null) {
          timeline.add(
            WorkMilestone(
              title: 'Invoice ${invoice.fields.str('number') ?? ''}'.trim(),
              detail: 'Invoice issued',
              at: at,
              kind: 'invoice',
              status: invoice.fields.str('status'),
            ),
          );
        }
      }
      for (final payment in billing.payments) {
        final at =
            payment.fields.date('created_at') ?? payment.fields.date('paid_at');
        if (at != null) {
          timeline.add(
            WorkMilestone(
              title: 'Payment',
              detail: payment.fields.str('provider') ?? 'Payment recorded',
              at: at,
              kind: 'payment',
              status: payment.fields.str('status'),
            ),
          );
        }
      }
    }
    timeline.sort((a, b) => b.at.compareTo(a.at));
    final upcoming = bookings.where((b) => b.isUpcoming).toList()
      ..sort((a, b) => a.slotStart!.compareTo(b.slotStart!));
    return CustomerDashboard(
      orders: orders,
      analytics: DeriveOrderAnalytics.call(orders, now: now),
      billing: billing,
      bookings: bookings,
      profile: profile,
      timeline: timeline,
      upcoming: upcoming,
    );
  }
}
