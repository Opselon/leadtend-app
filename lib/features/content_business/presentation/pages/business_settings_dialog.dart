// Business settings editor (timezone, currency, notifications).
//
// Reason: `PUT /api/v1/customer/businesses/{id}/settings` had a
// repository method with no caller, so owners could not change
// a business's timezone, currency or email-notification setting
// from the app. Dependencies: backend settings endpoint
// (`customer.businesses.manage` plus owner/admin membership of
// that business, enforced server-side; only the allowlisted
// keys timezone/currency/email_notifications are sent, unknown
// keys are rejected by the server and refusals show verbatim).
// Current values come from the business record's `settings`
// object; absent values stay honestly unset, never invented.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the settings editor for [business]; returns true only
/// after the server confirmed the update.
Future<bool> showBusinessSettingsDialog(
  BuildContext context,
  JsonMap business,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _BusinessSettingsDialog(business: business),
  );
  return saved ?? false;
}

class _BusinessSettingsDialog extends ConsumerStatefulWidget {
  const _BusinessSettingsDialog({required this.business});
  final JsonMap business;

  @override
  ConsumerState<_BusinessSettingsDialog> createState() =>
      _BusinessSettingsDialogState();
}

class _BusinessSettingsDialogState
    extends ConsumerState<_BusinessSettingsDialog> {
  late final TextEditingController _timezone;
  late final TextEditingController _currency;
  bool? _emailNotifications;
  bool _busy = false;
  String? _error;

  JsonMap get _settings {
    final raw = widget.business['settings'];
    return raw is Map ? asJsonMap(raw) : const {};
  }

  @override
  void initState() {
    super.initState();
    _timezone = TextEditingController(text: _settings.str('timezone') ?? '');
    _currency = TextEditingController(text: _settings.str('currency') ?? '');
    final flag = _settings['email_notifications'];
    _emailNotifications = flag is bool ? flag : null;
  }

  @override
  void dispose() {
    _timezone.dispose();
    _currency.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final id = widget.business.str('id');
    if (id == null) return;
    final currency = _currency.text.trim().toUpperCase();
    if (currency.isNotEmpty &&
        (currency.length != 3 ||
            !currency.codeUnits.every((c) => c >= 65 && c <= 90))) {
      setState(() => _error = 'Currency must be a 3-letter ISO code.');
      return;
    }
    final settings = <String, Object?>{
      if (_timezone.text.trim().isNotEmpty) 'timezone': _timezone.text.trim(),
      if (currency.isNotEmpty) 'currency': currency,
      if (_emailNotifications != null)
        'email_notifications': _emailNotifications,
    };
    if (settings.isEmpty) {
      setState(() => _error = 'Nothing to save yet.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .updateBusinessSettings(id, {'settings': settings});
    if (!mounted) return;
    result.fold((_) => Navigator.of(context).pop(true), (failure) {
      setState(() {
        _busy = false;
        _error = failure.message;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.business.str('name') ?? 'Business'} settings'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('business-settings-timezone'),
                controller: _timezone,
                decoration: const InputDecoration(
                  labelText: 'Timezone',
                  hintText: 'e.g. Europe/Berlin',
                  helperText: 'IANA timezone name used for this business.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('business-settings-currency'),
                controller: _currency,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Currency',
                  hintText: 'e.g. EUR',
                  helperText: '3-letter ISO currency code.',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const Key('business-settings-email-notifications'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Email notifications'),
                subtitle: Text(
                  _emailNotifications == null
                      ? 'Not set yet — toggle to choose.'
                      : 'Business updates by email.',
                ),
                value: _emailNotifications ?? false,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _emailNotifications = value),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                NoticeBanner(message: _error!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('business-settings-save'),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Save settings'),
        ),
      ],
    );
  }
}
