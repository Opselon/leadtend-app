import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/bookings_catalog_section.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Booking administration (wave 35): staff transitions and the
/// availability settings singleton.
///
/// The tab renders — and fetches — only with `bookings.view`; writes
/// need `bookings.manage` (settings save also needs platform-admin
/// server-side, its error surfaces verbatim). Transitions mirror the
/// server state machine: pending → confirmed/declined/cancelled,
/// confirmed → cancelled, reschedule (pending/confirmed) only into a
/// slot the server currently offers. Confirm/decline/cancel notify
/// the visitor by email server-side; the outcome status is shown on
/// the booking, never assumed.
class BookingsAdminTab extends ConsumerStatefulWidget {
  const BookingsAdminTab({super.key});

  @override
  ConsumerState<BookingsAdminTab> createState() => _BookingsAdminTabState();
}

class _BookingsAdminTabState extends ConsumerState<BookingsAdminTab> {
  String? _statusFilter;
  String _query = '';

  /// 0 = bookings, 1 = catalog (stats/hosts/event types),
  /// 2 = waitlist. Catalog/waitlist fetch only when selected.
  int _segment = 0;
  final _waitlistKey = GlobalKey<BookingWaitlistSectionState>();

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canManage = capabilities.has(Perm.bookingsManage);
    final bookings = ref.watch(adminBookingsProvider);
    return RefreshIndicator(
      onRefresh: () async {
        if (_segment == 2) await _waitlistKey.currentState?.reload();
        ref.invalidate(adminBookingsProvider);
        ref.invalidate(bookingSettingsProvider);
        ref.invalidate(bookingStatsProvider);
        ref.invalidate(bookingHostsProvider);
        ref.invalidate(bookingEventTypesProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SettingsCard(canManage: canManage),
                const SizedBox(height: 16),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Bookings')),
                    ButtonSegment(value: 1, label: Text('Catalog')),
                    ButtonSegment(value: 2, label: Text('Waitlist')),
                  ],
                  selected: {_segment},
                  onSelectionChanged: (selection) =>
                      setState(() => _segment = selection.first),
                ),
                const SizedBox(height: 16),
                if (_segment == 1)
                  BookingCatalogSection(canManage: canManage)
                else if (_segment == 2)
                  BookingWaitlistSection(key: _waitlistKey)
                else ...[
                  SearchField(
                    hint: 'Search name, company, email or service',
                    onChanged: (value) => setState(() => _query = value),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final status in const [
                        null,
                        'pending',
                        'confirmed',
                        'declined',
                        'cancelled',
                        'completed',
                        'no_show',
                        'expired',
                      ])
                        ChoiceChip(
                          label: Text(status ?? 'All'),
                          selected: _statusFilter == status,
                          onSelected: (_) =>
                              setState(() => _statusFilter = status),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  bookings.when(
                    data: (page) {
                      final visible = [
                        for (final booking in page.items)
                          if (_matches(booking)) booking,
                      ];
                      if (page.items.isEmpty) {
                        return const EmptyState(
                          icon: Icons.event_outlined,
                          title: 'No bookings',
                          message: 'Customer bookings will appear here.',
                        );
                      }
                      if (visible.isEmpty) {
                        return const EmptyState(
                          icon: Icons.search_off_outlined,
                          title: 'No matches',
                          message:
                              'No loaded booking matches this filter. '
                              'Clear the search or pick another status.',
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final booking in visible) ...[
                            _BookingCard(
                              booking: booking,
                              canManage: canManage,
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                      );
                    },
                    loading: () => const LoadingState(),
                    error: (error, _) => ErrorState(
                      failure: error is Failure
                          ? error
                          : UnknownFailure(error.toString()),
                      onRetry: () => ref.invalidate(adminBookingsProvider),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _matches(Booking booking) {
    if (_statusFilter != null && booking.status != _statusFilter) {
      return false;
    }
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    final haystack = [
      booking.name,
      booking.company,
      booking.email,
      booking.service,
    ].whereType<String>().join(' ').toLowerCase();
    return haystack.contains(query);
  }
}

class _SettingsCard extends ConsumerWidget {
  const _SettingsCard({required this.canManage});
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(bookingSettingsProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: settings.when(
          data: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.schedule_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Booking availability',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  StatusChip(
                    status: data.configured
                        ? (data.enabled ? 'enabled' : 'disabled')
                        : 'not configured',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                data.configured
                    ? '${data.timezone ?? '—'} · '
                          '${data.workingHours ?? '—'} · '
                          '${data.slotMinutes} min slots'
                    : 'No admin availability is configured. '
                          'The public booking page stays closed until '
                          'settings are saved here.',
              ),
              const SizedBox(height: 6),
              Text(
                'Effective source: ${data.effectiveSource ?? 'none'} · '
                'buffer ${data.bufferMinutes} min · '
                'lead time ${data.leadTimeHours} h · '
                'horizon ${data.horizonDays} days · '
                'hold ${data.holdMinutes} min',
              ),
              if (canManage) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => _edit(context, ref, data),
                  icon: const Icon(Icons.tune_outlined),
                  label: const Text('Edit availability'),
                ),
              ],
            ],
          ),
          loading: () => const LoadingState(),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(bookingSettingsProvider),
          ),
        ),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    BookingSettings current,
  ) async {
    var configured = current.configured;
    var enabled = current.enabled;
    final timezone = TextEditingController(text: current.timezone ?? '');
    final workingHours = TextEditingController(
      text: current.workingHours ?? '',
    );
    final slot = TextEditingController(text: '${current.slotMinutes}');
    final buffer = TextEditingController(text: '${current.bufferMinutes}');
    final leadTime = TextEditingController(text: '${current.leadTimeHours}');
    final horizon = TextEditingController(text: '${current.horizonDays}');
    final hold = TextEditingController(text: '${current.holdMinutes}');
    final controllers = [
      timezone,
      workingHours,
      slot,
      buffer,
      leadTime,
      horizon,
      hold,
    ];

    BookingSettings read() => BookingSettings(
      configured: configured,
      enabled: enabled,
      timezone: timezone.text.trim(),
      workingHours: workingHours.text.trim(),
      slotMinutes: int.tryParse(slot.text.trim()) ?? -1,
      bufferMinutes: int.tryParse(buffer.text.trim()) ?? -1,
      leadTimeHours: int.tryParse(leadTime.text.trim()) ?? -1,
      horizonDays: int.tryParse(horizon.text.trim()) ?? -1,
      holdMinutes: int.tryParse(hold.text.trim()) ?? -1,
    );

    final saved = await showAdminFormDialog(
      context,
      title: 'Booking availability',
      submitLabel: 'Save settings',
      onDispose: () {
        for (final controller in controllers) {
          controller.dispose();
        }
      },
      builder: () => StatefulBuilder(
        builder: (context, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Configured'),
              subtitle: const Text(
                'Off clears admin settings back to env/unconfigured '
                'and closes public booking.',
              ),
              value: configured,
              onChanged: (value) => setState(() => configured = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enabled'),
              subtitle: const Text('Accept public booking requests.'),
              value: enabled,
              onChanged: configured
                  ? (value) => setState(() => enabled = value)
                  : null,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: timezone,
              enabled: configured,
              decoration: const InputDecoration(
                labelText: 'Timezone (IANA)',
                hintText: 'Europe/Berlin',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: workingHours,
              enabled: configured,
              decoration: const InputDecoration(
                labelText: 'Working hours',
                hintText: 'mon-fri:09:00-17:00;sat:10:00-14:00',
              ),
            ),
            const SizedBox(height: 12),
            _NumberField(
              controller: slot,
              label: 'Slot minutes (15–240)',
              enabled: configured,
            ),
            _NumberField(
              controller: buffer,
              label: 'Buffer minutes (0–240)',
              enabled: configured,
            ),
            _NumberField(
              controller: leadTime,
              label: 'Lead time hours (0–720)',
              enabled: configured,
            ),
            _NumberField(
              controller: horizon,
              label: 'Horizon days (1–180)',
              enabled: configured,
            ),
            _NumberField(
              controller: hold,
              label: 'Hold minutes (5–120)',
              enabled: configured,
            ),
          ],
        ),
      ),
      onSubmit: () async {
        final next = read();
        final problem = next.validate();
        if (problem != null) return ValidationFailure(problem);
        final result = await ref
            .read(operationsRepositoryProvider)
            .saveBookingSettings(next);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (saved && context.mounted) {
      ref.invalidate(bookingSettingsProvider);
      showSnack(context, 'Booking availability saved.');
    }
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.enabled,
  });
  final TextEditingController controller;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label),
    ),
  );
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.booking, required this.canManage});
  final Booking booking;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = booking.status;
    final actions = <Widget>[
      if (canManage && status == 'pending') ...[
        FilledButton(
          onPressed: () => _transition(context, ref, 'confirm'),
          child: const Text('Confirm'),
        ),
        OutlinedButton(
          onPressed: () => _transition(context, ref, 'decline'),
          child: const Text('Decline'),
        ),
      ],
      if (canManage && (status == 'pending' || status == 'confirmed')) ...[
        OutlinedButton(
          onPressed: () => _reschedule(context, ref),
          child: const Text('Reschedule'),
        ),
        OutlinedButton(
          onPressed: () => _cancel(context, ref),
          child: const Text('Cancel'),
        ),
      ],
      if (canManage && status == 'confirmed') ...[
        FilledButton.tonal(
          onPressed: () => _attendance(context, ref, complete: true),
          child: const Text('Mark completed'),
        ),
        OutlinedButton(
          onPressed: () => _attendance(context, ref, complete: false),
          child: const Text('Mark no-show'),
        ),
      ],
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    booking.name ?? booking.service ?? 'Booking',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                StatusChip(status: status),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${Fmt.dateTime(booking.slotStart)} – '
              '${Fmt.dateTime(booking.slotEnd)}'
              '${booking.timezone == null ? '' : ' (${booking.timezone})'}',
            ),
            if (booking.company != null) Text(booking.company!),
            if (booking.email != null) SelectableText(booking.email!),
            if (booking.service != null) Text(booking.service!),
            if (booking.message != null && booking.message!.isNotEmpty)
              Text(booking.message!),
            const SizedBox(height: 6),
            Text(
              'Visitor email: ${booking.emailNotificationStatus ?? '—'} · '
              'Admin email: ${booking.adminEmailStatus ?? '—'}',
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 12, runSpacing: 12, children: actions),
            ],
          ],
        ),
      ),
    );
  }

  String get _label => booking.name ?? booking.service ?? 'this booking';

  Future<void> _transition(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    final confirm = action == 'confirm';
    final done = await showAdminFormDialog(
      context,
      title: confirm ? 'Confirm booking' : 'Decline booking',
      submitLabel: confirm ? 'Confirm' : 'Decline',
      destructive: !confirm,
      builder: () => Text(
        confirm
            ? 'Confirm $_label at ${Fmt.dateTime(booking.slotStart)}? '
                  'The visitor is notified by email.'
            : 'Decline $_label at ${Fmt.dateTime(booking.slotStart)}? '
                  'The slot is freed and the visitor is notified by email.',
      ),
      onSubmit: () async {
        final repo = ref.read(operationsRepositoryProvider);
        final result = confirm
            ? await repo.confirmBooking(booking.id)
            : await repo.declineBooking(booking.id);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (done && context.mounted) {
      ref.invalidate(adminBookingsProvider);
      showSnack(context, confirm ? 'Booking confirmed.' : 'Booking declined.');
    }
  }

  /// Attendance marking (wave 56): confirmed -> completed/no_show
  /// only, mirrored from the server state machine. No visitor email
  /// is sent for attendance outcomes.
  Future<void> _attendance(
    BuildContext context,
    WidgetRef ref, {
    required bool complete,
  }) async {
    final done = await showAdminFormDialog(
      context,
      title: complete ? 'Mark completed' : 'Mark no-show',
      submitLabel: complete ? 'Mark completed' : 'Mark no-show',
      destructive: !complete,
      builder: () => Text(
        complete
            ? 'Mark $_label at ${Fmt.dateTime(booking.slotStart)} as '
                  'completed? This records that the meeting happened.'
            : 'Mark $_label at ${Fmt.dateTime(booking.slotStart)} as '
                  'a no-show? This counts toward the no-show rate.',
      ),
      onSubmit: () async {
        final repo = ref.read(operationsRepositoryProvider);
        final result = complete
            ? await repo.completeBooking(booking.id)
            : await repo.noShowBooking(booking.id);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (done && context.mounted) {
      ref.invalidate(adminBookingsProvider);
      ref.invalidate(bookingStatsProvider);
      showSnack(
        context,
        complete ? 'Booking marked completed.' : 'Booking marked no-show.',
      );
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final reason = TextEditingController();
    final done = await showAdminFormDialog(
      context,
      title: 'Cancel booking',
      submitLabel: 'Cancel booking',
      destructive: true,
      onDispose: reason.dispose,
      builder: () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cancel $_label at ${Fmt.dateTime(booking.slotStart)}? '
            'The slot is freed and the visitor is notified by email.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: reason,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'Reason (optional)'),
          ),
        ],
      ),
      onSubmit: () async {
        final result = await ref
            .read(operationsRepositoryProvider)
            .cancelAdminBooking(booking.id, reason: reason.text);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (done && context.mounted) {
      ref.invalidate(adminBookingsProvider);
      showSnack(context, 'Booking cancelled.');
    }
  }

  Future<void> _reschedule(BuildContext context, WidgetRef ref) async {
    // Slots come from the real public availability endpoint, fetched
    // only when this dialog opens; the server re-checks that the
    // chosen slot is still offered.
    final availability = await ref
        .read(bookingsRepositoryProvider)
        .availability();
    if (!context.mounted) return;
    final failure = availability.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    final data = availability.valueOrNull!;
    if (!data.configured || data.slots.isEmpty) {
      showSnack(
        context,
        data.reason ??
            'No slots are currently offered, so this booking '
                'cannot be rescheduled yet.',
      );
      return;
    }
    DateTime? picked;
    final done = await showAdminFormDialog(
      context,
      title: 'Reschedule booking',
      submitLabel: 'Reschedule',
      builder: () => StatefulBuilder(
        builder: (context, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Move $_label from ${Fmt.dateTime(booking.slotStart)} '
              'to a currently offered slot'
              '${data.timezone == null ? '' : ' (${data.timezone})'}:',
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final slot in data.slots)
                    RadioListTile<DateTime>(
                      contentPadding: EdgeInsets.zero,
                      title: Text(Fmt.dateTime(slot.startsAt)),
                      subtitle: Text('Until ${Fmt.dateTime(slot.endsAt)}'),
                      value: slot.startsAt,
                      // ignore: deprecated_member_use
                      groupValue: picked,
                      // ignore: deprecated_member_use
                      onChanged: (value) => setState(() => picked = value),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      onSubmit: () async {
        if (picked == null) {
          return const ValidationFailure('Choose a slot first.');
        }
        final result = await ref
            .read(operationsRepositoryProvider)
            .rescheduleAdminBooking(booking.id, picked!);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (done && context.mounted) {
      ref.invalidate(adminBookingsProvider);
      showSnack(context, 'Booking rescheduled.');
    }
  }
}
