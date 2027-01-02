import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Booking catalog + waitlist, shown only inside the
/// bookings tab (`bookings.view`); the sections fetch lazily when
/// their segment is first selected. Writes need `bookings.manage`
/// in the UI and platform-admin server-side — a refusal surfaces
/// verbatim. Host calendar-sync credentials are write-only on the
/// server and are never entered or shown here; saving a host keeps
/// the stored credential untouched. Waitlist names/emails are
/// visitor PII: live-only, never cached.
class BookingCatalogSection extends ConsumerWidget {
  const BookingCatalogSection({required this.canManage, super.key});
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // No bookings.view = zero fetch, manage-only included
    //; the tab is gated the same way upstream.
    if (!ref.watch(capabilitiesProvider).has(Perm.bookingsView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'Booking catalog unavailable',
        message:
            'This catalog needs the bookings.view permission. '
            'Nothing was loaded.',
      );
    }
    final stats = ref.watch(bookingStatsProvider);
    final hosts = ref.watch(bookingHostsProvider);
    final eventTypes = ref.watch(bookingEventTypesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        stats.when(
          data: (data) => _StatsCard(stats: data),
          loading: () => const LoadingState(),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(bookingStatsProvider),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'Hosts',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (canManage)
              FilledButton.tonalIcon(
                onPressed: () => _editHost(context, ref, null),
                icon: const Icon(Icons.add),
                label: const Text('Add host'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        hosts.when(
          data: (items) => items.isEmpty
              ? const EmptyState(
                  icon: Icons.person_outline,
                  title: 'No booking hosts',
                  message:
                      'No hosts are configured. Public booking uses '
                      'the singleton availability until a host exists.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final host in items) ...[
                      _HostCard(host: host, canManage: canManage),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
          loading: () => const LoadingState(),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(bookingHostsProvider),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Event types',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (canManage)
              FilledButton.tonalIcon(
                onPressed: () =>
                    _editEventType(context, ref, null, hosts.value ?? const []),
                icon: const Icon(Icons.add),
                label: const Text('Add event type'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        eventTypes.when(
          data: (items) => items.isEmpty
              ? const EmptyState(
                  icon: Icons.event_note_outlined,
                  title: 'No event types',
                  message:
                      'Event types define what visitors can book '
                      'with each host.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final eventType in items) ...[
                      _EventTypeCard(
                        eventType: eventType,
                        hostName: _hostName(hosts.value, eventType.hostId),
                        canManage: canManage,
                        onEdit: () => _editEventType(
                          context,
                          ref,
                          eventType,
                          hosts.value ?? const [],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
          loading: () => const LoadingState(),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(bookingEventTypesProvider),
          ),
        ),
      ],
    );
  }

  String? _hostName(List<BookingHost>? hosts, String hostId) {
    for (final host in hosts ?? const <BookingHost>[]) {
      if (host.id == hostId) return host.displayName;
    }
    return null;
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.stats});
  final BookingStats stats;

  @override
  Widget build(BuildContext context) {
    final rate = stats.noShowRate;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Booking statistics',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (stats.byStatus.isEmpty)
              const Text('No bookings recorded yet.')
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final row in stats.byStatus)
                    Chip(label: Text('${row.status}: ${row.count}')),
                ],
              ),
            const SizedBox(height: 10),
            Text(
              'Completed ${stats.completed} · No-show ${stats.noShow} · '
              '${rate == null ? 'No-show rate not reported yet (no attendance marked)' : 'No-show rate ${(rate * 100).toStringAsFixed(1)}%'}',
            ),
            const SizedBox(height: 6),
            Text(
              'Waitlist: ${stats.waitlistWaiting} waiting · '
              '${stats.waitlistOffered} offered · '
              '${stats.waitlistConverted} converted',
            ),
            const SizedBox(height: 6),
            Text(
              'Reminders: ${stats.remindersScheduled} scheduled · '
              '${stats.remindersSent} sent · ${stats.remindersFailed} failed',
            ),
            const SizedBox(height: 6),
            Text('Hosts ${stats.hosts} · Event types ${stats.eventTypes}'),
          ],
        ),
      ),
    );
  }
}

class _HostCard extends ConsumerStatefulWidget {
  const _HostCard({required this.host, required this.canManage});
  final BookingHost host;
  final bool canManage;

