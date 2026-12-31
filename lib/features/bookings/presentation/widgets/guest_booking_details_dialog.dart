// Guest booking details form (booking request + waitlist join).
//
// Why: the public booking page now completes the guest flow
// in-app — hold a slot, then convert it with visitor details,
// or join the waitlist — instead of dead-ending at sign-in.
// Both server operations take the same visitor fields with
// explicit privacy consent, so one form serves both; the caller
// owns the actual request and returns the server refusal
// verbatim, which stays in this dialog (never a fake success).
//
// Depends on: GuestBookingDetails (bookings domain entity) and
// Material only. No fetch happens here; the honeypot field is
// never rendered or sent.
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the visitor-details form. [onSubmit] performs the real
/// request and returns null on success or the server's refusal
/// message verbatim. Resolves true only after the server
/// confirmed the request/waitlist entry.
Future<bool> showGuestBookingDetailsDialog(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String submitLabel,
  required Future<String?> Function(GuestBookingDetails details) onSubmit,
}) async {
  final name = TextEditingController();
  final email = TextEditingController();
  final company = TextEditingController();
  final service = TextEditingController();
  final message = TextEditingController();
  var consent = false;
  var saving = false;
  String? formError;

  String? optional(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(subtitle),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('guest-booking-name'),
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Your name'),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('guest-booking-email'),
                  controller: email,
                  decoration: const InputDecoration(labelText: 'Email'),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('guest-booking-company'),
                  controller: company,
                  decoration: const InputDecoration(
                    labelText: 'Company (optional)',
                  ),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('guest-booking-service'),
                  controller: service,
                  decoration: const InputDecoration(
                    labelText: 'What do you need? (optional)',
                  ),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('guest-booking-message'),
                  controller: message,
                  decoration: const InputDecoration(
                    labelText: 'Message (optional)',
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  key: const Key('guest-booking-consent'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: consent,
                  onChanged: saving
                      ? null
                      : (value) =>
                            setDialogState(() => consent = value ?? false),
                  title: const Text(
                    'I agree that LeadTend may use these details to '
                    'arrange this meeting and email me about it.',
                  ),
                ),
                if (formError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    formError!,
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving
                ? null
                : () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('guest-booking-submit'),
            onPressed: saving
                ? null
                : () async {
                    if (name.text.trim().isEmpty || email.text.trim().isEmpty) {
                      setDialogState(
                        () => formError = 'Name and email are required.',
                      );
                      return;
                    }
                    if (!consent) {
                      setDialogState(
                        () => formError =
                            'Please confirm consent so we can '
                            'contact you about this booking.',
                      );
                      return;
                    }
                    setDialogState(() {
                      saving = true;
                      formError = null;
                    });
                    final refusal = await onSubmit(
                      GuestBookingDetails(
                        name: name.text.trim(),
                        email: email.text.trim(),
                        consent: consent,
                        company: optional(company),
                        service: optional(service),
                        message: optional(message),
                      ),
                    );
                    if (!dialogContext.mounted) return;
                    if (refusal != null) {
                      setDialogState(() {
                        saving = false;
                        formError = refusal;
                      });
                      return;
                    }
                    Navigator.pop(dialogContext, true);
                  },
            child: Text(saving ? 'Sending…' : submitLabel),
          ),
        ],
      ),
    ),
  );
  return saved ?? false;
}
