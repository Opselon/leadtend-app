import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Honest degradation for workspace sections whose backend endpoint
/// is not deployed yet (404), not permitted (403), or unreachable.
/// The section stays discoverable; nothing is faked.
class WorkspaceUnavailable extends StatelessWidget {
  const WorkspaceUnavailable({
    super.key,
    required this.section,
    required this.failure,
    this.onRetry,
  });
  final String section;
  final Failure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final notYet = failure is NotFoundFailure;
    final forbidden = failure is ForbiddenFailure;
    return EmptyState(
      icon: forbidden
          ? Icons.lock_outline
          : notYet
          ? Icons.hourglass_empty_outlined
          : Icons.cloud_off_outlined,
      title: forbidden
          ? 'No access to $section'
          : notYet
          ? '$section not available yet'
          : 'Could not load $section',
      message: forbidden
          ? 'Your account does not include access to this section yet. '
                'Contact LeadTend support if you need it.'
          : notYet
          ? 'This section is rolling out on the LeadTend server. '
                'Your data will appear here as soon as it is live — '
                'nothing is lost.'
          : failure.message,
      action: onRetry == null
          ? null
          : FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
    );
  }
}

Failure asFailure(Object error, String fallback) =>
    error is Failure ? error : UnknownFailure(fallback);

/// Labeled text field for workspace forms (48dp+ touch target via
/// theme input sizing; 12dp gaps are the caller's layout).
class WorkspaceField extends StatelessWidget {
  const WorkspaceField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.validator,
    this.prefixIcon,
  });
  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;
  final IconData? prefixIcon;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
      ),
    );
  }
}

String? requiredField(String? value, String label) =>
    (value == null || value.trim().isEmpty) ? '$label is required' : null;

String? moneyField(String? value, {bool required = true}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return required ? 'Amount is required' : null;
  return parseMoneyToMinor(text) == null
      ? 'Enter an amount like 1250.75'
      : null;
}

String? intField(String? value, {bool required = true, int min = 0}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return required ? 'This field is required' : null;
  final parsed = int.tryParse(text);
  if (parsed == null) return 'Enter a whole number';
  if (parsed < min) return 'Must be at least $min';
  return null;
}

String? currencyField(String? value) {
  final text = value?.trim() ?? '';
  if (!RegExp(r'^[A-Za-z]{3}$').hasMatch(text)) {
    return 'Use a 3-letter currency code, e.g. USD';
  }
  return null;
}

/// Date picker row used by entry/campaign forms.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.clearable = false,
  });
  final String label;

  /// `yyyy-mm-dd` or null.
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () async {
              final initial = DateTime.tryParse(value ?? '') ?? DateTime.now();
              final picked = await showAccessibleDatePicker(
                context: context,
                initialDate: initial,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) onChanged(wireDate(picked));
            },
            icon: const Icon(Icons.event_outlined),
            label: Text(value == null ? label : '$label: $value'),
          ),
        ),
        if (clearable && value != null) ...[
          const SizedBox(width: 12),
          IconButton(
            tooltip: 'Clear $label',
            onPressed: () => onChanged(null),
            icon: const Icon(Icons.close),
          ),
        ],
      ],
    );
  }
}

/// Opens a customer-entered link. Bare handles/domains get https://;
/// anything unparseable is ignored instead of crashing.
Future<void> openBusinessLink(String raw) async {
  var value = raw.trim();
  if (value.isEmpty) return;
  if (!value.contains('://')) value = 'https://$value';
  final uri = Uri.tryParse(value);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

IconData socialIcon(String platform) => switch (platform) {
  'instagram' => Icons.camera_alt_outlined,
  'facebook' => Icons.thumb_up_alt_outlined,
  'x' => Icons.alternate_email_outlined,
  'linkedin' => Icons.work_outline,
  'youtube' => Icons.play_circle_outline,
  'tiktok' => Icons.music_note_outlined,
  'telegram' => Icons.send_outlined,
  'whatsapp' => Icons.chat_outlined,
  _ => Icons.link_outlined,
};

String socialLabel(String platform) => switch (platform) {
  'x' => 'X',
  'linkedin' => 'LinkedIn',
  'youtube' => 'YouTube',
  'tiktok' => 'TikTok',
  'whatsapp' => 'WhatsApp',
  _ =>
    platform.isEmpty
        ? platform
        : '${platform[0].toUpperCase()}${platform.substring(1)}',
};

/// Completion ring (business/profile) with the server percentage.
class CompletionRing extends StatelessWidget {
  const CompletionRing({super.key, required this.percent, this.size = 84});
  final int? percent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = percent == null ? null : (percent! / 100).clamp(0.0, 1.0);
    return Semantics(
      label: percent == null
          ? 'Completion unknown'
          : 'Profile $percent percent complete',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: value,
              strokeWidth: 8,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
            Center(
              child: Text(
                percent == null ? '—' : '$percent%',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
