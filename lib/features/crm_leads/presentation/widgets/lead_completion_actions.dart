import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Lead completion dialogs (wave 67). Every dialog is shown only
/// for sessions holding the exact backend permission for its
/// endpoint (`leads.create`, `leads.bulk_update`,
/// `intelligence.update`, `fields.lead.ai.update`); the tag
/// picker inside bulk edit additionally gates its fetch on
/// `tags.view`. Dialogs only collect input — the caller performs
/// the request and shows the server's verbatim refusal.

typedef LeadCreateDraft = ({
  String businessName,
  String? segment,
  String? category,
  String? city,
  String? countryCode,
  String? email,
  String? phone,
  String? websiteUrl,
  String? notes,
});

/// Manual lead creation form (`POST /leads`). Only the business
/// name is required; blank optionals are omitted entirely.
Future<LeadCreateDraft?> showCreateLeadDialog(BuildContext context) =>
    showDialog<LeadCreateDraft>(
      context: context,
      builder: (_) => const _CreateLeadDialog(),
    );

class _CreateLeadDialog extends StatefulWidget {
  const _CreateLeadDialog();

  @override
  State<_CreateLeadDialog> createState() => _CreateLeadDialogState();
}

class _CreateLeadDialogState extends State<_CreateLeadDialog> {
  final _businessName = TextEditingController();
  final _category = TextEditingController();
  final _city = TextEditingController();
  final _countryCode = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _websiteUrl = TextEditingController();
  final _notes = TextEditingController();
  String? _segment;

  @override
  void dispose() {
    for (final controller in [
      _businessName,
      _category,
      _city,
      _countryCode,
      _email,
      _phone,
      _websiteUrl,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _clean(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New lead'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('create-lead-business-name'),
                controller: _businessName,
                decoration: const InputDecoration(
                  labelText: 'Business name *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                key: const Key('create-lead-segment'),
                initialValue: _segment,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Segment',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(child: Text('Not set')),
                  DropdownMenuItem(
                    value: 'no_website',
                    child: Text('No website'),
                  ),
                  DropdownMenuItem(
                    value: 'website_upgrade',
                    child: Text('Website upgrade'),
                  ),
                ],
                onChanged: (value) => setState(() => _segment = value),
              ),
              for (final (key, controller, label) in [
                ('create-lead-category', _category, 'Category'),
                ('create-lead-city', _city, 'City'),
                ('create-lead-country', _countryCode, 'Country code'),
                ('create-lead-email', _email, 'Email'),
                ('create-lead-phone', _phone, 'Phone'),
                ('create-lead-website', _websiteUrl, 'Website URL'),
              ]) ...[
                const SizedBox(height: 12),
                TextField(
                  key: Key(key),
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: label,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const Key('create-lead-notes'),
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notes',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('create-lead-confirm'),
          onPressed: _businessName.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop((
                  businessName: _businessName.text.trim(),
                  segment: _segment,
                  category: _clean(_category),
                  city: _clean(_city),
                  countryCode: _clean(_countryCode),
                  email: _clean(_email),
                  phone: _clean(_phone),
                  websiteUrl: _clean(_websiteUrl),
                  notes: _clean(_notes),
                )),
          child: const Text('Create lead'),
        ),
      ],
    );
  }
}

typedef LeadBulkEditDraft = ({
  String? status,
  String? segment,
  bool? doNotContact,
  List<String> addTagIds,
  List<String> removeTagIds,
});

/// Bulk-edit patch form (`POST /leads/bulk-update`). The caller
/// dry-runs first and shows the server preview before applying.
/// Tag changes additionally need `tags.assign` server-side, so
/// the tag controls render only with both `tags.view` (catalog
/// fetch) and `tags.assign` (mutation); without them the catalog
/// is never fetched and an honest notice shows instead.
Future<LeadBulkEditDraft?> showLeadBulkEditDialog(
  BuildContext context, {
  required int selectedCount,
  required bool canViewTags,
  required bool canAssignTags,
}) => showDialog<LeadBulkEditDraft>(
  context: context,
  builder: (_) => _LeadBulkEditDialog(
    selectedCount: selectedCount,
    canViewTags: canViewTags,
    canAssignTags: canAssignTags,
  ),
);

class _LeadBulkEditDialog extends ConsumerStatefulWidget {
  const _LeadBulkEditDialog({
    required this.selectedCount,
    required this.canViewTags,
    required this.canAssignTags,
  });

