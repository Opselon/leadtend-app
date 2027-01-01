// Guest self-service with the private manage/waitlist link.
//
// Why: a guest who booked or joined the waitlist receives a
// one-time private link by email (and once in-app). Until now
// that link only worked on the website; this section lets the
// same guest open it in the app — view, reschedule, cancel and
// add the booking to a calendar, or accept/decline/leave a
// waitlist offer — with no account and no sign-in.
//
// Depends on: BookingsRepository guest self-service operations
// (GET/POST /api/v1/public/booking/manage/{token}[/cancel|
// /reschedule|/ics] and /api/v1/public/booking/waitlist/{token}
// [/accept|/decline|/cancel]; public, rate-limited, no session,
// no permission key, no step-up — the token is the credential).
// The pasted link/token lives in memory only: never persisted,
// cached or logged, and the field is cleared once it opens.
// Server refusals (expired token, cutoff passed, offer closed)
// are shown verbatim; accepting an offer creates a pending
// request, never a confirmed booking.
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

enum _LinkKind { booking, waitlist }

/// Extracts the credential from a pasted private link (or a bare
/// token) and detects which kind of link it is. Returns null
/// when nothing usable was pasted. Pure and testable; the token
/// itself is never stored anywhere by this helper.
({_LinkKind kind, String token})? _parseGuestBookingLink(
  String raw,
  _LinkKind selected,
) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  for (final (marker, kind) in [
    ('/manage/', _LinkKind.booking),
    ('/waitlist/', _LinkKind.waitlist),
  ]) {
    final at = text.indexOf(marker);
    if (at >= 0) {
      final rest = text.substring(at + marker.length);
      final token = rest.split(RegExp(r'[/?#\s]')).first;
      if (token.isEmpty) return null;
      try {
        return (kind: kind, token: Uri.decodeComponent(token));
      } on ArgumentError {
        // Malformed percent escape in a pasted link: an invalid
        // paste the guest can correct, never an uncaught throw.
        return null;
      }
    }
  }
  // A bare token (no slashes/spaces) uses the selected kind.
  if (text.contains(RegExp(r'[\s/]'))) return null;
  return (kind: selected, token: text);
}

class GuestBookingManageSection extends ConsumerStatefulWidget {
  const GuestBookingManageSection({
    super.key,
    this.offeredSlots = const [],
    this.shareOverride,
  });

  /// Currently offered slots from the availability response,
  /// offered as reschedule choices. Empty is honest: reschedule
  /// then explains no alternative times are listed right now.
  final List<({DateTime startsAt, DateTime endsAt})> offeredSlots;

  /// Test seam for the platform share sheet (calendar file).
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  ConsumerState<GuestBookingManageSection> createState() =>
      _GuestBookingManageSectionState();
}

