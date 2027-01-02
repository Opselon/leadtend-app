import 'dart:async';

import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:material_ui/material_ui.dart';

/// Relationship lifecycle dialogs: create, status
/// change and buyer-private notes. Every mutation confirms
/// first naming the record, refusals stay verbatim in the
/// dialog, and callers update their list only from the
/// server-confirmed response returned here.

Future<JsonMap?> showCreateRelationshipDialog(
  BuildContext context, {
  required B2bRepository repo,
  required List<JsonMap> ownBusinesses,
  required List<JsonMap> directory,
}) => showDialog<JsonMap>(
  context: context,
  barrierDismissible: false,
  builder: (context) => _CreateRelationshipDialog(
    repo: repo,
    ownBusinesses: ownBusinesses,
    directory: directory,
  ),
);

class _CreateRelationshipDialog extends StatefulWidget {
  const _CreateRelationshipDialog({
    required this.repo,
    required this.ownBusinesses,
    required this.directory,
  });
  final B2bRepository repo;
  final List<JsonMap> ownBusinesses;
  final List<JsonMap> directory;

  @override
  State<_CreateRelationshipDialog> createState() =>
      _CreateRelationshipDialogState();
}

class _CreateRelationshipDialogState extends State<_CreateRelationshipDialog> {
  String? _buyerId;
  String? _supplierId;
  String _status = 'prospect';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.ownBusinesses.length == 1) {
      _buyerId = widget.ownBusinesses.single.str('id');
    }
  }

  String _nameOf(List<JsonMap> rows, String? id, String idKey) {
    for (final row in rows) {
      if (row.str(idKey) == id) return row.str('name') ?? 'Business';
    }
    return 'Business';
  }

  Future<void> _submit() async {
    final payload = buildRelationshipPayload(
      buyerBusinessId: _buyerId,
      supplierBusinessId: _supplierId,
      status: _status,
    );
    if (payload.error != null) {
      setState(() => _error = payload.error);
      return;
    }
    final buyer = _nameOf(widget.ownBusinesses, _buyerId, 'id');
    final supplier = _nameOf(widget.directory, _supplierId, 'business_id');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // Phone height at large text: title + content
        // scroll instead of overflowing the dialog.
        scrollable: true,
        title: const Text('Add supplier relationship'),
        content: Text(
          'Add "$supplier" as a supplier of "$buyer" with '
          'status ${Fmt.humanize(_status)}? The relationship is '
          'private to your business and recorded in the B2B '
          'event log.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('b2b-rel-create-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add supplier'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repo.createRelationship(payload.body!);
    if (!mounted) return;
    result.fold(
      (created) => Navigator.pop(context, created),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The server only accepts verified suppliers; unverified
    // directory rows are not offered as choices.
    final suppliers = [
      for (final entry in widget.directory)
        if (entry.str('business_id') != null &&
            entry.str('business_id') != _buyerId &&
            entry.boolean('verified') == true)
          entry,
    ];
    return AlertDialog(
      title: const Text('Add supplier'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              if (widget.ownBusinesses.isEmpty)
                const Text(
                  'You have no registered business yet. Register '
                  'a business before adding suppliers.',
                )
              else
                DropdownButtonFormField<String>(
                  key: const Key('b2b-rel-buyer'),
                  initialValue: _buyerId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Buying business',
                  ),
                  items: [
                    for (final business in widget.ownBusinesses)
                      if (business.str('id') != null)
                        DropdownMenuItem(
                          value: business.str('id'),
                          child: Text(business.str('name') ?? 'Business'),
                        ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() {
                          _buyerId = value;
                          if (_supplierId == value) _supplierId = null;
                        }),
                ),
              const SizedBox(height: 12),
              if (suppliers.isEmpty)
                const Text(
                  'No verified suppliers are in the directory yet. '
                  'Only verified businesses can become suppliers.',
                )
              else
                DropdownButtonFormField<String>(
                  key: const Key('b2b-rel-supplier'),
                  initialValue: _supplierId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Verified supplier',
                  ),
                  items: [
                    for (final entry in suppliers)
                      DropdownMenuItem(
                        value: entry.str('business_id'),
                        child: Text(entry.str('name') ?? 'Supplier'),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _supplierId = value),
                ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('b2b-rel-status'),
                initialValue: _status,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Initial status'),
                items: [
                  for (final status in relationshipStatuses)
                    DropdownMenuItem(
                      value: status,
                      child: Text(Fmt.humanize(status)),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _status = value ?? _status),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('b2b-rel-create'),
          onPressed: _busy || widget.ownBusinesses.isEmpty || suppliers.isEmpty
              ? null
              : () => unawaited(_submit()),
          child: Text(_busy ? 'Adding…' : 'Add supplier'),
        ),
      ],
    );
  }
}

Future<JsonMap?> showRelationshipStatusDialog(
  BuildContext context, {
  required B2bRepository repo,
  required JsonMap relationship,
}) => showDialog<JsonMap>(
  context: context,
  barrierDismissible: false,
  builder: (context) =>
      _RelationshipStatusDialog(repo: repo, relationship: relationship),
);

class _RelationshipStatusDialog extends StatefulWidget {
  const _RelationshipStatusDialog({
    required this.repo,
    required this.relationship,
  });
  final B2bRepository repo;
  final JsonMap relationship;

  @override
  State<_RelationshipStatusDialog> createState() =>
      _RelationshipStatusDialogState();
}

class _RelationshipStatusDialogState extends State<_RelationshipStatusDialog> {
  late String _status = widget.relationship.str('status') ?? 'prospect';
  bool _busy = false;
  String? _error;

  String get _current => widget.relationship.str('status') ?? 'prospect';
  String get _supplier =>
      widget.relationship.str('supplier_name') ?? 'Supplier';

  Future<void> _submit() async {
    final payload = buildRelationshipStatusPayload(_status);
    if (payload.error != null) {
      setState(() => _error = payload.error);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // Phone height at large text: title + content
        // scroll instead of overflowing the dialog.
        scrollable: true,
        title: const Text('Change supplier status'),
        content: Text(
          'Change "$_supplier" from ${Fmt.humanize(_current)} '
          'to ${Fmt.humanize(_status)}? The transition is '
          'recorded in the B2B event log.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('b2b-rel-status-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Change status'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repo.updateRelationshipStatus(
      widget.relationship.str('id')!,
      payload.body!,
    );
    if (!mounted) return;
    result.fold(
      (updated) => Navigator.pop(context, updated),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Phone height at large text: title + content
      // scroll instead of overflowing the dialog.
      scrollable: true,
      title: Text('Status — $_supplier'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 12),
            ],
            Text('Current status: ${Fmt.humanize(_current)}'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('b2b-rel-new-status'),
              initialValue: _status,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'New status'),
              items: [
                for (final status in relationshipStatuses)
                  DropdownMenuItem(
                    value: status,
                    child: Text(Fmt.humanize(status)),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _status = value ?? _status),
            ),
            const SizedBox(height: 8),
            const Text(
              'Any status can follow any other; qualification '
              'score and notes are kept.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('b2b-rel-status-save'),
          onPressed: _busy || _status == _current
              ? null
              : () => unawaited(_submit()),
          child: Text(_busy ? 'Saving…' : 'Change status'),
        ),
      ],
    );
  }
}

/// Returns true when a note was added (server-confirmed), so the
/// caller can refresh its note count.
Future<bool> showRelationshipNotesDialog(
  BuildContext context, {
  required B2bRepository repo,
  required JsonMap relationship,
  required bool canManage,
}) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (context) => _RelationshipNotesDialog(
      repo: repo,
      relationship: relationship,
      canManage: canManage,
    ),
  );
  return changed ?? false;
}

