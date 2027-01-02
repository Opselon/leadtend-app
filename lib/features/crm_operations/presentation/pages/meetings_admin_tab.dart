import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/accessible_date_picker.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Staff meetings: completes the meetings group 3/3
/// (list + create + patch).
///
/// The tab renders — and fetches — only with `meetings.view`;
/// create/edit need `meetings.manage`. Record-only: creating
/// or editing a meeting sends no invitation or message to
/// anyone. Nothing is cached: mutations refresh after server
/// confirmation. Clearing a field back to null is not offered
/// (patch omits nulls).
class MeetingsAdminTab extends ConsumerStatefulWidget {
  const MeetingsAdminTab({super.key});

  @override
  ConsumerState<MeetingsAdminTab> createState() => _MeetingsAdminTabState();
}

class _MeetingsAdminTabState extends ConsumerState<MeetingsAdminTab> {
  String? _statusFilter;
  List<AdminMeeting> _extra = const [];
  int _total = 0;
  bool _loadingMore = false;
  String? _loadMoreError;

  /// Bumped on filter change/refresh so a load-more response for
  /// a stale filter is discarded (review pattern).
  int _generation = 0;

  Future<void> _loadMore(int loaded) async {
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    final result = await ref
        .read(operationsRepositoryProvider)
        .meetings(status: _statusFilter, offset: loaded);
    if (!mounted || generation != _generation) return;
    result.fold(
      (page) => setState(() {
        _extra = [..._extra, ...page.items];
        _total = page.total;
        _loadingMore = false;
      }),
      (failure) => setState(() {
        _loadingMore = false;
        _loadMoreError = failure.message;
      }),
    );
  }