class _GuestBookingManageSectionState
    extends ConsumerState<GuestBookingManageSection> {
  final _linkController = TextEditingController();
  _LinkKind _kind = _LinkKind.booking;
  bool _opening = false;
  String? _error;

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening) return;
    final parsed = _parseGuestBookingLink(_linkController.text, _kind);
    if (parsed == null) {
      setState(
        () => _error =
            'Paste the full private link from your email, or the '
            'token on its own.',
      );
      return;
    }
    setState(() {
      _opening = true;
      _error = null;
    });
    final repo = ref.read(bookingsRepositoryProvider);
    try {
      if (parsed.kind == _LinkKind.booking) {
        final result = await repo.managedBooking(parsed.token);
        if (!mounted) return;
        final booking = result.valueOrNull;
        if (booking == null) {
          setState(() => _error = result.failureOrNull!.message);
          return;
        }
        _linkController.clear();
        await showDialog<void>(
          context: context,
          builder: (_) => _ManagedBookingDialog(
            token: parsed.token,
            booking: booking,
            offeredSlots: widget.offeredSlots,
            shareOverride: widget.shareOverride,
          ),
        );
      } else {
        final result = await repo.waitlistEntry(parsed.token);
        if (!mounted) return;
        final entry = result.valueOrNull;
        if (entry == null) {
          setState(() => _error = result.failureOrNull!.message);
          return;
        }
        _linkController.clear();
        await showDialog<void>(
          context: context,
          builder: (_) =>
              _WaitlistEntryDialog(token: parsed.token, entry: entry),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Already booked, or on the waitlist?',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Paste the private link from your email to view, '
              'reschedule or cancel your booking — or to answer '
              'a waitlist offer. No account needed; the link '
              'itself is your key, so keep it private. It is '
              'never stored in the app.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<_LinkKind>(
              segments: const [
                ButtonSegment(
                  value: _LinkKind.booking,
                  icon: Icon(Icons.event_outlined),
                  label: Text('Booking link'),
                ),
                ButtonSegment(
                  value: _LinkKind.waitlist,
                  icon: Icon(Icons.hourglass_top_outlined),
                  label: Text('Waitlist link'),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: _opening
                  ? null
                  : (selection) => setState(() => _kind = selection.first),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('guest-manage-link-field'),
              controller: _linkController,
              enabled: !_opening,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Private link or token',
                hintText: 'https://leadtend.tech/book/manage/…',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _open(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('guest-manage-open-button'),
              onPressed: _opening ? null : _open,
              icon: const Icon(Icons.lock_open_outlined),
              label: Text(_opening ? 'Opening…' : 'Open my booking'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManagedBookingDialog extends ConsumerStatefulWidget {
  const _ManagedBookingDialog({
    required this.token,
    required this.booking,
    required this.offeredSlots,
    this.shareOverride,
  });
  final String token;
  final Booking booking;
  final List<({DateTime startsAt, DateTime endsAt})> offeredSlots;
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  ConsumerState<_ManagedBookingDialog> createState() =>
      _ManagedBookingDialogState();
}

class _ManagedBookingDialogState extends ConsumerState<_ManagedBookingDialog> {
  late Booking _booking = widget.booking;
  bool _busy = false;

  bool get _actionable =>
      _booking.isUpcoming &&
      _booking.status != 'completed' &&
      _booking.status != 'no_show';

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addToCalendar() => _run(() async {
    final result = await ref
        .read(bookingsRepositoryProvider)
        .managedCalendarFile(widget.token);
    if (!mounted) return;
    final file = result.valueOrNull;
    if (file == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    final share = widget.shareOverride ?? SharePlus.instance.share;
    final outcome = await share(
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
    if (!mounted) return;
    if (outcome.status == ShareResultStatus.unavailable) {
      showSnack(
        context,
        'Sharing is not available on this device, so the '
        'calendar file could not be handed to a calendar app.',
      );
    }
  });

  Future<void> _reschedule() async {
    final choices = widget.offeredSlots
        .where((slot) => slot.startsAt != _booking.slotStart)
        .toList(growable: false);
    if (choices.isEmpty) {
      showSnack(
        context,
        'No alternative times are listed right now. Check back '
        'later or contact support to move this booking.',
      );
      return;
    }
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Pick a new time'),
        children: [
          for (var i = 0; i < choices.length; i++)
            SimpleDialogOption(
              key: Key('guest-manage-reschedule-slot-$i'),
              onPressed: () =>
                  Navigator.pop(dialogContext, choices[i].startsAt),
              child: Text(
                '${Fmt.dateTime(choices[i].startsAt)} – '
                '${Fmt.dateTime(choices[i].endsAt)}',
              ),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await _run(() async {
      final result = await ref
          .read(bookingsRepositoryProvider)
          .rescheduleManagedBooking(widget.token, picked);
      if (!mounted) return;
      final updated = result.valueOrNull;
      if (updated == null) {
        showSnack(context, result.failureOrNull!.message);
        return;
      }
      setState(() => _booking = updated);
      showSnack(context, 'Booking moved to ${Fmt.dateTime(picked)}.');
    });
  }

  Future<void> _cancel() async {
    final reason = await showDialog<String?>(
      context: context,
      builder: (_) => const _CancelBookingDialog(),
    );
    if (reason == null || !mounted) return;
    await _run(() async {
      final result = await ref
          .read(bookingsRepositoryProvider)
          .cancelManagedBooking(
            widget.token,
            reason: reason.isEmpty ? null : reason,
          );
      if (!mounted) return;
      final updated = result.valueOrNull;
      if (updated == null) {
        showSnack(context, result.failureOrNull!.message);
        return;
      }
      setState(() => _booking = updated);
      showSnack(context, 'Booking cancelled.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    return AlertDialog(
      title: const Text('Your booking'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Status: ${booking.status ?? 'unknown'}'),
              if (booking.slotStart != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Time: ${Fmt.dateTime(booking.slotStart!)}'
                  '${booking.slotEnd == null ? '' : ' – ${Fmt.dateTime(booking.slotEnd!)}'}'
                  '${booking.timezone == null ? '' : ' (${booking.timezone})'}',
                ),
              ],
              if (booking.hostName != null) ...[
                const SizedBox(height: 8),
                Text('With: ${booking.hostName}'),
              ],
              if (booking.eventTypeName != null) ...[
                const SizedBox(height: 8),
                Text('Meeting: ${booking.eventTypeName}'),
              ],
              if (booking.location != null) ...[
                const SizedBox(height: 8),
                Text('Location: ${booking.location}'),
              ],
              if (booking.service != null) ...[
                const SizedBox(height: 8),
                Text('Topic: ${booking.service}'),
              ],
              if (booking.rescheduleCount != null &&
                  booking.maxReschedules != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Reschedules used: ${booking.rescheduleCount} of '
                  '${booking.maxReschedules}',
                ),
              ],
              if (booking.status == 'pending') ...[
                const SizedBox(height: 8),
                const Text(
                  'This request is still pending — the team '
                  'confirms it by email.',
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        if (_actionable) ...[
          TextButton.icon(
            key: const Key('guest-manage-calendar-button'),
            onPressed: _busy ? null : _addToCalendar,
            icon: const Icon(Icons.calendar_month_outlined),
            label: const Text('Add to calendar'),
          ),
          TextButton.icon(
            key: const Key('guest-manage-reschedule-button'),
            onPressed: _busy ? null : _reschedule,
            icon: const Icon(Icons.schedule_outlined),
            label: const Text('Reschedule'),
          ),
          TextButton.icon(
            key: const Key('guest-manage-cancel-button'),
            onPressed: _busy ? null : _cancel,
            icon: const Icon(Icons.event_busy_outlined),
            label: const Text('Cancel booking'),
          ),
        ],
      ],
    );
  }
}

class _WaitlistEntryDialog extends ConsumerStatefulWidget {
  const _WaitlistEntryDialog({required this.token, required this.entry});
  final String token;
  final GuestWaitlistEntry entry;

  @override
  ConsumerState<_WaitlistEntryDialog> createState() =>
      _WaitlistEntryDialogState();
}

class _WaitlistEntryDialogState extends ConsumerState<_WaitlistEntryDialog> {
  late GuestWaitlistEntry _entry = widget.entry;
  Booking? _acceptedBooking;
  bool _busy = false;

  bool get _open => _entry.status == 'waiting' || _entry.status == 'offered';
  bool get _offered => _entry.status == 'offered';

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept() => _run(() async {
    final result = await ref
        .read(bookingsRepositoryProvider)
        .acceptWaitlistOffer(widget.token);
    if (!mounted) return;
    final booking = result.valueOrNull;
    if (booking == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    setState(() => _acceptedBooking = booking);
  });

  Future<void> _leave({required bool decline}) async {
    final confirmed = await confirmDialog(
      context,
      title: decline ? 'Decline this offer?' : 'Leave the waitlist?',
      message: decline
          ? 'The offered slot goes to the next person in line '
                'and your entry closes.'
          : 'Your waitlist entry closes and you will not be '
                'offered a slot.',
      confirmLabel: decline ? 'Decline offer' : 'Leave waitlist',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _run(() async {
      final repo = ref.read(bookingsRepositoryProvider);
      final result = decline
          ? await repo.declineWaitlistOffer(widget.token)
          : await repo.leaveWaitlist(widget.token);
      if (!mounted) return;
      final updated = result.valueOrNull;
      if (updated == null) {
        showSnack(context, result.failureOrNull!.message);
        return;
      }
      setState(() => _entry = updated);
      showSnack(
        context,
        decline ? 'Offer declined.' : 'You left the waitlist.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final entry = _entry;
    final accepted = _acceptedBooking;
    return AlertDialog(
      title: Text(accepted == null ? 'Your waitlist entry' : 'Offer accepted'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (accepted != null) ...[
                Text(
                  'Status: ${accepted.status ?? 'pending'} — the '
                  'team still needs to confirm this meeting by '
                  'email.',
                ),
                if (accepted.slotStart != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Time: ${Fmt.dateTime(accepted.slotStart!)}'
                    '${accepted.timezone == null ? '' : ' (${accepted.timezone})'}',
                  ),
                ],
                if (accepted.manageUrl != null) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Your new private manage link (shown once — '
                    'keep it private, anyone with it can change '
                    'this booking):',
                  ),
                  const SizedBox(height: 4),
                  SelectableText(accepted.manageUrl!),
                ],
              ] else ...[
                Text('Status: ${entry.status ?? 'unknown'}'),
                if (entry.position != null) ...[
                  const SizedBox(height: 8),
                  Text('Queue position: ${entry.position}'),
                ],
                if (entry.hostName != null) ...[
                  const SizedBox(height: 8),
                  Text('With: ${entry.hostName}'),
                ],
                if (entry.eventTypeName != null) ...[
                  const SizedBox(height: 8),
                  Text('Meeting: ${entry.eventTypeName}'),
                ],
                if (entry.desiredStart != null) ...[
                  const SizedBox(height: 8),
                  Text('Wanted: ${Fmt.dateTime(entry.desiredStart!)}'),
                ],
                if (_offered && entry.offeredSlotStart != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Offered slot: '
                    '${Fmt.dateTime(entry.offeredSlotStart!)}'
                    '${entry.offeredSlotEnd == null ? '' : ' – ${Fmt.dateTime(entry.offeredSlotEnd!)}'}',
                  ),
                ],
                if (_offered && entry.offerExpiresAt != null) ...[
                  const SizedBox(height: 8),
                  Text('Offer expires: ${Fmt.dateTime(entry.offerExpiresAt!)}'),
                ],
                if (!_open) ...[
                  const SizedBox(height: 8),
                  const Text('This waitlist entry is closed.'),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        if (accepted == null && _open) ...[
          if (_offered) ...[
            TextButton.icon(
              key: const Key('guest-waitlist-decline-button'),
              onPressed: _busy ? null : () => _leave(decline: true),
              icon: const Icon(Icons.close_outlined),
              label: const Text('Decline offer'),
            ),
            FilledButton.icon(
              key: const Key('guest-waitlist-accept-button'),
              onPressed: _busy ? null : _accept,
              icon: const Icon(Icons.check_outlined),
              label: const Text('Accept offer'),
            ),
          ] else
            TextButton.icon(
              key: const Key('guest-waitlist-leave-button'),
              onPressed: _busy ? null : () => _leave(decline: false),
              icon: const Icon(Icons.exit_to_app_outlined),
              label: const Text('Leave waitlist'),
            ),
        ],
      ],
    );
  }
}

/// Cancel confirmation with an optional reason. Owns its text
/// controller so disposal follows the dialog lifecycle (exit
/// animation included); resolves the trimmed reason, or null
/// when the guest keeps the booking.
class _CancelBookingDialog extends StatefulWidget {
  const _CancelBookingDialog();

  @override
  State<_CancelBookingDialog> createState() => _CancelBookingDialogState();
}

class _CancelBookingDialogState extends State<_CancelBookingDialog> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cancel this booking?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('The meeting slot will be released.'),
        const SizedBox(height: 12),
        TextField(
          key: const Key('guest-manage-cancel-reason'),
          controller: _reasonController,
          decoration: const InputDecoration(
            labelText: 'Reason (optional)',
            border: OutlineInputBorder(),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Keep booking'),
      ),
      FilledButton(
        key: const Key('guest-manage-cancel-confirm'),
        onPressed: () => Navigator.pop(context, _reasonController.text.trim()),
        child: const Text('Cancel booking'),
      ),
    ],
  );
}
