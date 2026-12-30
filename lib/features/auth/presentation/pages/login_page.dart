import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/platform/platform_info.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/google_sign_in_controller.dart';
import 'package:leadtend_app/features/auth/presentation/widgets/auth_widgets.dart';
import 'package:material_ui/material_ui.dart';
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
  bool _submitted = false;
  String? _error;

  /// Second factor pending: password proven, no session yet.
  bool _mfaRequired = false;
  final _mfaCode = TextEditingController();

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    _mfaCode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    ref.read(googleSignInControllerProvider.notifier).reset();
    setState(() {
      _busy = true;
      _error = null;
    });
    final outcome = await ref
        .read(authControllerProvider.notifier)
        .login(_identifier.text, _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _mfaRequired = outcome.mfaRequired;
      _error = outcome.failure == null
          ? null
          : humanizeAuthFailure(outcome.failure!);
    });
    if (outcome.failure == null && !outcome.mfaRequired) {
      TextInput.finishAutofillContext();
    }
    // Router redirect handles navigation on success.
  }

  Future<void> _submitMfa() async {
    final code = _mfaCode.text.trim();
    if (code.isEmpty) {
      setState(
        () =>
            _error = 'Enter the 6-digit authenticator code or a recovery code.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await ref
        .read(authControllerProvider.notifier)
        .completeMfaLogin(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = failure == null ? null : humanizeAuthFailure(failure);
    });
    if (failure == null) {
      TextInput.finishAutofillContext();
    }
    // Router redirect handles navigation on success.
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final providers = ref.watch(authProvidersProvider);
    final signedOut = ref.watch(authControllerProvider);
    final notice = signedOut is AuthSignedOut ? signedOut.message : null;
    final google = ref.watch(googleSignInControllerProvider);
    // Google is only the first factor: an MFA account lands in the
    // same second-factor step as password sign-in.
    final mfaRequired = _mfaRequired || google is GoogleSignInMfaRequired;
    final error =
        _error ?? (google is GoogleSignInFailed ? google.message : null);
    return AuthScaffold(
      title: 'Welcome back',
      subtitle:
          'Sign in to your LeadTend account. Customers see their own '
          'plan, purchases and bookings; team members see the CRM modules '
          'their role allows.',
      children: [
        if (notice != null) ...[
          NoticeBanner(message: notice),
          const SizedBox(height: 14),
        ],
        if (error != null) ...[
          NoticeBanner(message: error, isError: true),
          const SizedBox(height: 14),
        ],
        if (google is GoogleSignInWaiting && !mfaRequired) ...[
          const NoticeBanner(
            message:
                'Finish signing in with Google in your browser. '
                'You will return here automatically.',
          ),
          const SizedBox(height: 14),
        ],
        if (google is GoogleSignInExchanging) ...[
          const NoticeBanner(message: 'Completing Google sign-in…'),
          const SizedBox(height: 14),
        ],
        if (mfaRequired) ...[
          const NoticeBanner(
            message:
                'Two-factor authentication is on for this account. '
                'Enter the code from your authenticator app to '
                'finish signing in.',
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('login-mfa-code'),
            controller: _mfaCode,
            autocorrect: false,
            autofillHints: const [AutofillHints.oneTimeCode],
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Authenticator or recovery code',
              prefixIcon: Icon(Icons.phonelink_lock_outlined),
            ),
            onFieldSubmitted: (_) => _busy ? null : _submitMfa(),
          ),
          const SizedBox(height: 14),
          AuthSubmitButton(
            key: const Key('login-mfa-submit'),
            label: 'Verify and sign in',
            busy: _busy,
            onPressed: _submitMfa,
          ),
          TextButton(
            key: const Key('login-mfa-back'),
            onPressed: _busy
                ? null
                : () {
                    ref.read(googleSignInControllerProvider.notifier).reset();
                    setState(() {
                      _mfaRequired = false;
                      _mfaCode.clear();
                      _error = null;
                    });
                  },
            child: const Text('Back to password sign-in'),
          ),
        ] else ...[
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
                  PasswordField(
                    fieldKey: const Key('login-password'),
                    controller: _password,
                    label: 'Password',
                    onFieldSubmitted: (_) => _submit(),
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
                  AuthSubmitButton(
                    key: const Key('login-submit'),
                    label: 'Sign in',
                    busy: _busy,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        if (!mfaRequired)
          providers.when(
            data: (data) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (data.googleEnabled) ...[
                  const OrDivider(),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    key: const Key('login-google'),
                    onPressed: _busy || google is GoogleSignInExchanging
                        ? null
                        : () => _continueWithGoogle(context),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'G',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Flexible(child: Text('Continue with Google')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    PlatformInfo.isAndroid || PlatformInfo.isIOS
                        ? 'You will finish in your browser and return '
                              'to the app.'
                        : 'Google sign-in completes on the LeadTend '
                              'website on this device.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (data.registrationEnabled)
                  TextButton(
                    onPressed: () => context.push('/register'),
                    child: const Text('New to LeadTend? Create an account'),
                  ),
                TextButton(
                  onPressed: () => context.push('/accept-invitation'),
                  child: const Text('Have a workspace invitation?'),
                ),
              ],
            ),
            loading: () => const Padding(
              padding: EdgeInsets.all(8),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => Text(
              'Could not reach LeadTend to check sign-in options. '
              'Email sign-in above still works when you are online.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 10),
        const Divider(),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            TextButton.icon(
              onPressed: () => context.push('/services'),
              icon: const Icon(Icons.storefront_outlined, size: 19),
              label: const Text('Browse services & pricing'),
            ),
            TextButton.icon(
              onPressed: () => context.push('/book'),
              icon: const Icon(Icons.event_outlined, size: 19),
              label: const Text('Book a meeting'),
            ),
            TextButton.icon(
              onPressed: () => context.push('/welcome'),
              icon: const Icon(Icons.info_outline, size: 19),
              label: const Text('About LeadTend'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _continueWithGoogle(BuildContext context) async {
    if (!PlatformInfo.isAndroid && !PlatformInfo.isIOS) {
      // Honest fallback: the deep-link completion is Android/iOS
      // only today. Never start a flow that cannot return here.
      await _googleWebsiteFallback(context);
      return;
    }
    setState(() => _error = null);
    await ref.read(googleSignInControllerProvider.notifier).start();
  }

  Future<void> _googleWebsiteFallback(BuildContext context) async {
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Google sign-in'),
        content: Text(
          PlatformInfo.isWindows
              ? 'Native Google sign-in is not available on Windows '
                    'yet, so it cannot return to this app. You can '
                    'sign in here with email and password, or open '
                    'the LeadTend website to use Google.'
              : 'Native Google sign-in is not available on this '
                    'device yet, so it cannot return to this app. '
                    'You can sign in here with email and password, '
                    'or open the LeadTend website to use Google.',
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

/// Shared validators re-exported for the register page.
abstract final class AuthFormRules {
  static String? email(String? value) =>
      CredentialRules.emailError(value ?? '');
  static String? password(String? value) =>
      CredentialRules.passwordError(value ?? '');
  static String? name(String? value) => CredentialRules.nameError(value ?? '');
}