  void _refresh() {
    _generation++;
    setState(() {
      _extra = const [];
      _loadingMore = false;
      _loadMoreError = null;
    });
    ref.invalidate(meetingsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final canManage = ref.watch(capabilitiesProvider).has(Perm.meetingsManage);
    final meetings = ref.watch(meetingsProvider(_statusFilter ?? ''));
    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Meetings',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (canManage)
                      FilledButton.icon(
                        onPressed: () => _openForm(context),
                        icon: const Icon(Icons.add),
                        label: const Text('New meeting'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Recorded only — nothing is sent. Creating or '
                  'editing a meeting sends no invitation or '
                  'message to anyone.',
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in const [null, ...MeetingStatus.known])
                      ChoiceChip(
                        label: Text(
                          status == null ? 'All' : Fmt.humanize(status),
                        ),
                        selected: _statusFilter == status,
                        onSelected: (_) => setState(() {
                          _generation++;
                          _loadingMore = false;
                          _statusFilter = status;
                          _extra = const [];
                          _loadMoreError = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                meetings.when(
                  data: (page) {
                    final items = [...page.items, ..._extra];
                    if (items.isEmpty) {
                      return const EmptyState(
                        compact: true,
                        icon: Icons.event_outlined,
                        title: 'No meetings',
                        message:
                            'Meetings matching this filter will '
                            'appear here.',
                      );
                    }
                    final total = _extra.isEmpty ? page.total : _total;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final meeting in items) ...[
                          _MeetingCard(
                            meeting: meeting,
                            canManage: canManage,
                            onEdit: () => _openForm(context, meeting),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (items.length < total) ...[
                          Text(
                            'Showing ${items.length} of $total '
                            'meetings.',
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _loadingMore
                                ? null
                                : () => _loadMore(items.length),
                            child: Text(
                              _loadingMore ? 'Loading…' : 'Load more meetings',
                            ),
                          ),
                        ],
                        if (_loadMoreError != null) ...[
                          const SizedBox(height: 8),
                          NoticeBanner(message: _loadMoreError!, isError: true),
                        ],
                      ],
                    );
                  },
                  loading: () => const SkeletonList(shrinkWrap: true),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () =>
                        ref.invalidate(meetingsProvider(_statusFilter ?? '')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openForm(BuildContext context, [AdminMeeting? existing]) async {
    final form = _MeetingForm(existing);
    final saved = await showAdminFormDialog(
      context,
      title: existing == null ? 'New meeting' : 'Edit meeting',
      submitLabel: existing == null ? 'Create meeting' : 'Save meeting',
      onDispose: form.dispose,
      builder: form.build,
      onSubmit: () async {
        final input = form.input();
        final problem = input.validate(create: existing == null);
        if (problem != null) return ValidationFailure(problem);
        final repo = ref.read(operationsRepositoryProvider);
        final result = existing == null
            ? await repo.createMeeting(input)
            : await repo.patchMeeting(existing.id, input);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (saved && context.mounted) {
      _refresh();
      showSnack(
        context,
        existing == null ? 'Meeting created.' : 'Meeting saved.',
      );
    }
  }
}

class _MeetingCard extends StatelessWidget {
  const _MeetingCard({
    required this.meeting,
    required this.canManage,
    required this.onEdit,
  });
  final AdminMeeting meeting;
  final bool canManage;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final details = [
      'Starts ${Fmt.dateTime(meeting.startsAt?.toLocal())}',
      if (meeting.endsAt != null)
        'Ends ${Fmt.dateTime(meeting.endsAt!.toLocal())}',
      if (meeting.location != null) meeting.location!,
      if (meeting.notes != null) meeting.notes!,
    ].join(' · ');
    return Card(
      child: ListTile(
        leading: const Icon(Icons.event_outlined),
        title: Text(meeting.title ?? 'Untitled meeting'),
        subtitle: Text(details),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusChip(status: meeting.status),
            if (canManage)
              IconButton(
                tooltip: 'Edit meeting',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
          ],
        ),
      ),
    );
  }
}

/// Create/edit form state. Link IDs (lead/account/contact/
/// opportunity) are create-only, matching CreateMeetingRequest.
final class _MeetingForm {
  _MeetingForm(AdminMeeting? existing)
    : title = TextEditingController(text: existing?.title ?? ''),
      location = TextEditingController(text: existing?.location ?? ''),
      notes = TextEditingController(text: existing?.notes ?? ''),
      leadId = TextEditingController(),
      accountId = TextEditingController(),
      contactId = TextEditingController(),
      opportunityId = TextEditingController(),
      startsAt =
          existing?.startsAt?.toLocal() ??
          DateTime.now()
              .add(const Duration(days: 1))
              .copyWith(
                hour: 9,
                minute: 0,
                second: 0,
                millisecond: 0,
                microsecond: 0,
              ),
      endsAt = existing?.endsAt?.toLocal(),
      status = MeetingStatus.known.contains(existing?.status)
          ? existing!.status
          : null,
      isCreate = existing == null;

  final TextEditingController title;
  final TextEditingController location;
  final TextEditingController notes;
  final TextEditingController leadId;
  final TextEditingController accountId;
  final TextEditingController contactId;
  final TextEditingController opportunityId;
  DateTime startsAt;
  DateTime? endsAt;
  String? status;
  final bool isCreate;

  void dispose() {
    for (final c in [
      title,
      location,
      notes,
      leadId,
      accountId,
      contactId,
      opportunityId,
    ]) {
      c.dispose();
    }
  }

  MeetingInput input() => MeetingInput(
    title: title.text,
    startsAt: startsAt,
    endsAt: endsAt,
    status: status,
    location: location.text,
    notes: notes.text,
    leadId: leadId.text,
    accountId: accountId.text,
    contactId: contactId.text,
    opportunityId: opportunityId.text,
  );

  Future<DateTime?> _pickDateTime(
    BuildContext context,
    DateTime initial,
  ) async {
    final date = await showAccessibleDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
    );
    if (date == null || !context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Widget build() => StatefulBuilder(
    builder: (context, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: title,
          decoration: const InputDecoration(labelText: 'Title *'),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_outlined),
          title: Text('Starts ${Fmt.dateTime(startsAt)} *'),
          trailing: TextButton(
            onPressed: () async {
              final picked = await _pickDateTime(context, startsAt);
              if (picked != null) setState(() => startsAt = picked);
            },
            child: const Text('Change'),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_available_outlined),
          title: Text(
            endsAt == null ? 'Ends (optional)' : 'Ends ${Fmt.dateTime(endsAt)}',
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (endsAt != null && isCreate)
                IconButton(
                  tooltip: 'Clear end time',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => endsAt = null),
                ),
              TextButton(
                onPressed: () async {
                  final picked = await _pickDateTime(
                    context,
                    endsAt ?? startsAt.add(const Duration(hours: 1)),
                  );
                  if (picked != null) setState(() => endsAt = picked);
                },
                child: Text(endsAt == null ? 'Set' : 'Change'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          isExpanded: true,
          initialValue: status,
          decoration: const InputDecoration(labelText: 'Status'),
          items: [
            const DropdownMenuItem(child: Text('Server default')),
            for (final s in MeetingStatus.known)
              DropdownMenuItem(value: s, child: Text(Fmt.humanize(s))),
          ],
          onChanged: (v) => setState(() => status = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: location,
          decoration: const InputDecoration(labelText: 'Location'),
        ),
        if (isCreate) ...[
          const SizedBox(height: 16),
          const Text('Link to at least one record (paste its ID):'),
          const SizedBox(height: 8),
          TextField(
            controller: leadId,
            decoration: const InputDecoration(labelText: 'Lead ID'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: accountId,
            decoration: const InputDecoration(labelText: 'Account ID'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: contactId,
            decoration: const InputDecoration(labelText: 'Contact ID'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: opportunityId,
            decoration: const InputDecoration(labelText: 'Opportunity ID'),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: notes,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Notes'),
        ),
      ],
    ),
  );
}