class _RelationshipNotesDialog extends StatefulWidget {
  const _RelationshipNotesDialog({
    required this.repo,
    required this.relationship,
    required this.canManage,
  });
  final B2bRepository repo;
  final JsonMap relationship;
  final bool canManage;

  @override
  State<_RelationshipNotesDialog> createState() =>
      _RelationshipNotesDialogState();
}

class _RelationshipNotesDialogState extends State<_RelationshipNotesDialog> {
  final _draft = TextEditingController();
  List<JsonMap> _notes = const [];
  int _total = 0;
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  String? _error;

  String get _id => widget.relationship.str('id')!;
  String get _supplier =>
      widget.relationship.str('supplier_name') ?? 'Supplier';

  @override
  void initState() {
    super.initState();
    unawaited(_load(offset: 0));
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _load({required int offset}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.repo.relationshipNotes(_id, offset: offset);
    if (!mounted) return;
    result.fold(
      (body) => setState(() {
        _loading = false;
        final items = b2bItemsOf(body);
        _notes = offset == 0 ? items : [..._notes, ...items];
        _total = body.integer('total') ?? _notes.length;
      }),
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
    );
  }

  Future<void> _add() async {
    final payload = buildRelationshipNotePayload(_draft.text);
    if (payload.error != null) {
      setState(() => _error = payload.error);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // Phone height at large text: title + content
        // scroll instead of overflowing the dialog.
        scrollable: true,
        title: const Text('Add private note'),
        content: Text(
          'Add this note to "$_supplier"? Notes are private to '
          'your business and cannot be edited or deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('b2b-note-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add note'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repo.addRelationshipNote(_id, payload.body!);
    if (!mounted) return;
    result.fold(
      (note) => setState(() {
        _busy = false;
        _changed = true;
        _draft.clear();
        // Prepend only the server-confirmed note.
        _notes = [note, ..._notes];
        _total += 1;
      }),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Notes — $_supplier'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Private to your buying business; the supplier '
                'never sees these notes.',
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              if (_loading && _notes.isEmpty)
                const Text('Loading notes…')
              else if (_notes.isEmpty)
                const Text('No notes yet for this supplier.')
              else ...[
                for (final note in _notes)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(note.str('body') ?? ''),
                    subtitle: Text(Fmt.dateTime(note.date('created_at'))),
                  ),
                if (_notes.length < _total)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      key: const Key('b2b-notes-more'),
                      onPressed: _loading
                          ? null
                          : () => unawaited(_load(offset: _notes.length)),
                      child: Text('Load more (${_notes.length} of $_total)'),
                    ),
                  ),
              ],
              if (widget.canManage) ...[
                const SizedBox(height: 16),
                TextField(
                  key: const Key('b2b-note-draft'),
                  controller: _draft,
                  maxLines: 3,
                  maxLength: 4000,
                  decoration: const InputDecoration(
                    labelText: 'New note',
                    hintText: 'Private note about this supplier',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, _changed),
          child: const Text('Close'),
        ),
        if (widget.canManage)
          FilledButton(
            key: const Key('b2b-note-add'),
            onPressed: _busy ? null : () => unawaited(_add()),
            child: Text(_busy ? 'Adding…' : 'Add note'),
          ),
      ],
    );
  }
}
