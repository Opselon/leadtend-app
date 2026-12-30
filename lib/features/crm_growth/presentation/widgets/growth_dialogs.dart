import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/domain/usecases/growth_usecases.dart';
import 'package:material_ui/material_ui.dart';

/// Form dialogs for growth writes: stay open with the backend error
/// envelope verbatim on failure, close only after server
/// confirmation. Validation runs before any round-trip.
Future<bool> _showForm(
  BuildContext context, {
  required String title,
  required String submitLabel,
  required Widget Function() builder,
  required Future<Failure?> Function() onSubmit,
  void Function()? onDispose,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _FormDialog(
      title: title,
      submitLabel: submitLabel,
      builder: builder,
      onSubmit: onSubmit,
      onDispose: onDispose,
    ),
  );
  return result ?? false;
}

class _FormDialog extends StatefulWidget {
  const _FormDialog({
    required this.title,
    required this.submitLabel,
    required this.builder,
    required this.onSubmit,
    this.onDispose,
  });
  final String title;
  final String submitLabel;
  final Widget Function() builder;
  final Future<Failure?> Function() onSubmit;
  final void Function()? onDispose;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    widget.onDispose?.call();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await widget.onSubmit();
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = failure.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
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
              AbsorbPointer(absorbing: _busy, child: widget.builder()),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.submitLabel),
        ),
      ],
    );
  }
}

Widget _field(
  TextEditingController controller,
  String label, {
  bool required = false,
  String? hint,
  TextInputType? keyboardType,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        hintText: hint,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

Widget _dropdown({
  required String label,
  required String? value,
  required List<String> options,
  required ValueChanged<String?> onChanged,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String?>(
      isExpanded: true,
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem<String?>(child: Text('Any')),
        for (final option in options)
          DropdownMenuItem<String?>(
            value: option,
            child: Text(Fmt.humanize(option)),
          ),
      ],
      onChanged: onChanged,
    ),
  );
}

/// Create/edit saved segment. Every definition field the backend
/// supports is editable; clearing a field really clears it (the
/// whole definition is sent on patch).
Future<bool> showSegmentForm(
  BuildContext context, {
  SavedSegment? existing,
  required Future<Failure?> Function(SegmentDraft draft) onSubmit,
}) {
  final d = existing?.definition ?? const SegmentDefinition();
  final name = TextEditingController(text: existing?.name ?? '');
  final search = TextEditingController(text: d.search ?? '');
  final category = TextEditingController(text: d.category ?? '');
  final city = TextEditingController(text: d.city ?? '');
  final country = TextEditingController(text: d.countryCode ?? '');
  final minRating = TextEditingController(text: d.minRating?.toString() ?? '');
  final minReviews = TextEditingController(
    text: d.minReviewCount?.toString() ?? '',
  );
  var status = d.status;
  var segment = d.segment;
  var channel = d.hasChannel;
  return _showForm(
    context,
    title: existing == null ? 'New saved segment' : 'Edit saved segment',
    submitLabel: existing == null ? 'Create segment' : 'Save segment',
    onDispose: () {
      for (final c in [
        name,
        search,
        category,
        city,
        country,
        minRating,
        minReviews,
      ]) {
        c.dispose();
      }
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(name, 'Segment name', required: true),
          _field(search, 'Search text'),
          _field(category, 'Category'),
          _field(city, 'City'),
          _field(country, 'Country code', hint: 'e.g. DE'),
          _dropdown(
            label: 'Lead status',
            value: status,
            options: leadStatuses,
            onChanged: (v) => setState(() => status = v),
          ),
          _dropdown(
            label: 'Prospect segment',
            value: segment,
            options: prospectSegments,
            onChanged: (v) => setState(() => segment = v),
          ),
          _dropdown(
            label: 'Has contact channel',
            value: channel,
            options: contactChannels,
            onChanged: (v) => setState(() => channel = v),
          ),
          _field(
            minRating,
            'Minimum rating (0–5)',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          _field(
            minReviews,
            'Minimum review count',
            keyboardType: TextInputType.number,
          ),
          const Text(
            'Set filters are combined (AND). Leave a filter empty to '
            'ignore it. Tag and assignee filters already on this '
            'segment are preserved.',
          ),
        ],
      ),
    ),
    onSubmit: () async {
      double? rating;
      if (minRating.text.trim().isNotEmpty) {
        rating = double.tryParse(minRating.text.trim());
        if (rating == null) {
          return const ValidationFailure('Minimum rating must be a number.');
        }
      }
      int? reviews;
      if (minReviews.text.trim().isNotEmpty) {
        reviews = int.tryParse(minReviews.text.trim());
        if (reviews == null) {
          return const ValidationFailure(
            'Minimum review count must be a whole number.',
          );
        }
      }
      String? clean(TextEditingController c) =>
          c.text.trim().isEmpty ? null : c.text.trim();
      final draft = SegmentDraft(
        name: name.text,
        definition: SegmentDefinition(
          search: clean(search),
          category: clean(category),
          city: clean(city),
          countryCode: clean(country),
          status: status,
          segment: segment,
          hasChannel: channel,
          minRating: rating,
          minReviewCount: reviews,
          assignedTo: d.assignedTo,
          tagIds: d.tagIds,
        ),
      );
      final invalid = validateSegmentDraft(draft);
      if (invalid != null) return ValidationFailure(invalid);
      return onSubmit(draft);
    },
  );
}

