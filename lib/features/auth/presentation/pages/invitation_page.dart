import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/widgets/auth_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Accept a workspace invitation (`POST /api/v1/auth/invitations/accept`).
///
/// The token comes from the invitation link (`?token=…`) or is pasted.
/// Backend semantics, surfaced honestly: signed in with the invited
/// email → name/password are ignored; existing account signed out →
/// the password proves ownership; new email → name + password create
/// the account. Mandatory legal acceptance is granular and unchecked;
/// marketing consent is separate and unchecked.
class AcceptInvitationPage extends ConsumerStatefulWidget {
  const AcceptInvitationPage({super.key, this.initialToken});
  final String? initialToken;

  @override
  ConsumerState<AcceptInvitationPage> createState() =>
      _AcceptInvitationPageState();
}

class _AcceptInvitationPageState extends ConsumerState<AcceptInvitationPage> {
  final _formKey = GlobalKey<FormState>();
  late final _token = TextEditingController(text: widget.initialToken ?? '');
  final _name = TextEditingController();
  final _password = TextEditingController();
  bool _acceptTerms = false;
  bool _acceptPrivacy = false;
  bool _acceptLicense = false;
  bool _acceptMarketing = false;
  bool _busy = false;
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _token.dispose();
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _mandatoryAccepted =>
      _acceptTerms && _acceptPrivacy && _acceptLicense;

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_mandatoryAccepted) {
      setState(
        () => _error =
            'Please accept the Terms, Privacy Policy and '
            'Service Agreement to join the workspace.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await ref
        .read(authControllerProvider.notifier)
        .acceptInvitation(
          token: _token.text,
          displayName: _name.text,
          password: _password.text,
          acceptTerms: _acceptTerms,
          acceptPrivacy: _acceptPrivacy,
          acceptLicense: _acceptLicense,
          acceptMarketing: _acceptMarketing,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = failure == null ? null : humanizeAuthFailure(failure);
    });
    if (failure == null) {
      TextInput.finishAutofillContext();
      showSnack(context, 'Invitation accepted. Welcome to the workspace.');
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    return AuthScaffold(
      appBarTitle: 'Accept invitation',
      title: 'Join the workspace',
      subtitle: session == null
          ? 'Paste the invitation token from your email. If the invited '
                'email is new to LeadTend, your name and password create '
                'the account; if it already has one, the password proves '
                'it is yours.'
          : 'You are signed in as ${session.user.email}. The invitation '
                'must be for this email; name and password are not needed.',
      children: [
        if (_error != null) ...[
          NoticeBanner(message: _error!, isError: true),
          const SizedBox(height: 14),
        ],
        Form(
          key: _formKey,
          autovalidateMode: _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('invitation-token'),
                  controller: _token,
                  decoration: const InputDecoration(
                    labelText: 'Invitation token',
                    prefixIcon: Icon(Icons.vpn_key_outlined),
                  ),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Paste the invitation token from your email.'
                      : null,
                ),
                if (session == null) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('invitation-name'),
                    controller: _name,
                    autofillHints: const [AutofillHints.name],
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Full name (new accounts)',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PasswordField(
                    fieldKey: const Key('invitation-password'),
                    controller: _password,
                    label: 'Password',
                    autofillHint: AutofillHints.newPassword,
                    helperText:
                        'New account: choose a password. Existing '
                        'account: enter your current password.',
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ConsentTile(
          value: _acceptTerms,
          onChanged: (v) => setState(() => _acceptTerms = v),
          label: 'I accept the Terms of Service',
          legalKey: 'terms',
        ),
        ConsentTile(
          value: _acceptPrivacy,
          onChanged: (v) => setState(() => _acceptPrivacy = v),
          label: 'I accept the Privacy Policy',
          legalKey: 'privacy',
        ),
        ConsentTile(
          value: _acceptLicense,
          onChanged: (v) => setState(() => _acceptLicense = v),
          label: 'I accept the Service Agreement and License Terms',
          legalKey: 'license',
        ),
        ConsentTile(
          value: _acceptMarketing,
          onChanged: (v) => setState(() => _acceptMarketing = v),
          label: 'Email me product updates (optional)',
        ),
        const SizedBox(height: 16),
        AuthSubmitButton(
          key: const Key('invitation-submit'),
          label: 'Accept invitation',
          busy: _busy,
          onPressed: _submit,
        ),
        if (session == null) ...[
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => context.go('/login'),
            child: const Text('Already a member? Sign in'),
          ),
        ],
      ],
    );
  }
}
