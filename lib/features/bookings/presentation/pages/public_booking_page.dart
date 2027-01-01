import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/presentation/controllers/bookings_controller.dart';
import 'package:leadtend_app/features/bookings/presentation/widgets/guest_booking_details_dialog.dart';
import 'package:leadtend_app/features/bookings/presentation/widgets/guest_booking_manage_section.dart';
import 'package:material_ui/material_ui.dart';

/// Public booking (pre-login). Slots come only from the real
/// `/public/booking/availability` endpoint; while booking is not
/// configured the page says so plainly and routes to
/// support/services instead of inventing times. When slots are
/// offered, a guest completes the real flow in-app: tap a slot
/// (server hold), enter details with explicit consent, and the
/// hold converts into a pending request — pending until staff
/// confirm, never shown as confirmed. The waitlist is offered
/// only when the server says it is open for this selection.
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      availability.when(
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
                      const SizedBox(height: 16),
                      // Guest self-service stays available even
                      // while availability loads/fails: opening a
                      // private link does not depend on it (only
                      // reschedule choices come from the slots).
                      GuestBookingManageSection(
                        offeredSlots: availability.value?.slots ?? const [],
                      ),
                    ],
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

class _NotOpenYet extends ConsumerStatefulWidget {
  const _NotOpenYet({required this.availability});
  final BookingAvailability availability;

  @override
  ConsumerState<_NotOpenYet> createState() => _NotOpenYetState();
}

class _NotOpenYetState extends ConsumerState<_NotOpenYet> {
  bool _joiningWaitlist = false;