  final int selectedCount;
  final bool canViewTags;
  final bool canAssignTags;

  @override
  ConsumerState<_LeadBulkEditDialog> createState() =>
      _LeadBulkEditDialogState();
}

class _LeadBulkEditDialogState extends ConsumerState<_LeadBulkEditDialog> {
  String? _status;
  String? _segment;
  bool? _doNotContact;
  final Set<String> _addTagIds = {};
  final Set<String> _removeTagIds = {};

  bool get _hasPatch =>
      _status != null ||
      _segment != null ||
      _doNotContact != null ||
      _addTagIds.isNotEmpty ||
      _removeTagIds.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Bulk edit ${widget.selectedCount} leads'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'One patch is applied atomically: if any lead fails '
                'validation, nothing changes. You will see a server '
                'preview before anything is written.',
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                key: const Key('bulk-edit-status'),
                initialValue: _status,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(child: Text('No change')),
                  for (final status in LeadStatuses.all)
                    DropdownMenuItem(
                      value: status,
                      child: Text(Fmt.humanize(status)),
                    ),
                ],
                onChanged: (value) => setState(() => _status = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                key: const Key('bulk-edit-segment'),
                initialValue: _segment,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Segment',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(child: Text('No change')),
                  DropdownMenuItem(
                    value: 'no_website',
                    child: Text('No website'),
                  ),
                  DropdownMenuItem(
                    value: 'website_upgrade',
                    child: Text('Website upgrade'),
                  ),
                ],
                onChanged: (value) => setState(() => _segment = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<bool?>(
                key: const Key('bulk-edit-do-not-contact'),
                initialValue: _doNotContact,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Do not contact',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(child: Text('No change')),
                  DropdownMenuItem(value: true, child: Text('Yes')),
                  DropdownMenuItem(value: false, child: Text('No')),
                ],
                onChanged: (value) => setState(() => _doNotContact = value),
              ),
              const SizedBox(height: 16),
              Text('Tags', style: Theme.of(context).textTheme.titleSmall),
              if (!widget.canViewTags || !widget.canAssignTags)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    !widget.canViewTags
                        ? 'Tags cannot be listed without the tags.view '
                              'permission, so tag changes are '
                              'unavailable here.'
                        : 'Tag changes need the tags.assign '
                              'permission, so they are unavailable '
                              'here. Other fields can still be edited.',
                  ),
                )
              else
                ref
                    .watch(allTagsProvider)
                    .when(
                      data: (tags) => tags.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'No tags exist in this workspace yet.',
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final tag in tags) ...[
                                  CheckboxListTile(
                                    key: Key('bulk-edit-add-tag-${tag.id}'),
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text('Add "${tag.name}"'),
                                    value: _addTagIds.contains(tag.id),
                                    onChanged: (checked) => setState(() {
                                      if (checked ?? false) {
                                        _addTagIds.add(tag.id);
                                        _removeTagIds.remove(tag.id);
                                      } else {
                                        _addTagIds.remove(tag.id);
                                      }
                                    }),
                                  ),
                                  CheckboxListTile(
                                    key: Key('bulk-edit-remove-tag-${tag.id}'),
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text('Remove "${tag.name}"'),
                                    value: _removeTagIds.contains(tag.id),
                                    onChanged: (checked) => setState(() {
                                      if (checked ?? false) {
                                        _removeTagIds.add(tag.id);
                                        _addTagIds.remove(tag.id);
                                      } else {
                                        _removeTagIds.remove(tag.id);
                                      }
                                    }),
                                  ),
                                ],
                              ],
                            ),
                      loading: () => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (error, _) => Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          error is Failure
                              ? error.message
                              : 'Tags could not be loaded.',
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('bulk-edit-preview'),
          onPressed: !_hasPatch
              ? null
              : () => Navigator.of(context).pop((
                  status: _status,
                  segment: _segment,
                  doNotContact: _doNotContact,
                  addTagIds: _addTagIds.toList(),
                  removeTagIds: _removeTagIds.toList(),
                )),
          child: const Text('Preview changes'),
        ),
      ],
    );
  }
}

