import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/presentation/controllers/bookings_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Public booking availability (pre-login). Slots come only from the real
/// `/public/booking/availability` endpoint; while booking is not configured
/// the page says so plainly and routes to support/services instead of
/// inventing times.
class PublicBookingPage extends ConsumerWidget {
  const PublicBookingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availability = ref.watch(bookingAvailabilityProvider);
    return Column(
      children: [
        const PageHeader(
          title: 'Book a meeting',
          subtitle: 'Talk with the LeadTend team about your business',
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(bookingAvailabilityProvider),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                PageBody(
                  maxWidth: 760,
                  child: availability.when(
                    data: (data) => data.configured && data.slots.isNotEmpty
                        ? _SlotList(availability: data)
                        : _NotOpenYet(availability: data),
                    loading: () =>
                        const SkeletonList(rows: 3, shrinkWrap: true),
                    error: (error, _) => ErrorState(
                      failure: error is Failure
                          ? error
                          : UnknownFailure(error.toString()),
                      onRetry: () =>
                          ref.invalidate(bookingAvailabilityProvider),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NotOpenYet extends StatelessWidget {
  const _NotOpenYet({required this.availability});
  final BookingAvailability availability;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              EmptyState(
                icon: Icons.event_busy_outlined,
                title: 'Online booking is not open yet',
                message: availability.reason == null
                    ? 'Real availability will appear here as soon as '
                          'booking opens. Until then, reach the team '
                          'through support and we will arrange a time '
                          'with you directly.'
                    : '${availability.reason} Reach the team through '
                          'support and we will arrange a time with you '
                          'directly.',
                action: FilledButton.icon(
                  onPressed: () => context.go('/support'),
                  icon: const Icon(Icons.support_agent_outlined),
                  label: const Text('Contact support'),
                ),
                secondaryAction: TextButton.icon(
                  onPressed: () => context.go('/services'),
                  icon: const Icon(Icons.storefront_outlined, size: 19),
                  label: const Text('Explore services & pricing'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotList extends StatelessWidget {
  const _SlotList({required this.availability});
  final BookingAvailability availability;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (availability.timezone != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Times shown in ${availability.timezone}. Sign in to '
              'reserve a slot.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (var i = 0; i < availability.slots.length; i++) ...[
          FadeSlideIn(
            index: i,
            child: Card(
              child: ListTile(
                leading: Icon(
                  Icons.schedule_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(Fmt.dateTime(availability.slots[i].startsAt)),
                subtitle: Text(
                  'Until ${Fmt.dateTime(availability.slots[i].endsAt)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/login'),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => context.go('/login'),
          icon: const Icon(Icons.login_outlined),
          label: const Text('Sign in to book'),
        ),
      ],
    );
  }
}