  @override
  Widget build(BuildContext context) {
    final availability = widget.availability;
    // Configured but every slot taken is a different honest state
    // from "not open yet", and it is exactly when the waitlist
    // (if the server opened it) is the useful path.
    final configuredNoSlots = availability.configured;
    return FadeSlideIn(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              EmptyState(
                icon: Icons.event_busy_outlined,
                title: configuredNoSlots
                    ? 'No open slots right now'
                    : 'Online booking is not open yet',
                message: configuredNoSlots
                    ? 'Every offered time is currently taken. '
                          '${availability.waitlistEnabled ? 'Join the waitlist and we will email you if a slot frees up.' : 'Reach the team through support and we will arrange a time with you directly.'}'
                    : availability.reason == null
                    ? 'Real availability will appear here as soon as '
                          'booking opens. Until then, reach the team '
                          'through support and we will arrange a time '
                          'with you directly.'
                    : '${availability.reason} Reach the team through '
                          'support and we will arrange a time with you '
                          'directly.',
                action: configuredNoSlots && availability.waitlistEnabled
                    ? FilledButton.icon(
                        key: const Key('guest-booking-waitlist-button'),
                        onPressed: _joiningWaitlist
                            ? null
                            : () async {
                                setState(() => _joiningWaitlist = true);
                                await _joinWaitlist(context, ref, availability);
                                if (mounted) {
                                  setState(() => _joiningWaitlist = false);
                                }
                              },
                        icon: const Icon(Icons.hourglass_top_outlined),
                        label: const Text('Join the waitlist'),
                      )
                    : FilledButton.icon(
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

class _SlotList extends ConsumerStatefulWidget {
  const _SlotList({required this.availability});
  final BookingAvailability availability;

  @override
  ConsumerState<_SlotList> createState() => _SlotListState();
}

class _SlotListState extends ConsumerState<_SlotList> {
  /// One guest action at a time: a second tap while a hold is in
  /// flight must not create another hold or stack a second form.
  bool _actionInFlight = false;

  BookingAvailability get availability => widget.availability;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            [
              if (availability.timezone != null)
                'Times shown in ${availability.timezone}.',
              'Pick a time — no account needed. We hold the slot '
                  'while you enter your details.',
            ].join(' '),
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
                key: Key('guest-booking-slot-$i'),
                leading: Icon(
                  Icons.schedule_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(Fmt.dateTime(availability.slots[i].startsAt)),
                subtitle: Text(
                  'Until ${Fmt.dateTime(availability.slots[i].endsAt)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _actionInFlight
                    ? null
                    : () => _bookSlot(availability.slots[i]),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (availability.waitlistEnabled) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('guest-booking-waitlist-button'),
            onPressed: _actionInFlight
                ? null
                : () async {
                    setState(() => _actionInFlight = true);
                    await _joinWaitlist(context, ref, availability);
                    if (mounted) {
                      setState(() => _actionInFlight = false);
                    }
                  },
            icon: const Icon(Icons.hourglass_top_outlined),
            label: const Text('None of these times work — join the waitlist'),
          ),
        ],
      ],
    );
  }

  /// Hold first, details second: the hold proves the slot is
  /// still offered before the visitor types anything. A refusal
  /// (slot just taken, rate limit) shows verbatim and the list
  /// refreshes so a taken slot does not stay tappable.
  Future<void> _bookSlot(({DateTime startsAt, DateTime endsAt}) slot) async {
    if (_actionInFlight) return;
    setState(() => _actionInFlight = true);
    try {
      await _holdAndRequest(slot);
    } finally {
      if (mounted) setState(() => _actionInFlight = false);
    }
  }

  Future<void> _holdAndRequest(
    ({DateTime startsAt, DateTime endsAt}) slot,
  ) async {
    final repo = ref.read(bookingsRepositoryProvider);
    final holdResult = await repo.holdSlot(
      slot.startsAt,
      hostSlug: availability.selectedHostSlug,
      eventTypeSlug: availability.selectedEventTypeSlug,
    );
    if (!mounted) return;
    final hold = holdResult.valueOrNull;
    if (hold == null || hold.holdToken == null) {
      showSnack(
        context,
        holdResult.failureOrNull?.message ??
            'That slot could not be held. Please pick another time.',
      );
      ref.invalidate(bookingAvailabilityProvider);
      return;
    }
    Booking? booking;
    final saved = await showGuestBookingDetailsDialog(
      context,
      title: 'Request this meeting',
      subtitle:
          '${Fmt.dateTime(slot.startsAt)}'
          '${availability.timezone == null ? '' : ' (${availability.timezone})'}'
          ' is held for you'
          '${hold.holdExpiresAt == null ? '' : ' until ${Fmt.dateTime(hold.holdExpiresAt!)}'}. '
          'Sending creates a pending request — the team confirms '
          'it by email.',
      submitLabel: 'Send booking request',
      onSubmit: (details) async {
        final result = await repo.requestBooking(hold.holdToken!, details);
        booking = result.valueOrNull;
        return result.failureOrNull?.message;
      },
    );
    if (!saved || !mounted || booking == null) return;
    ref.invalidate(bookingAvailabilityProvider);
    await _showOutcome(
      context,
      title: 'Booking request sent',
      lines: [
        'Status: ${booking!.status ?? 'pending'} — the team still '
            'needs to confirm this meeting.',
        if (booking!.slotStart != null)
          'Time: ${Fmt.dateTime(booking!.slotStart!)}'
              '${booking!.timezone == null ? '' : ' (${booking!.timezone})'}',
        if (booking!.emailNotificationStatus != null)
          'Email to you: ${booking!.emailNotificationStatus}',
      ],
      privateLink: booking!.manageUrl,
      privateLinkLabel:
          'Your private manage link (shown once — keep it '
          'private, anyone with it can change this booking):',
    );
  }
}

/// Waitlist join: details + consent, server queues the
/// confirmation email and returns the queue position plus the
/// one-time private link.
Future<void> _joinWaitlist(
  BuildContext context,
  WidgetRef ref,
  BookingAvailability availability,
) async {
  final repo = ref.read(bookingsRepositoryProvider);
  GuestWaitlistEntry? entry;
  final saved = await showGuestBookingDetailsDialog(
    context,
    title: 'Join the waitlist',
    subtitle:
        'If a slot frees up, we email you an offer. Joining '
        'sends a confirmation email to the address you enter.',
    submitLabel: 'Join waitlist',
    onSubmit: (details) async {
      final result = await repo.joinWaitlist(
        details,
        hostSlug: availability.selectedHostSlug,
        eventTypeSlug: availability.selectedEventTypeSlug,
      );
      entry = result.valueOrNull;
      return result.failureOrNull?.message;
    },
  );
  if (!saved || !context.mounted || entry == null) return;
  await _showOutcome(
    context,
    title: 'You are on the waitlist',
    lines: [
      'Status: ${entry!.status ?? 'waiting'}',
      if (entry!.position != null) 'Queue position: ${entry!.position}',
    ],
    privateLink: entry!.waitlistUrl,
    privateLinkLabel:
        'Your private waitlist link (shown once — keep it '
        'private, anyone with it can act on this entry):',
  );
}

/// Server outcome verbatim. The token link is the visitor's own
/// credential: shown once, selectable for copying, never stored.
Future<void> _showOutcome(
  BuildContext context, {
  required String title,
  required List<String> lines,
  String? privateLink,
  String? privateLinkLabel,
}) => showDialog<void>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in lines) ...[
              Text(line),
              const SizedBox(height: 8),
            ],
            if (privateLink != null) ...[
              if (privateLinkLabel != null) Text(privateLinkLabel),
              const SizedBox(height: 4),
              SelectableText(privateLink),
            ],
          ],
        ),
      ),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: const Text('Done'),
      ),
    ],
  ),
);