/// Intelligence profile editor (`PUT /leads/{id}/intelligence`).
/// The endpoint is a full-profile upsert, so the returned body
/// echoes every current server field (evidence citations,
/// revenue/team-size figures, postal code, confidences) and
/// overrides only what this form edits — nothing is wiped by
/// omission. List fields are edited one entry per line.
Future<JsonMap?> showIntelligenceEditDialog(
  BuildContext context, {
  required LeadIntelligence? current,
}) => showDialog<JsonMap>(
  context: context,
  builder: (_) => _IntelligenceEditDialog(current: current),
);

class _IntelligenceEditDialog extends StatefulWidget {
  const _IntelligenceEditDialog({required this.current});
  final LeadIntelligence? current;

  @override
  State<_IntelligenceEditDialog> createState() =>
      _IntelligenceEditDialogState();
}

class _IntelligenceEditDialogState extends State<_IntelligenceEditDialog> {
  late final _summary = TextEditingController(
    text: widget.current?.summary ?? '',
  );
  late final _needs = TextEditingController(
    text: (widget.current?.needs ?? const []).join('\n'),
  );
  late final _painPoints = TextEditingController(
    text: (widget.current?.painPoints ?? const []).join('\n'),
  );
  late final _recommended = TextEditingController(
    text: (widget.current?.recommendedServices ?? const []).join('\n'),
  );
  late final _skills = TextEditingController(
    text: (widget.current?.skills ?? const []).join('\n'),
  );
  late final _capabilities = TextEditingController(
    text: (widget.current?.capabilities ?? const []).join('\n'),
  );
  late final _talkTrack = TextEditingController(
    text: widget.current?.talkTrack ?? '',
  );
  late final _objection = TextEditingController(
    text: widget.current?.objectionHandling ?? '',
  );
  late final _region = TextEditingController(
    text: widget.current?.region ?? '',
  );
  late final _timezone = TextEditingController(
    text: widget.current?.timezone ?? '',
  );
  late final _locationNotes = TextEditingController(
    text: widget.current?.locationNotes ?? '',
  );
  late final _confidence = TextEditingController(
    text: widget.current?.overallConfidence?.toString() ?? '',
  );

