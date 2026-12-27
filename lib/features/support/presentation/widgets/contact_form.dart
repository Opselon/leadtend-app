import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:material_ui/material_ui.dart';

/// Public contact form backed by `POST /api/v1/public/contact`.
/// Validation mirrors the backend contract (name 2–120, valid email,
/// message 10–4000, explicit consent required); the server's verdict
/// and error envelope are surfaced verbatim. No honeypot is sent.
class ContactForm extends ConsumerStatefulWidget {
  const ContactForm({super.key});

  @override
  ConsumerState<ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends ConsumerState<ContactForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _company = TextEditingController();
  final _service = TextEditingController();
  final _message = TextEditingController();
  bool _consent = false;
  bool _busy = false;
  bool _submitted = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _company.dispose();
    _service.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _success = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_consent) {
      setState(
        () => _error = 'Please consent to being contacted about this message.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(supportRepositoryProvider)
        .submitContact(
          ContactMessage(
            name: _name.text,
            email: _email.text,
            message: _message.text,
            consent: _consent,
            company: _company.text,
            serviceInterest: _service.text,
          ),
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      result.fold((receipt) {
        _success =
            'Message received. LeadTend will reply to ${_email.text.trim()}.';
        _message.clear();
        _consent = false;
        _submitted = false;
      }, (failure) => _error = failure.message);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Send us a message',
      subtitle: 'Replies go to the email address you provide',
      child: Form(
        key: _formKey,
        autovalidateMode: _submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 14),
            ],
            if (_success != null) ...[
              NoticeBanner(message: _success!, isSuccess: true),
              const SizedBox(height: 14),
            ],
            TextFormField(
              key: const Key('contact-name'),
              controller: _name,
              autofillHints: const [AutofillHints.name],
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Your name',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.length < 2 || text.length > 120) {
                  return 'Enter your name (2–120 characters).';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('contact-email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                    .hasMatch(text);
                return valid ? null : 'Enter a valid email address.';
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('contact-company'),
              controller: _company,
              autofillHints: const [AutofillHints.organizationName],
              decoration: const InputDecoration(
                labelText: 'Company (optional)',
                prefixIcon: Icon(Icons.business_outlined),
              ),
              validator: (value) => (value?.trim().length ?? 0) > 160
                  ? 'Company must be at most 160 characters.'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('contact-service'),
              controller: _service,
              decoration: const InputDecoration(
                labelText: 'Service you are interested in (optional)',
                prefixIcon: Icon(Icons.design_services_outlined),
              ),
              validator: (value) => (value?.trim().length ?? 0) > 120
                  ? 'Service must be at most 120 characters.'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('contact-message'),
              controller: _message,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Message',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.message_outlined),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.length < 10 || text.length > 4000) {
                  return 'Write a message of 10–4000 characters.';
                }
                return null;
              },
            ),
            CheckboxListTile(
              key: const Key('contact-consent'),
              value: _consent,
              onChanged: (v) => setState(() => _consent = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'I consent to LeadTend contacting me about this message',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const Key('contact-submit'),
              onPressed: _busy ? null : _submit,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(_busy ? 'Sending…' : 'Send message'),
            ),
          ],
        ),
      ),
    );
  }
}
