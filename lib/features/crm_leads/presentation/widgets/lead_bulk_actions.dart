import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_operations/crm_operations.dart';
import 'package:material_ui/material_ui.dart';

/// Staff lead bulk actions (wave 45). Rendered only for sessions
/// holding `leads.bulk_assign` / `leads.bulk_tag`; the picker
/// fetches additionally gate on `team.view` / `tags.view`, so a
/// session without those keys triggers zero picker requests and
/// sees an honest notice instead.

/// Selection bar shown while multi-select mode is active.
class BulkSelectionBar extends StatelessWidget {
  const BulkSelectionBar({
    super.key,
    required this.selectedCount,
    required this.canAssign,
    required this.canTag,
    this.canBulkEdit = false,
    required this.busy,
    required this.onAssign,
    required this.onTag,
    this.onBulkEdit,
    required this.onClear,
  });

  final int selectedCount;
  final bool canAssign;
  final bool canTag;

  /// Bulk edit (`leads.bulk_update`, wave 67) with server
  /// dry-run preview before anything is written.
  final bool canBulkEdit;
  final bool busy;
  final VoidCallback onAssign;
  final VoidCallback onTag;
  final VoidCallback? onBulkEdit;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '$selectedCount selected',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            if (canAssign)
              FilledButton.tonalIcon(
                key: const Key('bulk-assign-button'),
                onPressed: busy || selectedCount == 0 ? null : onAssign,
                icon: const Icon(Icons.person_add_alt_outlined, size: 18),
                label: const Text('Assign'),
              ),
            if (canTag)
              FilledButton.tonalIcon(
                key: const Key('bulk-tag-button'),
                onPressed: busy || selectedCount == 0 ? null : onTag,
                icon: const Icon(Icons.label_outline, size: 18),
                label: const Text('Tag'),
              ),
            if (canBulkEdit)
              FilledButton.tonalIcon(
                key: const Key('bulk-edit-button'),
                onPressed: busy || selectedCount == 0 ? null : onBulkEdit,
                icon: const Icon(Icons.edit_note_outlined, size: 18),
                label: const Text('Bulk edit'),
              ),
            TextButton(
              key: const Key('bulk-clear-button'),
              onPressed: busy ? null : onClear,
              child: const Text('Clear selection'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Assign dialog. Returns `(confirmed, assignedTo)`; a null
/// [assignedTo] with `confirmed` true means unassign. Without
/// `team.view` the member list is never fetched and only
/// Unassign is offered.
Future<(bool, String?)?> showBulkAssignDialog(
  BuildContext context, {
  required int selectedCount,
  required bool canViewTeam,
}) => showDialog<(bool, String?)>(
  context: context,
  builder: (_) =>
      _BulkAssignDialog(selectedCount: selectedCount, canViewTeam: canViewTeam),
);

class _BulkAssignDialog extends ConsumerStatefulWidget {
  const _BulkAssignDialog({
    required this.selectedCount,
    required this.canViewTeam,
  });

  final int selectedCount;
  final bool canViewTeam;

  @override
  ConsumerState<_BulkAssignDialog> createState() => _BulkAssignDialogState();
}

class _BulkAssignDialogState extends ConsumerState<_BulkAssignDialog> {
  // Null = nothing picked yet; '' = unassign (member ids are
  // UUIDs, never empty); anything else is the member's user id.
  String? _pickedValue;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Assign ${widget.selectedCount} leads'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: RadioGroup<String>(
            groupValue: _pickedValue,
            onChanged: (value) => setState(() => _pickedValue = value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const RadioListTile<String>(
                  key: Key('bulk-assign-unassign'),
                  title: Text('Unassign'),
                  subtitle: Text('Remove the current assignee'),
                  value: '',
                ),
                if (!widget.canViewTeam)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      'Team members cannot be listed without the '
                      'team.view permission, so only unassigning is '
                      'available here.',
                    ),
                  )
                else
                  ref
                      .watch(teamProvider)
                      .when(
                        data: (members) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final member
                                in members
                                    .map(TeamMember.new)
                                    .where((m) => m.userId.isNotEmpty))
                              RadioListTile<String>(
                                key: Key('bulk-assign-member-${member.userId}'),
                                title: Text(member.displayName),
                                subtitle: member.email == null
                                    ? null
                                    : Text(member.email!),
                                value: member.userId,
                              ),
                          ],
                        ),
                        loading: () => const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (error, _) => Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: Text(
                            error is Failure
                                ? error.message
                                : 'Team members could not be loaded.',
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('bulk-assign-confirm'),
          onPressed: _pickedValue == null
              ? null
              : () => Navigator.of(context)
                    .pop((true, _pickedValue!.isEmpty ? null : _pickedValue)),
          child: const Text('Assign'),
        ),
      ],
    );
  }
}

/// Tag dialog: multi-select from the existing workspace tag
/// catalog. Returns the chosen tag ids, or null on cancel.
/// Without `tags.view` nothing is fetched and an honest notice
/// is shown instead.
Future<List<String>?> showBulkTagDialog(
  BuildContext context, {
  required int selectedCount,
  required bool canViewTags,
}) => showDialog<List<String>>(
  context: context,
  builder: (_) =>
      _BulkTagDialog(selectedCount: selectedCount, canViewTags: canViewTags),
);

class _BulkTagDialog extends ConsumerStatefulWidget {
  const _BulkTagDialog({
    required this.selectedCount,
    required this.canViewTags,
  });

  final int selectedCount;
  final bool canViewTags;

  @override
  ConsumerState<_BulkTagDialog> createState() => _BulkTagDialogState();
}

class _BulkTagDialogState extends ConsumerState<_BulkTagDialog> {
  final Set<String> _tagIds = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Tag ${widget.selectedCount} leads'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: !widget.canViewTags
              ? const Text(
                  'Tags cannot be listed without the tags.view '
                  'permission, so bulk tagging is unavailable here.',
                )
              : ref
                    .watch(allTagsProvider)
                    .when(
                      data: (tags) => tags.isEmpty
                          ? const Text('No tags exist in this workspace yet.')
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final tag in tags)
                                  CheckboxListTile(
                                    key: Key('bulk-tag-${tag.id}'),
                                    title: Text(tag.name),
                                    value: _tagIds.contains(tag.id),
                                    onChanged: (checked) => setState(() {
                                      if (checked ?? false) {
                                        _tagIds.add(tag.id);
                                      } else {
                                        _tagIds.remove(tag.id);
                                      }
                                    }),
                                  ),
                              ],
                            ),
                      loading: () => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (error, _) => Text(
                        error is Failure
                            ? error.message
                            : 'Tags could not be loaded.',
                      ),
                    ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('bulk-tag-confirm'),
          onPressed: _tagIds.isEmpty
              ? null
              : () => Navigator.of(context).pop(_tagIds.toList()),
          child: const Text('Apply tags'),
        ),
      ],
    );
  }
}

/// Purge confirmation. Expired coordinates are cleared
/// workspace-wide; the exact purged count is reported after.
Future<bool> showPurgeCoordinatesDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Purge expired coordinates?'),
      content: const Text(
        'This clears expired lead coordinates across the whole '
        'workspace. Leads themselves are not deleted.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('purge-coordinates-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Purge'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
