import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:leadtend_app/features/auth/presentation/widgets/auth_widgets.dart';
import 'package:material_ui/material_ui.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _workspace = TextEditingController();
  bool _acceptTerms = false;
  bool _acceptPrivacy = false;
  bool _acceptLicense = false;
  bool _acceptMarketing = false;
  bool _busy = false;
  bool _submitted = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _workspace.dispose();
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
            'Service Agreement to create an account.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(authControllerProvider.notifier)
        .register(
          email: _email.text,
          password: _password.text,
          displayName: _name.text,
          workspaceName: _workspace.text,
          acceptTerms: _acceptTerms,
          acceptPrivacy: _acceptPrivacy,
          acceptLicense: _acceptLicense,
          acceptMarketing: _acceptMarketing,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.failure == null
          ? null
          : humanizeAuthFailure(result.failure!);
      final outcome = result.outcome;
      if (outcome != null && outcome.verificationRequired) {
        _success =
            'Account created. Verify your email to sign in'
            '${outcome.emailDelivery == 'sent' ? ' — we sent you a verification link.' : '.'}';
      }
    });
    if (result.failure == null) {
      TextInput.finishAutofillContext();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      appBarTitle: 'Create account',
      title: 'Start with LeadTend',
      subtitle:
          'One account for your business: services, purchases, '
          'bookings and billing in one place.',
      children: [
        if (_error != null) ...[
          NoticeBanner(message: _error!, isError: true),
          const SizedBox(height: 14),
        ],
        if (_success != null) ...[
          NoticeBanner(message: _success!, isSuccess: true),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => context.go('/login'),
            child: const Text('Go to sign in'),
          ),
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
                  key: const Key('register-name'),
                  controller: _name,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: AuthFormRules.name,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('register-email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: AuthFormRules.email,
                ),
                const SizedBox(height: 14),
                PasswordField(
                  fieldKey: const Key('register-password'),
                  controller: _password,
                  label: 'Password',
                  autofillHint: AutofillHints.newPassword,
                  textInputAction: TextInputAction.next,
                  showStrength: true,
                  validator: AuthFormRules.password,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _workspace,
                  autofillHints: const [AutofillHints.organizationName],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Business / workspace name (optional)',
                    prefixIcon: Icon(Icons.business_outlined),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _ConsentTile(
          value: _acceptTerms,
          onChanged: (v) => setState(() => _acceptTerms = v),
          label: 'I accept the Terms of Service',
          legalKey: 'terms',
        ),
        _ConsentTile(
          value: _acceptPrivacy,
          onChanged: (v) => setState(() => _acceptPrivacy = v),
          label: 'I accept the Privacy Policy',
          legalKey: 'privacy',
        ),
        _ConsentTile(
          value: _acceptLicense,
          onChanged: (v) => setState(() => _acceptLicense = v),
          label: 'I accept the Service Agreement and License Terms',
          legalKey: 'license',
        ),
        _ConsentTile(
          value: _acceptMarketing,
          onChanged: (v) => setState(() => _acceptMarketing = v),
          label: 'Email me product updates (optional)',
        ),
        const SizedBox(height: 16),
        AuthSubmitButton(
          key: const Key('register-submit'),
          label: 'Create account',
          busy: _busy,
          onPressed: _submit,
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => context.go('/login'),
          child: const Text('Already have an account? Sign in'),
        ),
      ],
    );
  }
}

class _ConsentTile extends StatelessWidget {
  const _ConsentTile({
    required this.value,
    required this.onChanged,
    required this.label,
    this.legalKey,
  });
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? legalKey;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: value,
      onChanged: (v) => onChanged(v ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      secondary: legalKey == null
          ? null
          : IconButton(
              tooltip: 'Read document',
              icon: const Icon(Icons.open_in_new, size: 18),
              onPressed: () => context.push('/legal/$legalKey'),
            ),
    );
  }
}
