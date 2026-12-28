import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/controllers/prospecting_controller.dart';
import 'package:material_ui/material_ui.dart';

String placeSubtitle(PlaceSummary place) =>
    [?place.category, ?place.city, ?place.countryCode].join(' · ');

List<(String, String?)> placeRows(PlaceSummary place) => [
  ('Category', place.category),
  ('City', place.city),
  ('Country', place.countryCode),
  ('Address', place.address),
  ('Phone', place.phone),
  ('Website', place.websiteUrl),
  (
    'Rating',
    place.rating == null
        ? null
        : '${place.rating!.toStringAsFixed(1)} / 5'
              '${place.reviewCount == null ? '' : ' (${place.reviewCount} reviews)'}',
  ),
  ('Segment on save', Fmt.humanize(place.derivedSegment)),
];

/// Place details fetched fresh from the provider
/// (`GET /prospecting/places/{id}`, `prospecting.search`).
Future<void> showPlaceDetails(
  BuildContext context,
  WidgetRef ref,
  PlaceSummary place, {
  required String provider,
  required bool canSave,
}) async {
  final workspaceId = ref.read(sessionProvider)?.workspace.id;
  final result = await ref
      .read(prospectingRepositoryProvider)
      .placeDetails(place.placeId);
  if (!context.mounted) return;
  // Discard a response that started under another workspace.
  if (ref.read(sessionProvider)?.workspace.id != workspaceId) return;
  result.fold(
    (details) => showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(details.name),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: DetailRows(rows: placeRows(details)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          if (canSave)
            FilledButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                showSaveProspect(context, ref, details, provider: provider);
              },
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Save as lead'),
            ),
        ],
      ),
    ),
    (failure) => showSnack(context, failure.message),
  );
}

/// Save-as-lead dialog (`prospecting.save`): optional segment
/// override and notes. Server errors (409 duplicate, 403 notes
/// permission) are shown verbatim and keep the dialog open.
Future<void> showSaveProspect(
  BuildContext context,
  WidgetRef ref,
  PlaceSummary place, {
  required String provider,
}) async {
  final saved = await showDialog<SavedProspectLead>(
    context: context,
    builder: (_) => _SaveProspectDialog(place: place, provider: provider),
  );
  if (saved == null || !context.mounted) return;
  ref.read(savedPlacesProvider.notifier).mark(place.placeId);
  showSnack(
    context,
    'Saved "${saved.businessName}" as a lead '
    '(${Fmt.humanize(saved.segment)}, ${Fmt.humanize(saved.status)}).',
  );
}

class _SaveProspectDialog extends ConsumerStatefulWidget {
  const _SaveProspectDialog({required this.place, required this.provider});
  final PlaceSummary place;
  final String provider;

  @override
  ConsumerState<_SaveProspectDialog> createState() =>
      _SaveProspectDialogState();
}

class _SaveProspectDialogState extends ConsumerState<_SaveProspectDialog> {
  String? _segment;
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final workspaceId = ref.read(sessionProvider)?.workspace.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(prospectingRepositoryProvider)
        .save(
          widget.place,
          provider: widget.provider,
          segment: _segment,
          notes: _notes.text,
        );
    if (!mounted) return;
    if (ref.read(sessionProvider)?.workspace.id != workspaceId) {
      // Workspace switched mid-save: the lead was created in the
      // previous workspace; do not mark/snackbar it here.
      Navigator.of(context).pop();
      return;
    }
    result.fold(
      (lead) => Navigator.of(context).pop(lead),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    return AlertDialog(
      title: const Text('Save as lead'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(place.name, style: Theme.of(context).textTheme.titleMedium),
              if (placeSubtitle(place).isNotEmpty) Text(placeSubtitle(place)),
              const SizedBox(height: 16),
              const Text('Segment'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('Auto (${Fmt.humanize(place.derivedSegment)})'),
                    selected: _segment == null,
                    onSelected: (_) => setState(() => _segment = null),
                  ),
                  for (final segment in prospectSegments)
                    ChoiceChip(
                      label: Text(Fmt.humanize(segment)),
                      selected: _segment == segment,
                      onSelected: (_) => setState(() => _segment = segment),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  helperText:
                      'Internal notes need the lead internal-fields '
                      'permission; the server rejects the save without it.',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                NoticeBanner(message: _error!, isError: true),
              ],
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
          icon: const Icon(Icons.person_add_outlined),
          label: Text(_saving ? 'Saving…' : 'Save as lead'),
        ),
      ],
    );
  }
}
