// Business directory profile dialog: partial update of the B2B
// directory listing for one registered business.
//
// Why: `PUT /api/v1/customer/businesses/{id}/directory`
// (`customer.b2b.manage` + business owner/admin server-side, no
// step-up) is the only way to set headline/capabilities/service
// areas/minimum order/lead time and public visibility. The
// backend exposes no GET for the own profile, so this form
// honestly starts empty and sends only the fields the user
// sets; blank means "leave unchanged" and nothing here claims
// to show the current stored values. The server response is
// shown verbatim, including `business_status`: a public listing
// exists only when `is_public` is true AND the business status
// is `verified`.
//
// Depends on: ContentBusinessRepository.updateDirectoryProfile
// via contentBusinessRepositoryProvider; the caller gates the
// entry point on the exact `customer.b2b.manage` key.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:material_ui/material_ui.dart';

class BusinessDirectoryProfileDialog extends ConsumerStatefulWidget {
  const BusinessDirectoryProfileDialog({required this.business, super.key});
  final JsonMap business;

  @override
  ConsumerState<BusinessDirectoryProfileDialog> createState() =>
      _BusinessDirectoryProfileDialogState();
}

class _BusinessDirectoryProfileDialogState
    extends ConsumerState<BusinessDirectoryProfileDialog> {
  final _headline = TextEditingController();
  final _capabilities = TextEditingController();
  final _serviceAreas = TextEditingController();
  final _minOrderMinor = TextEditingController();
  final _currency = TextEditingController();
  final _leadTimeDays = TextEditingController();

  /// null = leave visibility unchanged.
  bool? _isPublic;
  bool _saving = false;
  String? _error;
  JsonMap? _saved;

  @override
  void dispose() {
    for (final controller in [
      _headline,
      _capabilities,
      _serviceAreas,
      _minOrderMinor,
      _currency,
      _leadTimeDays,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String>? _tags(TextEditingController controller, String field) {
    final raw = controller.text.trim();
    if (raw.isEmpty) return null;
    final values = <String>[];
    for (final part in raw.split(',')) {
      final value = part.trim();
      if (value.isEmpty) continue;
      if (value.length > 80) {
        throw FormatException('$field entries must be at most 80 characters.');
      }
      if (!values.contains(value)) values.add(value);
    }
    if (values.length > 30) {
      throw FormatException('$field allows at most 30 entries.');
    }
    return values.isEmpty ? null : values;
  }

  int? _integer(
    TextEditingController controller,
    String field, {
    required int min,
    required int max,
  }) {
    final raw = controller.text.trim();
    if (raw.isEmpty) return null;
    final value = int.tryParse(raw);
    if (value == null || value < min || value > max) {
      throw FormatException('$field must be a whole number $min..$max.');
    }
    return value;
  }

  JsonMap _payload() {
    final headline = _headline.text.trim();
    if (headline.length > 200) {
      throw const FormatException('Headline must be at most 200 characters.');
    }
    final currency = _currency.text.trim().toUpperCase();
    if (currency.isNotEmpty && !RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      throw const FormatException(
        'Currency must be a 3-letter code such as USD.',
      );
    }
    return <String, Object?>{
      'is_public': ?_isPublic,
      if (headline.isNotEmpty) 'headline': headline,
      'capabilities': ?_tags(_capabilities, 'Capabilities'),
      'service_areas': ?_tags(_serviceAreas, 'Service areas'),
      'min_order_minor': ?_integer(
        _minOrderMinor,
        'Minimum order (minor units)',
        min: 0,
        max: 1 << 62,
      ),
      if (currency.isNotEmpty) 'currency': currency,
      'lead_time_days': ?_integer(
        _leadTimeDays,
        'Lead time (days)',
        min: 0,
        max: 3650,
      ),
    };
  }

  Future<void> _save() async {
    final id = widget.business.str('id');
    if (id == null) return;
    final JsonMap payload;
    try {
      payload = _payload();
    } on FormatException catch (error) {
      setState(() => _error = error.message);
      return;
    }
    if (payload.isEmpty) {
      setState(
        () =>
            _error = 'Set at least one field; blank fields are left unchanged.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .updateDirectoryProfile(id, payload);
    if (!mounted) return;
    result.fold(
      (body) => setState(() {
        _saving = false;
        _saved = body;
      }),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    TextInputType? keyboardType,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label, hintText: hint),
    ),
  );

  Widget _savedSummary(JsonMap saved) {
    final isPublic = saved.boolean('is_public') ?? false;
    final status = saved.str('business_status') ?? 'unknown';
    final listed = isPublic && status == 'verified';
    String tags(String key) {
      final values = saved.stringList(key);
      return values.isEmpty ? '—' : values.join(', ');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          listed
              ? 'Publicly listed in the B2B directory.'
              : 'Not publicly listed: listing needs a verified '
                    'business with public visibility.',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text('Public: $isPublic'),
        Text('Business status: $status'),
        Text('Headline: ${saved.str('headline') ?? '—'}'),
        Text('Capabilities: ${tags('capabilities')}'),
        Text('Service areas: ${tags('service_areas')}'),
        Text(
          'Minimum order (minor units): '
          '${saved.integer('min_order_minor') ?? '—'} '
          '${saved.str('currency') ?? ''}',
        ),
        Text('Lead time (days): ${saved.integer('lead_time_days') ?? '—'}'),
        if (saved.str('updated_at') != null)
          Text('Updated: ${saved.str('updated_at')}'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return AlertDialog(
      title: const Text('Directory profile'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Update the B2B directory profile for '
                '${widget.business.str('name') ?? 'this business'}. '
                'The current profile cannot be loaded here, so this '
                'form starts empty: only fields you set are sent, '
                'and blank fields keep their stored values. A '
                'public listing also needs a verified business.',
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<bool?>(
                isExpanded: true,
                initialValue: _isPublic,
                decoration: const InputDecoration(
                  labelText: 'Directory visibility',
                ),
                items: const [
                  DropdownMenuItem<bool?>(child: Text('Leave unchanged')),
                  DropdownMenuItem<bool?>(value: true, child: Text('Public')),
                  DropdownMenuItem<bool?>(value: false, child: Text('Private')),
                ],
                onChanged: (value) => setState(() => _isPublic = value),
              ),
              const SizedBox(height: 12),
              _field(_headline, 'Headline (max 200 characters)'),
              _field(_capabilities, 'Capabilities (comma-separated, max 30)'),
              _field(_serviceAreas, 'Service areas (comma-separated, max 30)'),
              _field(
                _minOrderMinor,
                'Minimum order (minor units, e.g. cents)',
                keyboardType: TextInputType.number,
              ),
              _field(_currency, 'Currency (3-letter code)'),
              _field(
                _leadTimeDays,
                'Lead time (days, 0-3650)',
                keyboardType: TextInputType.number,
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (saved != null) ...[
                const SizedBox(height: 12),
                _savedSummary(saved),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save directory profile'),
        ),
      ],
    );
  }
}
