import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:url_launcher/url_launcher.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await ref
        .read(authControllerProvider.notifier)
        .login(_identifier.text, _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = failure?.message;
    });
    // Router redirect handles navigation on success.
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final providers = ref.watch(authProvidersProvider);
    final signedOut = ref.watch(authControllerProvider);
    final notice = signedOut is AuthSignedOut ? signedOut.message : null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: LtLogo(height: 52)),
                    const SizedBox(height: 20),
                    Text(
                      'Welcome back',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sign in to your LeadTend account. Customers see their '
                      'own plan, purchases and bookings; team members see '
                      'the CRM modules their role allows.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (notice != null) ...[
                      _NoticeBanner(message: notice),
                      const SizedBox(height: 14),
                    ],
                    if (_error != null) ...[
                      _NoticeBanner(message: _error!, isError: true),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      key: const Key('login-identifier'),
                      controller: _identifier,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [
                        AutofillHints.username,
                        AutofillHints.email,
                      ],
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Email or username',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty)
                              ? 'Enter your email or username.'
                              : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('login-password'),
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'Show password' : 'Hide password',
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) => (value == null || value.isEmpty)
                          ? 'Enter your password.'
                          : null,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => context.push('/forgot-password'),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                    FilledButton(
                      key: const Key('login-submit'),
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Sign in'),
                    ),
                    const SizedBox(height: 14),
                    providers.when(
                      data: (data) => Column(
                        children: [
                          if (data.googleEnabled)
                            OutlinedButton.icon(
                              onPressed: () => _googleNotice(context),
                              icon: const Icon(Icons.g_mobiledata, size: 26),
                              label: const Text('Continue with Google'),
                            ),
                          if (data.registrationEnabled)
                            TextButton(
                              onPressed: () => context.push('/register'),
                              child: const Text(
                                'New to LeadTend? Create an account',
                              ),
                            ),
                        ],
                      ),
                      loading: () => const Padding(
                        padding: EdgeInsets.all(8),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (_, __) => Text(
                        'Could not reach LeadTend to check sign-in options. '
                        'Email sign-in above still works when you are online.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextButton.icon(
                      onPressed: () => context.push('/services'),
                      icon: const Icon(Icons.storefront_outlined),
                      label: const Text('Browse services & pricing'),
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

  Future<void> _googleNotice(BuildContext context) async {
    // Honest state: the current Google flow sets the session cookie in a
    // browser, so it cannot hand a session to the native app yet. Tracked
    // as a backend deep-link auth issue; never fake a Google sign-in.
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Google sign-in'),
        content: const Text(
          'Google sign-in currently completes on the LeadTend website. '
          'Native Google sign-in for this app needs a backend deep-link '
          'exchange that is tracked as an open issue. You can sign in here '
          'with email and password, or open the website to use Google.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay here'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Open website'),
          ),
        ],
      ),
    );
    if (open == true) {
      await launchUrl(
        Uri.parse('${AppConfig.apiBaseUrl}/login'),
        mode: LaunchMode.externalApplication,
      );
    }
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({required this.message, this.isError = false});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isError ? scheme.error : scheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

/// Shared validators re-exported for the register page.
abstract final class AuthFormRules {
  static String? email(String? value) =>
      CredentialRules.emailError(value ?? '');
  static String? password(String? value) =>
      CredentialRules.passwordError(value ?? '');
  static String? name(String? value) => CredentialRules.nameError(value ?? '');
}
