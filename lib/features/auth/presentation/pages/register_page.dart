import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';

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
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_mandatoryAccepted) {
      setState(
        () => _error = 'Please accept the Terms, Privacy Policy and '
            'Service Agreement to create an account.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref.read(authControllerProvider.notifier).register(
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
      _error = result.failure?.message;
      final outcome = result.outcome;
      if (outcome != null && outcome.verificationRequired) {
        _success = 'Account created. Verify your email to sign in'
            '${outcome.emailDelivery == 'sent' ? ' — we sent you a verification link.' : '.'}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: LtLogo(height: 44)),
                    const SizedBox(height: 16),
                    Text(
                      'Start with LeadTend',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 20),
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_success != null) ...[
                      Text(_success!),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => context.go('/login'),
                        child: const Text('Go to sign in'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      key: const Key('register-name'),
                      controller: _name,
                      autofillHints: const [AutofillHints.name],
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
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      validator: AuthFormRules.email,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('register-password'),
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(
                        labelText: 'Password (at least 8 characters)',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: AuthFormRules.password,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _workspace,
                      decoration: const InputDecoration(
                        labelText: 'Business / workspace name (optional)',
                        prefixIcon: Icon(Icons.business_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),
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
                    const SizedBox(height: 14),
                    FilledButton(
                      key: const Key('register-submit'),
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Create account'),
                    ),
                    TextButton(
                      onPressed: () => context.go('/login'),
                      child: const Text('Already have an account? Sign in'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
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