  @override
  ConsumerState<_HostCard> createState() => _HostCardState();
}

class _HostCardState extends ConsumerState<_HostCard> {
  List<BookingBusyBlock>? _blocks;
  Failure? _blocksFailure;
  bool _blocksLoading = false;

  BookingHost get host => widget.host;

  Future<void> _loadBlocks() async {
    setState(() {
      _blocksLoading = true;
      _blocksFailure = null;
    });
    final result = await ref
        .read(operationsRepositoryProvider)
        .bookingBusyBlocks(host.id);
    if (!mounted) return;
    setState(() {
      _blocksLoading = false;
      _blocks = result.valueOrNull;
      _blocksFailure = result.failureOrNull;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person_outline),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    host.displayName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                StatusChip(status: host.enabled ? 'enabled' : 'disabled'),
              ],
            ),
            const SizedBox(height: 8),
            Text('${host.slug} · ${host.timezone} · ${host.workingHours}'),
            if (host.email != null) SelectableText(host.email!),
            const SizedBox(height: 6),
            Text(
              'Calendar sync: ${host.syncProvider} · ${host.syncStatus}'
              '${host.syncDetail == null ? '' : ' · ${host.syncDetail}'}'
              '${host.lastSyncedAt == null ? '' : ' · last synced ${Fmt.dateTime(host.lastSyncedAt)}'}',
            ),
            Text(
              'Busy blocks: ${host.busyBlockCount} · '
              'Feed token: ${host.feedConfigured ? 'active' : 'not configured'}',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (widget.canManage)
                  OutlinedButton(
                    onPressed: () => _editHost(context, ref, host),
                    child: const Text('Edit host'),
                  ),
                if (widget.canManage)
                  OutlinedButton.icon(
                    key: Key('host-sync-${host.id}'),
                    onPressed: _syncCalendar,
                    icon: const Icon(Icons.sync_outlined),
                    label: const Text('Sync calendar'),
                  ),
                if (widget.canManage)
                  OutlinedButton(
                    key: Key('host-feed-token-${host.id}'),
                    onPressed: _rotateFeedToken,
                    child: Text(
                      host.feedConfigured
                          ? 'Rotate feed token'
                          : 'Create feed token',
                    ),
                  ),
                OutlinedButton(
                  onPressed: _blocks == null && !_blocksLoading
                      ? _loadBlocks
                      : null,
                  child: const Text('Busy blocks'),
                ),
              ],
            ),
            if (_blocksLoading) ...[
              const SizedBox(height: 12),
              const LoadingState(),
            ],
            if (_blocksFailure != null) ...[
              const SizedBox(height: 12),
              ErrorState(failure: _blocksFailure!, onRetry: _loadBlocks),
            ],
            if (_blocks != null) ...[
              const SizedBox(height: 12),
              if (_blocks!.isEmpty)
                const Text('No upcoming busy blocks for this host.')
              else
                for (final block in _blocks!) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${Fmt.dateTime(block.startsAt)} – '
                          '${Fmt.dateTime(block.endsAt)} · ${block.source}'
                          '${block.summary == null ? '' : ' · ${block.summary}'}',
                        ),
                      ),
                      if (widget.canManage && block.isManual)
                        IconButton(
                          tooltip: 'Delete busy block',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _deleteBlock(block),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
              if (widget.canManage) ...[
                const SizedBox(height: 6),
                FilledButton.tonalIcon(
                  onPressed: _addBlock,
                  icon: const Icon(Icons.add),
                  label: const Text('Add busy block'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Create/rotate the host ICS feed token (
  /// bookings.manage + platform-admin, no step-up). Confirm
  /// first: the previous feed URL dies immediately. The new
  /// URL is shown exactly once and never cached, logged or
  /// persisted; closing the dialog drops the only copy.
  Future<void> _rotateFeedToken() async {
    BookingFeedToken? rotated;
    final done = await showAdminFormDialog(
      context,
      title: host.feedConfigured ? 'Rotate feed token' : 'Create feed token',
      submitLabel: host.feedConfigured ? 'Rotate token' : 'Create token',
      destructive: host.feedConfigured,
      builder: () => Text(
        host.feedConfigured
            ? 'Rotate the calendar feed token for '
                  '${host.displayName}? The current feed URL stops '
                  'working immediately, and anyone holding it loses '
                  'access. The new URL is shown only once. There is '
                  'no separate revoke — rotating again replaces it.'
            : 'Create a calendar feed token for ${host.displayName}? '
                  'Anyone with the feed URL can read this host\'s '
                  'booking calendar. The URL is shown only once.',
      ),
      onSubmit: () async {
        final result = await ref
            .read(operationsRepositoryProvider)
            .rotateBookingHostFeedToken(host.id);
        return result.fold((token) {
          rotated = token;
          return null;
        }, (failure) => failure);
      },
    );
    if (!done || !mounted) return;
    // Refresh only after server confirmation.
    ref.invalidate(bookingHostsProvider);
    final token = rotated;
    if (token == null || token.feedUrl.isEmpty) {
      showSnack(
        context,
        'The server rotated the token but returned no feed URL. '
        'Rotate again to get a usable URL.',
      );
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          _FeedTokenDialog(hostName: host.displayName, feedUrl: token.feedUrl),
    );
  }

  /// Sync the host's external calendar now (
  /// bookings.manage + platform-admin, no step-up, no body).
  /// The server outcome is shown verbatim: `ok` imports busy
  /// blocks, `failed` carries the reason and `not_configured`
  /// means no provider is set — the last two are honest
  /// HTTP 200 outcomes, never presented as success. A refusal
  /// (e.g. host gone) stays verbatim in the confirm dialog.
  Future<void> _syncCalendar() async {
    BookingHostSyncResult? syncResult;
    final done = await showAdminFormDialog(
      context,
      title: 'Sync calendar for ${host.displayName}?',
      submitLabel: 'Sync now',
      builder: () => Text(
        host.syncProvider == 'none'
            ? 'No calendar sync provider is configured for '
                  '${host.displayName}, so the server will report '
                  'not_configured and no busy blocks will change.'
            : 'Fetch the ${host.syncProvider} calendar for '
                  '${host.displayName} now? The server replaces '
                  "that provider's busy blocks with the fetched "
                  'ones; manual busy blocks are kept.',
      ),
      onSubmit: () async {
        final result = await ref
            .read(operationsRepositoryProvider)
            .syncBookingHost(host.id);
        return result.fold((value) {
          syncResult = value;
          return null;
        }, (failure) => failure);
      },
    );
    if (!done || !mounted) return;
    // Refresh only after server confirmation.
    ref.invalidate(bookingHostsProvider);
    if (_blocks != null) await _loadBlocks();
    if (!mounted) return;
    final result = syncResult;
    if (result == null) {
      showSnack(context, 'Sync finished but the server returned no result.');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _SyncResultDialog(hostName: host.displayName, result: result),
    );
  }

  Future<void> _deleteBlock(BookingBusyBlock block) async {
    final done = await showAdminFormDialog(
      context,
      title: 'Delete busy block',
      submitLabel: 'Delete',
      destructive: true,
      builder: () => Text(
        'Delete the manual busy block '
        '${Fmt.dateTime(block.startsAt)} – ${Fmt.dateTime(block.endsAt)} '
        'for ${host.displayName}? That time becomes bookable again.',
      ),
      onSubmit: () async {
        final result = await ref
            .read(operationsRepositoryProvider)
            .deleteBookingBusyBlock(host.id, block.id);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (done && mounted) {
      showSnack(context, 'Busy block deleted.');
      ref.invalidate(bookingHostsProvider);
      await _loadBlocks();
    }
  }

  Future<void> _addBlock() async {
    final starts = TextEditingController();
    final ends = TextEditingController();
    final summary = TextEditingController();
    final done = await showAdminFormDialog(
      context,
      title: 'Add busy block',
      submitLabel: 'Add block',
      onDispose: () {
        starts.dispose();
        ends.dispose();
        summary.dispose();
      },
      builder: () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Block time on ${host.displayName}\'s calendar so it '
            'cannot be booked. Times are your local time.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: starts,
            decoration: const InputDecoration(
              labelText: 'Starts (yyyy-MM-dd HH:mm)',
              hintText: '2026-12-31 09:00',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ends,
            decoration: const InputDecoration(
              labelText: 'Ends (yyyy-MM-dd HH:mm)',
              hintText: '2026-12-31 17:00',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: summary,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Summary (optional, staff only)',
            ),
          ),
        ],
      ),
      onSubmit: () async {
        final start = _parseLocal(starts.text);
        final end = _parseLocal(ends.text);
        if (start == null || end == null) {
          return const ValidationFailure(
            'Enter both times as yyyy-MM-dd HH:mm.',
          );
        }
        if (!end.isAfter(start)) {
          return const ValidationFailure('ends_at must be after starts_at');
        }
        if (end.difference(start).inDays > 366) {
          return const ValidationFailure(
            'A busy block can span at most 366 days.',
          );
        }
        final result = await ref
            .read(operationsRepositoryProvider)
            .createBookingBusyBlock(
              host.id,
              startsAt: start,
              endsAt: end,
              summary: summary.text,
            );
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (done && mounted) {
      showSnack(context, 'Busy block added.');
      ref.invalidate(bookingHostsProvider);
      await _loadBlocks();
    }
  }
}

DateTime? _parseLocal(String raw) =>
    DateTime.tryParse(raw.trim().replaceFirst(' ', 'T'));

class _EventTypeCard extends StatelessWidget {
  const _EventTypeCard({
    required this.eventType,
    required this.hostName,
    required this.canManage,
    required this.onEdit,
  });
  final BookingEventType eventType;
  final String? hostName;
  final bool canManage;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final offsets = eventType.reminderOffsetsMinutes;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event_note_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    eventType.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                StatusChip(status: eventType.enabled ? 'enabled' : 'disabled'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${eventType.slug} · ${hostName ?? 'host ${eventType.hostId}'} · '
              '${eventType.durationMinutes} min',
            ),
            if (eventType.location != null) Text(eventType.location!),
            if (eventType.description != null) Text(eventType.description!),
            const SizedBox(height: 6),
            Text(
              'Buffer ${eventType.bufferMinutes ?? 'inherited'} · '
              'lead ${eventType.leadTimeHours ?? 'inherited'} h · '
              'horizon ${eventType.horizonDays ?? 'inherited'} days · '
              'hold ${eventType.holdMinutes ?? 'inherited'} min · '
              'reminders ${offsets == null
                  ? 'inherited'
                  : offsets.isEmpty
                  ? 'off'
                  : offsets.join(', ')}',
            ),
            if (canManage) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onEdit,
                child: const Text('Edit event type'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _editHost(
  BuildContext context,
  WidgetRef ref,
  BookingHost? current,
) async {
  final slug = TextEditingController(text: current?.slug ?? '');
  final name = TextEditingController(text: current?.displayName ?? '');
  final email = TextEditingController(text: current?.email ?? '');
  final timezone = TextEditingController(text: current?.timezone ?? '');
  final workingHours = TextEditingController(text: current?.workingHours ?? '');
  final sortOrder = TextEditingController(text: '${current?.sortOrder ?? 0}');
  var enabled = current?.enabled ?? true;
  final controllers = [slug, name, email, timezone, workingHours, sortOrder];

  BookingHost read() => BookingHost(
    id: current?.id ?? '',
    slug: slug.text,
    displayName: name.text,
    email: email.text,
    timezone: timezone.text,
    workingHours: workingHours.text,
    enabled: enabled,
    sortOrder: int.tryParse(sortOrder.text.trim()) ?? 0,
    // Sync configuration is preserved verbatim; this app never
    // sends calendar credentials (absent = keep server-side).
    syncProvider: current?.syncProvider ?? 'none',
    syncStatus: current?.syncStatus ?? 'not_configured',
    caldavUsername: current?.caldavUsername,
    busyBlockCount: current?.busyBlockCount ?? 0,
  );

  final saved = await showAdminFormDialog(
    context,
    title: current == null ? 'Add booking host' : 'Edit booking host',
    submitLabel: current == null ? 'Create host' : 'Save host',
    onDispose: () {
      for (final controller in controllers) {
        controller.dispose();
      }
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (current != null)
            Text(
              'Calendar sync (${current.syncProvider}, '
              '${current.syncStatus}) is preserved; credentials are '
              'never entered in this app.',
            ),
          const SizedBox(height: 12),
          TextField(
            controller: slug,
            decoration: const InputDecoration(
              labelText: 'Slug',
              hintText: 'jane-doe',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Display name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email (optional)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: timezone,
            decoration: const InputDecoration(
              labelText: 'Timezone (IANA)',
              hintText: 'Europe/Berlin',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: workingHours,
            decoration: const InputDecoration(
              labelText: 'Working hours',
              hintText: 'mon-fri:09:00-17:00;sat:10:00-14:00',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: sortOrder,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Sort order'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enabled'),
            subtitle: const Text('Offer this host on the booking page.'),
            value: enabled,
            onChanged: (value) => setState(() => enabled = value),
          ),
        ],
      ),
    ),
    onSubmit: () async {
      final host = read();
      final problem = host.validate();
      if (problem != null) return ValidationFailure(problem);
      final repo = ref.read(operationsRepositoryProvider);
      final result = current == null
          ? await repo.createBookingHost(host)
          : await repo.updateBookingHost(host);
      return result.fold((_) => null, (failure) => failure);
    },
  );
  if (saved && context.mounted) {
    ref.invalidate(bookingHostsProvider);
    ref.invalidate(bookingStatsProvider);
    showSnack(context, current == null ? 'Host created.' : 'Host saved.');
  }
}

Future<void> _editEventType(
  BuildContext context,
  WidgetRef ref,
  BookingEventType? current,
  List<BookingHost> hosts,
) async {
  if (hosts.isEmpty) {
    showSnack(
      context,
      'Create a booking host first — event types belong to a host.',
    );
    return;
  }
  var hostId = current?.hostId ?? hosts.first.id;
  if (!hosts.any((host) => host.id == hostId)) hostId = hosts.first.id;
  final slug = TextEditingController(text: current?.slug ?? '');
  final name = TextEditingController(text: current?.name ?? '');
  final description = TextEditingController(text: current?.description ?? '');
  final location = TextEditingController(text: current?.location ?? '');
  final duration = TextEditingController(
    text: '${current?.durationMinutes ?? 30}',
  );
  final buffer = TextEditingController(
    text: current?.bufferMinutes?.toString() ?? '',
  );
  final lead = TextEditingController(
    text: current?.leadTimeHours?.toString() ?? '',
  );
  final horizon = TextEditingController(
    text: current?.horizonDays?.toString() ?? '',
  );
  final hold = TextEditingController(
    text: current?.holdMinutes?.toString() ?? '',
  );
  // Blank = inherit (null), 'off' = explicit empty list, otherwise
  // a comma list. Prefilling 'off' preserves an explicit
  // reminders-off value through unrelated edits (review P2).
  final reminders = TextEditingController(
    text: switch (current?.reminderOffsetsMinutes) {
      null => '',
      [] => 'off',
      final offsets => offsets.join(', '),
    },
  );
  final sortOrder = TextEditingController(text: '${current?.sortOrder ?? 0}');
  var enabled = current?.enabled ?? true;
  final controllers = [
    slug,
    name,
    description,
    location,
    duration,
    buffer,
    lead,
    horizon,
    hold,
    reminders,
    sortOrder,
  ];

  int? optionalInt(TextEditingController controller) =>
      controller.text.trim().isEmpty
      ? null
      : int.tryParse(controller.text.trim()) ?? -1;

  BookingEventType read() => BookingEventType(
    id: current?.id ?? '',
    hostId: hostId,
    slug: slug.text,
    name: name.text,
    description: description.text,
    location: location.text,
    durationMinutes: int.tryParse(duration.text.trim()) ?? -1,
    bufferMinutes: optionalInt(buffer),
    leadTimeHours: optionalInt(lead),
    horizonDays: optionalInt(horizon),
    holdMinutes: optionalInt(hold),
    reminderOffsetsMinutes: switch (reminders.text.trim().toLowerCase()) {
      '' => null,
      'off' => const [],
      _ => [
        for (final part in reminders.text.split(','))
          int.tryParse(part.trim()) ?? -1,
      ],
    },
    enabled: enabled,
    sortOrder: int.tryParse(sortOrder.text.trim()) ?? 0,
  );

  final saved = await showAdminFormDialog(
    context,
    title: current == null ? 'Add event type' : 'Edit event type',
    submitLabel: current == null ? 'Create event type' : 'Save event type',
    onDispose: () {
      for (final controller in controllers) {
        controller.dispose();
      }
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: hostId,
            decoration: const InputDecoration(labelText: 'Host'),
            items: [
              for (final host in hosts)
                DropdownMenuItem(value: host.id, child: Text(host.displayName)),
            ],
            onChanged: (value) => setState(() => hostId = value ?? hostId),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: slug,
            decoration: const InputDecoration(
              labelText: 'Slug',
              hintText: 'intro-call',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: description,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: location,
            decoration: const InputDecoration(
              labelText: 'Location (optional)',
              hintText: 'Video call',
            ),
          ),
          const SizedBox(height: 12),
          _NumberField(
            controller: duration,
            label: 'Duration minutes (15–240)',
          ),
          _NumberField(
            controller: buffer,
            label: 'Buffer minutes (blank = inherit)',
          ),
          _NumberField(
            controller: lead,
            label: 'Lead time hours (blank = inherit)',
          ),
          _NumberField(
            controller: horizon,
            label: 'Horizon days (blank = inherit)',
          ),
          _NumberField(
            controller: hold,
            label: 'Hold minutes (blank = inherit)',
          ),
          TextField(
            controller: reminders,
            decoration: const InputDecoration(
              labelText: 'Reminder offsets (blank = inherit, off = none)',
              hintText: '1440, 60 or off',
            ),
          ),
          const SizedBox(height: 12),
          _NumberField(controller: sortOrder, label: 'Sort order'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enabled'),
            subtitle: const Text('Offer this event type to visitors.'),
            value: enabled,
            onChanged: (value) => setState(() => enabled = value),
          ),
        ],
      ),
    ),
    onSubmit: () async {
      final eventType = read();
      final problem = eventType.validate();
      if (problem != null) return ValidationFailure(problem);
      final repo = ref.read(operationsRepositoryProvider);
      final result = current == null
          ? await repo.createBookingEventType(eventType)
          : await repo.updateBookingEventType(eventType);
      return result.fold((_) => null, (failure) => failure);
    },
  );
  if (saved && context.mounted) {
    ref.invalidate(bookingEventTypesProvider);
    ref.invalidate(bookingStatsProvider);
    showSnack(
      context,
      current == null ? 'Event type created.' : 'Event type saved.',
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label});
  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label),
    ),
  );
}

/// Staff waitlist: server-side status filter, offset
/// pagination with id dedupe, refresh only after server responses.
/// Read-only — offers/conversions are driven by the server and the
/// visitor's token link; there is no staff mutation endpoint.
class BookingWaitlistSection extends ConsumerStatefulWidget {
  const BookingWaitlistSection({super.key});

  @override
  ConsumerState<BookingWaitlistSection> createState() =>
      BookingWaitlistSectionState();
}

class BookingWaitlistSectionState
    extends ConsumerState<BookingWaitlistSection> {
  String? _status;
  List<BookingWaitlistEntry> _items = const [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Failure? _failure;

  /// Monotonic request id: a response from a superseded request
  /// (older filter/page) is discarded instead of overwriting the
  /// rows of the current filter (review P2).
  int _requestGeneration = 0;

  /// Pull-to-refresh entry point from the bookings tab.
  Future<void> reload() => _load(reset: true);

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    final generation = ++_requestGeneration;
    setState(() {
      if (reset) {
        _loading = true;
      } else {
        _loadingMore = true;
      }
      _failure = null;
    });
    final offset = reset ? 0 : _items.length;
    final result = await ref
        .read(operationsRepositoryProvider)
        .bookingWaitlist(status: _status, offset: offset);
    if (!mounted || generation != _requestGeneration) return;
    setState(() {
      _loading = false;
      _loadingMore = false;
      final page = result.valueOrNull;
      if (page == null) {
        _failure = result.failureOrNull;
      } else {
        _total = page.total;
        if (reset) {
          _items = page.items;
        } else {
          final seen = {for (final item in _items) item.id};
          _items = [
            ..._items,
            for (final item in page.items)
              if (!seen.contains(item.id)) item,
          ];
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final status in const [
              null,
              'waiting',
              'offered',
              'converted',
              'declined',
              'expired',
              'cancelled',
            ])
              ChoiceChip(
                label: Text(status ?? 'All'),
                selected: _status == status,
                onSelected: (_) {
                  setState(() => _status = status);
                  _load(reset: true);
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          const LoadingState()
        else if (_failure != null)
          ErrorState(failure: _failure!, onRetry: () => _load(reset: true))
        else if (_items.isEmpty)
          const EmptyState(
            icon: Icons.hourglass_empty_outlined,
            title: 'No waitlist entries',
            message:
                'Visitors who join the waitlist for a full slot '
                'will appear here.',
          )
        else ...[
          Text('Showing ${_items.length} of $_total'),
          const SizedBox(height: 10),
          for (final entry in _items) ...[
            _WaitlistCard(entry: entry),
            const SizedBox(height: 10),
          ],
          if (_items.length < _total)
            FilledButton.tonal(
              onPressed: _loadingMore ? null : () => _load(reset: false),
              child: Text(_loadingMore ? 'Loading…' : 'Load more'),
            ),
        ],
      ],
    );
  }
}

class _WaitlistCard extends StatelessWidget {
  const _WaitlistCard({required this.entry});
  final BookingWaitlistEntry entry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.hourglass_empty_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                StatusChip(status: entry.status),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(entry.email),
            if (entry.hostName != null || entry.eventTypeName != null)
              Text(
                [
                  if (entry.hostName != null) entry.hostName!,
                  if (entry.eventTypeName != null) entry.eventTypeName!,
                ].join(' · '),
              ),
            if (entry.position != null)
              Text('Queue position ${entry.position}'),
            if (entry.desiredStart != null)
              Text('Desired start ${Fmt.dateTime(entry.desiredStart)}'),
            if (entry.offeredSlotStart != null)
              Text(
                'Offered ${Fmt.dateTime(entry.offeredSlotStart)} – '
                '${Fmt.dateTime(entry.offeredSlotEnd)}'
                '${entry.offerExpiresAt == null ? '' : ' · expires ${Fmt.dateTime(entry.offerExpiresAt)}'}',
              ),
            if (entry.createdAt != null)
              Text('Joined ${Fmt.dateTime(entry.createdAt)}'),
          ],
        ),
      ),
    );
  }
}

