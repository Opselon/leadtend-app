import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';

/// Forgot-password, reset-with-token and email-verify flows. Tokens arrive
/// by email; the app also accepts pasting the token from the mailed link.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _email = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (AuthFormRules.email(_email.text) != null) {
      setState(() => _message = 'Enter a valid email address.');
      return;
    }
    setState(() => _busy = true);
    await ref.read(authRepositoryProvider).requestPasswordReset(_email.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      // Generic acknowledgement by design (does not reveal account existence).
      _message = 'If an account exists for that email, a password reset '
          'link is on its way.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      body: _CenteredForm(
        children: [
          const Text(
            'Enter your account email and we will send a reset link.',
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('forgot-email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.mail_outline),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: const Text('Send reset link'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 14),
            Text(_message!),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.push('/reset-password'),
            child: const Text('I have a reset token'),
          ),
          TextButton(
            onPressed: () => context.push('/verify-email'),
            child: const Text('Verify my email with a token'),
          ),
        ],
      ),
    );
  }
}

class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key, this.initialToken});
  final String? initialToken;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  late final _token = TextEditingController(text: widget.initialToken ?? '');
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _done = false;

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final passwordError = AuthFormRules.password(_password.text);
    if (_token.text.trim().isEmpty || passwordError != null) {
      setState(
        () => _message = passwordError ?? 'Paste the token from your email.',
      );
      return;
    }
    setState(() => _busy = true);
    final result = await ref
        .read(authRepositoryProvider)
        .resetPassword(_token.text, _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = result.isOk;
      _message = result.fold(
        (_) => 'Password updated. Sign in with your new password.',
        (failure) => failure.message,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set new password')),
      body: _CenteredForm(
        children: [
          TextField(
            controller: _token,
            decoration: const InputDecoration(
              labelText: 'Reset token from email',
              prefixIcon: Icon(Icons.key_outlined),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(
              labelText: 'New password (at least 8 characters)',
              prefixIcon: Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: const Text('Update password'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 14),
            Text(_message!),
          ],
          if (_done)
            TextButton(
              onPressed: () => context.go('/login'),
              child: const Text('Go to sign in'),
            ),
        ],
      ),
    );
  }
}

class VerifyEmailPage extends ConsumerStatefulWidget {
  const VerifyEmailPage({super.key, this.initialToken});
  final String? initialToken;

  @override
  ConsumerState<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends ConsumerState<VerifyEmailPage> {
  late final _token = TextEditingController(text: widget.initialToken ?? '');
  final _email = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _token.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_token.text.trim().isEmpty) {
      setState(() => _message = 'Paste the token from your email.');
      return;
    }
    setState(() => _busy = true);
    final result =
        await ref.read(authRepositoryProvider).verifyEmail(_token.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = result.fold(
        (_) => 'Email verified. You can sign in now.',
        (failure) => failure.message,
      );
    });
  }

  Future<void> _resend() async {
    if (AuthFormRules.email(_email.text) != null) {
      setState(() => _message = 'Enter a valid email to resend.');
      return;
    }
    setState(() => _busy = true);
    await ref.read(authRepositoryProvider).resendVerification(_email.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = 'If an unverified account exists for that email, a new '
          'verification link is on its way.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify email')),
      body: _CenteredForm(
        children: [
          TextField(
            controller: _token,
            decoration: const InputDecoration(
              labelText: 'Verification token from email',
              prefixIcon: Icon(Icons.mark_email_read_outlined),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _verify,
            child: const Text('Verify email'),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email for resending the link',
              prefixIcon: Icon(Icons.mail_outline),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy ? null : _resend,
            child: const Text('Resend verification email'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 14),
            Text(_message!),
          ],
          TextButton(
            onPressed: () => context.go('/login'),
            child: const Text('Go to sign in'),
          ),
        ],
      ),
    );
  }
}

class _CenteredForm extends StatelessWidget {
  const _CenteredForm({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: LtLogo(height: 40)),
                const SizedBox(height: 20),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