/// Create/edit sender profile (display identity only).
Future<bool> showSenderProfileForm(
  BuildContext context, {
  SenderProfile? existing,
  required Future<Failure?> Function(SenderProfileDraft draft) onSubmit,
}) {
  final displayName = TextEditingController(text: existing?.displayName ?? '');
  final handle = TextEditingController(text: existing?.handleOrAddress ?? '');
  final profileUrl = TextEditingController(text: existing?.profileUrl ?? '');
  final signature = TextEditingController(text: existing?.signature ?? '');
  var channel = existing?.channel ?? senderChannels.first;
  var isDefault = existing?.isDefault ?? false;
  var isActive = existing?.isActive ?? true;
  return _showForm(
    context,
    title: existing == null ? 'New sender profile' : 'Edit sender profile',
    submitLabel: existing == null ? 'Create profile' : 'Save profile',
    onDispose: () {
      for (final c in [displayName, handle, profileUrl, signature]) {
        c.dispose();
      }
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const NoticeBanner(
            message:
                'Display identity only. This does not connect a '
                'WhatsApp, Instagram or email account and never '
                'stores a password or token.',
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: channel,
              decoration: const InputDecoration(
                labelText: 'Channel *',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final option in senderChannels)
                  DropdownMenuItem(
                    value: option,
                    child: Text(Fmt.humanize(option)),
                  ),
              ],
              onChanged: (v) => setState(() => channel = v ?? channel),
            ),
          ),
          _field(displayName, 'Display name', required: true),
          _field(handle, 'Handle or address', required: true),
          _field(profileUrl, 'Profile URL', hint: 'https://…'),
          _field(signature, 'Signature'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Default for this channel'),
            value: isDefault,
            onChanged: (v) => setState(() => isDefault = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Active'),
            value: isActive,
            onChanged: (v) => setState(() => isActive = v),
          ),
        ],
      ),
    ),
    onSubmit: () async {
      String? clean(TextEditingController c) =>
          c.text.trim().isEmpty ? null : c.text.trim();
      final draft = SenderProfileDraft(
        channel: channel,
        displayName: displayName.text,
        handleOrAddress: handle.text,
        profileUrl: clean(profileUrl),
        signature: clean(signature),
        isDefault: isDefault,
        isActive: isActive,
      );
      final invalid = validateSenderProfileDraft(draft);
      if (invalid != null) return ValidationFailure(invalid);
      return onSubmit(draft);
    },
  );
}

/// Convert a contact submission into a lead. All fields optional;
/// empty means the backend default (company, else sender name).
Future<bool> showConvertForm(
  BuildContext context, {
  required ContactSubmission submission,
  required Future<Failure?> Function(ConvertDraft draft) onSubmit,
}) {
  final business = TextEditingController(
    text: submission.company ?? submission.name,
  );
  final category = TextEditingController();
  final city = TextEditingController();
  return _showForm(
    context,
    title: 'Convert to lead',
    submitLabel: 'Convert',
    onDispose: () {
      for (final c in [business, category, city]) {
        c.dispose();
      }
    },
    builder: () => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Creates a lead from ${submission.name} (${submission.email}) '
          'assigned to you. The original message is kept in the lead '
          'notes. This cannot be undone.',
        ),
        const SizedBox(height: 12),
        _field(business, 'Business name'),
        _field(category, 'Category'),
        _field(city, 'City'),
      ],
    ),
    onSubmit: () {
      String? clean(TextEditingController c) =>
          c.text.trim().isEmpty ? null : c.text.trim();
      return onSubmit(
        ConvertDraft(
          businessName: clean(business),
          category: clean(category),
          city: clean(city),
        ),
      );
    },
  );
}