  @override
  void dispose() {
    for (final controller in [
      _summary,
      _needs,
      _painPoints,
      _recommended,
      _skills,
      _capabilities,
      _talkTrack,
      _objection,
      _region,
      _timezone,
      _locationNotes,
      _confidence,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController controller) => controller.text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  String? _clean(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  JsonMap _body() {
    final fields = widget.current?.fields ?? const <String, Object?>{};
    // Echo the complete current profile for every upsert field
    // this form does not edit, verbatim from the server record.
    const echoedKeys = [
      'evidence_citations',
      'postal_code',
      'revenue_potential_min_usd',
      'revenue_potential_max_usd',
      'revenue_potential_basis',
      'revenue_potential_confidence',
      'team_size_min',
      'team_size_max',
      'team_size_basis',
      'team_size_confidence',
    ];
    return {
      for (final key in echoedKeys)
        key: fields[key] ?? (key == 'evidence_citations' ? const [] : null),
      'summary': _clean(_summary),
      'needs': _lines(_needs),
      'pain_points': _lines(_painPoints),
      'recommended_services': _lines(_recommended),
      'skills': _lines(_skills),
      'capabilities': _lines(_capabilities),
      'talk_track': _clean(_talkTrack),
      'objection_handling': _clean(_objection),
      'region': _clean(_region),
      'timezone': _clean(_timezone),
      'location_notes': _clean(_locationNotes),
      'overall_confidence': int.tryParse(_confidence.text.trim()),
    };
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit intelligence profile'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Saving replaces the whole profile. Figures and '
                'evidence not shown here are kept exactly as the '
                'server has them. List fields take one entry per line.',
              ),
              for (final (key, controller, label, lines) in [
                ('intel-summary', _summary, 'Summary', 3),
                ('intel-needs', _needs, 'Needs (one per line)', 3),
                (
                  'intel-pain-points',
                  _painPoints,
                  'Pain points (one per line)',
                  3,
                ),
                (
                  'intel-recommended',
                  _recommended,
                  'Recommended services (one slug per line)',
                  3,
                ),
                ('intel-skills', _skills, 'Skills (one per line)', 2),
                (
                  'intel-capabilities',
                  _capabilities,
                  'Capabilities (one per line)',
                  2,
                ),
                ('intel-talk-track', _talkTrack, 'Talk track', 3),
                ('intel-objection', _objection, 'Objection handling', 3),
                ('intel-region', _region, 'Region', 1),
                ('intel-timezone', _timezone, 'Timezone', 1),
                ('intel-location-notes', _locationNotes, 'Location notes', 2),
                (
                  'intel-confidence',
                  _confidence,
                  'Overall confidence (0–100, blank = unknown)',
                  1,
                ),
              ]) ...[
                const SizedBox(height: 12),
                TextField(
                  key: Key(key),
                  controller: controller,
                  maxLines: lines,
                  keyboardType: key == 'intel-confidence'
                      ? TextInputType.number
                      : TextInputType.multiline,
                  decoration: InputDecoration(
                    labelText: label,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('intel-save'),
          onPressed: () => Navigator.of(context).pop(_body()),
          child: const Text('Save profile'),
        ),
      ],
    );
  }
}

typedef AnalysisPointDraft = ({
  String kind,
  String text,
  String? evidence,
  int? confidence,
});

/// Add-analysis-point form (`POST /leads/{id}/analysis-points`).
Future<AnalysisPointDraft?> showAddAnalysisPointDialog(BuildContext context) =>
    showDialog<AnalysisPointDraft>(
      context: context,
      builder: (_) => const _AddAnalysisPointDialog(),
    );

class _AddAnalysisPointDialog extends StatefulWidget {
  const _AddAnalysisPointDialog();

  @override
  State<_AddAnalysisPointDialog> createState() =>
      _AddAnalysisPointDialogState();
}

class _AddAnalysisPointDialogState extends State<_AddAnalysisPointDialog> {
  String _kind = AnalysisKinds.all.first;
  final _text = TextEditingController();
  final _evidence = TextEditingController();
  final _confidence = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    _evidence.dispose();
    _confidence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add analysis point'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                key: const Key('analysis-point-kind'),
                initialValue: _kind,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Kind',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final kind in AnalysisKinds.all)
                    DropdownMenuItem(
                      value: kind,
                      child: Text(Fmt.humanize(kind)),
                    ),
                ],
                onChanged: (value) => setState(() => _kind = value ?? _kind),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('analysis-point-text'),
                controller: _text,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Point *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('analysis-point-evidence'),
                controller: _evidence,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Evidence',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('analysis-point-confidence'),
                controller: _confidence,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Confidence (0–100, blank = unknown)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('analysis-point-confirm'),
          onPressed: _text.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop((
                  kind: _kind,
                  text: _text.text.trim(),
                  evidence: _evidence.text.trim().isEmpty
                      ? null
                      : _evidence.text.trim(),
                  confidence: int.tryParse(_confidence.text.trim()),
                )),
          child: const Text('Add point'),
        ),
      ],
    );
  }
}
