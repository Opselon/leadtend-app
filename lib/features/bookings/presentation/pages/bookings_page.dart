import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/bookings/presentation/controllers/bookings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'package:url_launcher/url_launcher.dart';

class BookingsPage extends ConsumerWidget {
  const BookingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(myBookingsProvider);
    final availability = ref.watch(bookingAvailabilityProvider);
    return Column(
      children: [
        PageHeader(
          title: 'Bookings',
          subtitle: 'Your meetings with the LeadTend team',
          actions: [
            FilledButton.icon(
              onPressed: () => launchUrl(
                Uri.parse('${AppConfig.apiBaseUrl}/book'),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.add),
              label: const Text('Book a meeting'),
            ),
          ],
        ),
        availability.when(
          data: (data) => data.configured
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: PageBody(
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: const Text('Online booking is not open yet'),
                        subtitle: Text(
                          data.reason ??
                              'Real availability will appear here when '
                                  'booking opens. You can still contact '
                                  'support to arrange a meeting.',
                        ),
                        trailing: TextButton(
                          onPressed: () => context.go('/support'),
                          child: const Text('Support'),
                        ),
                      ),
                    ),
                  ),
                ),
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
        ),
        Expanded(
          child: bookings.when(
            data: (cached) {
              final page = cached.value;
              if (page.items.isEmpty && !cached.isStale) {
                return const EmptyState(
                  icon: Icons.event_outlined,
                  title: 'No bookings yet',
                  message: 'Meetings you book with LeadTend will appear here.',
                );
              }
              final sorted = [...page.items]
                ..sort(
                  (a, b) => (b.slotStart ?? DateTime(0)).compareTo(
                    a.slotStart ?? DateTime(0),
                  ),
                );
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(myBookingsProvider),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  itemCount: sorted.length + (cached.isStale ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (cached.isStale && index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: PageBody(
                          child: StaleDataBanner(
                            fetchedAt: cached.fetchedAt,
                            onRetry: () => ref.invalidate(myBookingsProvider),
                          ),
                        ),
                      );
                    }
                    final booking = sorted[index - (cached.isStale ? 1 : 0)];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: PageBody(child: _BookingCard(booking: booking)),
                    );
                  },
                ),
              );
            },
            loading: () => const SkeletonList(),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(myBookingsProvider),
            ),
          ),
        ),
      ],
    );
  }
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    booking.service ?? 'Consultation',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                StatusChip(status: booking.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${Fmt.dateTime(booking.slotStart)}'
              '${booking.slotEnd == null ? '' : ' – ${Fmt.dateTime(booking.slotEnd)}'}'
              '${booking.timezone == null ? '' : ' (${booking.timezone})'}',
            ),
            if (booking.message != null) ...[
              const SizedBox(height: 6),
              Text(booking.message!),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _addToCalendar(context, ref),
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: const Text('Add to calendar'),
                ),
                if (booking.canManage) ...[
                  OutlinedButton.icon(
                    onPressed: () => _reschedule(context, ref),
                    icon: const Icon(Icons.schedule_outlined),
                    label: const Text('Reschedule'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _cancel(context, ref),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Downloads the server-generated .ics with the session cookie (the
  /// own-bookings list carries no ics_url) and hands the file to the
  /// platform share sheet so any calendar app can import it.
  Future<void> _addToCalendar(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(bookingsRepositoryProvider)
        .calendarFile(booking.id);
    if (!context.mounted) return;
    final file = result.valueOrNull;
    if (file == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    final share = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(file.bytes),
            name: file.fileName,
            mimeType: 'text/calendar',
          ),
        ],
        subject: 'LeadTend booking',
      ),
    );
    if (!context.mounted) return;
    if (share.status == ShareResultStatus.unavailable) {
      showSnack(
        context,
        'Sharing is not available on this device, so the calendar '
        'file could not be handed to a calendar app.',
      );
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Cancel this booking?',
      message: 'The meeting slot will be released.',
      confirmLabel: 'Cancel booking',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(bookingsRepositoryProvider)
        .cancel(booking.id);
    if (!context.mounted) return;
    result.fold((_) {
      showSnack(context, 'Booking cancelled.');
      ref.invalidate(myBookingsProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _reschedule(BuildContext context, WidgetRef ref) async {
    final availability = await ref
        .read(bookingsRepositoryProvider)
        .availability();
    if (!context.mounted) return;
    final data = availability.valueOrNull;
    if (data == null || !data.configured || data.slots.isEmpty) {
      showSnack(
        context,
        data?.reason ??
            'No reschedule slots are available right now. Contact support.',
      );
      return;
    }
    final slot = await showDialog<DateTime>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Pick a new time'),
        children: [
          for (final slot in data.slots.take(30))
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(slot.startsAt),
              child: Text(Fmt.dateTime(slot.startsAt)),
            ),
        ],
      ),
    );
    if (slot == null || !context.mounted) return;
    final result = await ref
        .read(bookingsRepositoryProvider)
        .reschedule(booking.id, slot);
    if (!context.mounted) return;
    result.fold((_) {
      showSnack(context, 'Booking rescheduled.');
      ref.invalidate(myBookingsProvider);
    }, (failure) => showSnack(context, failure.message));
  }
}