/// The one and only place the rotated feed URL appears
///. Non-poppable until explicitly dismissed; the
/// URL is copied only on an explicit tap and is never
/// cached, logged or persisted anywhere.
/// Verbatim server sync outcome. `failed` and
/// `not_configured` are shown as the honest outcomes they are,
/// never as success.
class _SyncResultDialog extends StatelessWidget {
  const _SyncResultDialog({required this.hostName, required this.result});
  final String hostName;
  final BookingHostSyncResult result;

  @override
  Widget build(BuildContext context) {
    final ok = result.syncStatus == 'ok';
    return AlertDialog(
      // Phone height at large text: title + content
      // scroll instead of overflowing the dialog.
      scrollable: true,
      title: Text('Calendar sync for $hostName: ${result.syncStatus}'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NoticeBanner(
              isError: result.syncStatus == 'failed',
              isSuccess: ok,
              message: ok
                  ? 'The external calendar was imported.'
                  : result.syncStatus == 'not_configured'
                  ? 'No calendar sync provider is configured, so '
                        'nothing was imported.'
                  : 'The sync did not complete; busy blocks were '
                        'not replaced.',
            ),
            const SizedBox(height: 12),
            Text('Provider: ${result.syncProvider}'),
            Text('Status: ${result.syncStatus}'),
            if (result.syncDetail != null) Text('Detail: ${result.syncDetail}'),
            Text('Busy blocks: ${result.busyBlocks}'),
            Text(
              'Last synced: '
              '${result.lastSyncedAt == null ? 'never' : Fmt.dateTime(result.lastSyncedAt)}',
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _FeedTokenDialog extends StatelessWidget {
  const _FeedTokenDialog({required this.hostName, required this.feedUrl});
  final String hostName;
  final String feedUrl;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Copy the feed URL now'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NoticeBanner(
                message:
                    'This calendar feed URL for "$hostName" is shown '
                    'only once and cannot be shown again. Anyone '
                    'with it can read the host calendar — store it '
                    'somewhere safe.',
                isError: true,
              ),
              const SizedBox(height: 12),
              SelectableText(feedUrl, key: const Key('feed-token-url')),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            key: const Key('feed-token-copy'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: feedUrl));
              if (context.mounted) showSnack(context, 'Feed URL copied.');
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copy'),
          ),
          FilledButton(
            key: const Key('feed-token-done'),
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}
