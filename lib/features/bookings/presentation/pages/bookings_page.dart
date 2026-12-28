import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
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
          eyebrow: 'Customer home',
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
                    child: PremiumCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const IconChip(icon: Icons.info_outline),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Online booking is not open yet',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  data.reason ??
                                      'Real availability will appear here '
                                          'when booking opens. You can still '
                                          'contact support to arrange a '
                                          'meeting.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.go('/support'),
                            child: const Text('Support'),
                          ),
                        ],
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
                return EmptyState(
                  icon: Icons.event_outlined,
                  title: 'No bookings yet',
                  message: 'Meetings you book with LeadTend will appear here.',
                  action: FilledButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse('${AppConfig.apiBaseUrl}/book'),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Book a meeting'),
                  ),
                  secondaryAction: OutlinedButton.icon(
                    onPressed: () => context.go('/support'),
                    icon: const Icon(Icons.support_agent_outlined),
                    label: const Text('Contact support'),
                  ),
                );
              }
              final sorted = [...page.items]
                ..sort(
                  (a, b) => (b.slotStart ?? DateTime(0)).compareTo(
                    a.slotStart ?? DateTime(0),
                  ),
                );
              return LtRefresh(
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
    final theme = Theme.of(context);
    final start = booking.slotStart;
    return PremiumCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Real calendar block from the booked slot; omitted
              // entirely when the server sent no start time.
              if (start != null) ...[
                Container(
                  width: 52,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        theme.colorScheme.primary.withValues(alpha: 0.22),
                        theme.colorScheme.primary.withValues(alpha: 0.08),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(LtRadius.control),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${start.day}',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        _monthShort(start.month),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
              ] else ...[
                const IconChip(icon: Icons.event_outlined, size: 46),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.service ?? 'Consultation',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${Fmt.dateTime(booking.slotStart)}'
                      '${booking.slotEnd == null ? '' : ' – ${Fmt.dateTime(booking.slotEnd)}'}'
                      '${booking.timezone == null ? '' : ' (${booking.timezone})'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              StatusChip(status: booking.status),
            ],
          ),
          if (booking.message != null) ...[
            const SizedBox(height: 10),
            Text(booking.message!),
          ],
          const SizedBox(height: 14),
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
    );
  }

  static String _monthShort(int month) => const [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ][month - 1];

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
