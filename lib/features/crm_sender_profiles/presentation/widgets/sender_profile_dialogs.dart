import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/usecases/sender_profile_usecases.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/controllers/sender_profiles_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Create/edit dialog. Update is a full replace, so editing
/// prefills every field and the dialog warns that saving
/// overwrites the whole profile. [canView] is false for a
/// manage-without-view session: create calls the repository
/// directly and never touches the list provider (which would
/// fetch). Server errors are shown verbatim and keep the
/// dialog open.
Future<void> showSenderProfileEditor(
  BuildContext context, {
  required bool canView,
  SenderProfile? existing,
}) async {
  final saved = await showDialog<SenderProfile>(
    context: context,
    builder: (_) => _SenderProfileDialog(canView: canView, existing: existing),
  );
  if (saved == null || !context.mounted) return;
  showSnack(
    context,
    existing == null
        ? 'Created sender profile "${saved.displayName}".'
        : 'Saved sender profile "${saved.displayName}".',
  );
}

class _SenderProfileDialog extends ConsumerStatefulWidget {
  const _SenderProfileDialog({required this.canView, this.existing});
  final bool canView;
  final SenderProfile? existing;

  @override
  ConsumerState<_SenderProfileDialog> createState() =>
      _SenderProfileDialogState();
}

class _SenderProfileDialogState extends ConsumerState<_SenderProfileDialog> {
  late final _displayName = TextEditingController(
    text: widget.existing?.displayName ?? '',
  );
  late final _handle = TextEditingController(
    text: widget.existing?.handleOrAddress ?? '',
  );
  late final _profileUrl = TextEditingController(
    text: widget.existing?.profileUrl ?? '',
  );
  late final _signature = TextEditingController(
    text: widget.existing?.signature ?? '',
  );

  /// Null only when editing a profile whose channel the
  /// backend no longer accepts: the operator must pick a
  /// known channel explicitly instead of the app silently
  /// rewriting it.
  late String? _channel =
      senderProfileChannels.contains(widget.existing?.channel)
      ? widget.existing!.channel
      : (widget.existing == null ? 'whatsapp' : null);
  late bool _isDefault = widget.existing?.isDefault ?? false;
  late bool _isActive = widget.existing?.isActive ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _displayName.dispose();
    _handle.dispose();
    _profileUrl.dispose();
    _signature.dispose();
    super.dispose();
  }

  String get _handleHelper => switch (_channel) {
    'email' => 'Email address as shown to recipients.',
    'instagram' => 'Instagram handle as shown to recipients, no spaces.',
    'whatsapp' => 'WhatsApp number as shown to recipients.',
    _ => 'Number, handle or address as shown to recipients.',
  };

  Future<void> _save() async {
    final input = SenderProfileInput(
      channel: _channel ?? widget.existing?.channel ?? '',
      displayName: _displayName.text,
      handleOrAddress: _handle.text,
      profileUrl: _profileUrl.text,
      signature: _signature.text,
      isDefault: _isDefault,
      isActive: _isActive,
    );
    final validationError = validateSenderProfileInput(input);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    final existing = widget.existing;
    final result = existing != null
        ? await ref
              .read(senderProfilesProvider.notifier)
              .update(existing.id, input)
        : widget.canView
        ? await ref.read(senderProfilesProvider.notifier).create(input)
        : await ref.read(senderProfilesRepositoryProvider).create(input);
    if (!mounted) return;
    if (ref.read(sessionProvider)?.workspace.id != workspaceId) {
      // Workspace switched mid-save: the change landed in the
      // previous workspace; do not report it here.
      Navigator.of(context).pop();
      return;
    }
    result.fold(
      (saved) => Navigator.of(context).pop(saved),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return AlertDialog(
      title: Text(editing ? 'Edit sender profile' : 'New sender profile'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              NoticeBanner(
                message: editing
                    ? 'Saving replaces the whole profile: empty '
                          'profile URL or signature overwrite '
                          'what was stored before. Display '
                          'identity only — never enter a '
                          'password or credential here, and '
                          'nothing here sends a message.'
                    : 'Display identity only — never enter a '
                          'password or credential here, and '
                          'nothing here sends a message.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _channel,
                decoration: const InputDecoration(
                  labelText: 'Channel',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final channel in senderProfileChannels)
                    DropdownMenuItem(
                      value: channel,
                      child: Text(senderChannelLabel(channel)),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (next) => setState(() => _channel = next),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _displayName,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _handle,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Handle or address',
                  helperText: _handleHelper,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _profileUrl,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Profile URL (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _signature,
                minLines: 2,
                maxLines: 6,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  labelText: 'Signature (optional)',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Default for this channel'),
                subtitle: const Text(
                  'Making an active profile default clears the '
                  'previous default for the same channel.',
                ),
                value: _isDefault,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _isDefault = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                value: _isActive,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _isActive = value),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Saving…' : 'Save profile'),
        ),
      ],
    );
  }
}

/// Read-only detail with selectable values.
Future<void> showSenderProfileDetail(
  BuildContext context,
  SenderProfile profile,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(profile.displayName),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _DetailRow('Channel', senderChannelLabel(profile.channel)),
            _DetailRow('Handle or address', profile.handleOrAddress),
            _DetailRow('Profile URL', profile.profileUrl ?? 'Not set'),
            _DetailRow('Signature', profile.signature ?? 'Not set'),
            _DetailRow('Default', profile.isDefault ? 'Yes' : 'No'),
            _DetailRow('Active', profile.isActive ? 'Yes' : 'No'),
            _DetailRow('Created', Fmt.dateTime(profile.createdAt)),
            _DetailRow('Updated', Fmt.dateTime(profile.updatedAt)),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
    ],
  ),
);

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          SelectableText(value),
        ],
      ),
    );
  }
}

/// Delete confirmation. The profile is removed from the list
/// only after the server confirms; a server error is shown
/// verbatim and keeps the dialog open.
Future<void> showDeleteSenderProfile(
  BuildContext context,
  SenderProfile profile,
) async {
  final deleted = await showDialog<bool>(
    context: context,
    builder: (_) => _DeleteSenderProfileDialog(profile: profile),
  );
  if (deleted != true || !context.mounted) return;
  showSnack(context, 'Deleted sender profile "${profile.displayName}".');
}

class _DeleteSenderProfileDialog extends ConsumerStatefulWidget {
  const _DeleteSenderProfileDialog({required this.profile});
  final SenderProfile profile;

  @override
  ConsumerState<_DeleteSenderProfileDialog> createState() =>
      _DeleteSenderProfileDialogState();
}

class _DeleteSenderProfileDialogState
    extends ConsumerState<_DeleteSenderProfileDialog> {
  bool _deleting = false;
  String? _error;

  Future<void> _delete() async {
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _deleting = true;
      _error = null;
    });
    final result = await ref
        .read(senderProfilesProvider.notifier)
        .delete(widget.profile.id);
    if (!mounted) return;
    if (ref.read(sessionProvider)?.workspace.id != workspaceId) {
      Navigator.of(context).pop();
      return;
    }
    result.fold(
      (_) => Navigator.of(context).pop(true),
      (failure) => setState(() {
        _deleting = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete sender profile?'),
      content: SizedBox(
        width: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 12),
            ],
            Text(
              'Delete the ${senderChannelLabel(widget.profile.channel)} '
              'sender profile "${widget.profile.displayName}" '
              '(${widget.profile.handleOrAddress})? This '
              'removes the display identity only.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _deleting ? null : _delete,
          icon: const Icon(Icons.delete_outline),
          label: Text(_deleting ? 'Deleting…' : 'Delete'),
        ),
      ],
    );
  }
}
