import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:leadtend_app/features/auth/presentation/widgets/auth_widgets.dart';

/// Forgot-password, reset-with-token and email-verify flows, wired to the
/// real API (`/auth/password/reset-request`, `/auth/password/reset`,
/// `/auth/email/verify`). Tokens arrive by email; the app also accepts
/// pasting the token from the mailed link.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _submitted = false;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    await ref.read(authRepositoryProvider).requestPasswordReset(_email.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _isError = false;
      // Generic acknowledgement by design (does not reveal account existence).
      _message = 'If an account exists for that email, a password reset '
          'link is on its way.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      appBarTitle: 'Reset password',
      title: 'Forgot your password?',
      subtitle: 'Enter your account email and we will send a reset link.',
      children: [
        if (_message != null) ...[
          NoticeBanner(
            message: _message!,
            isError: _isError,
            isSuccess: !_isError,
          ),
          const SizedBox(height: 14),
        ],
        Form(
          key: _formKey,
          autovalidateMode: _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('forgot-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: AuthFormRules.email,
              ),
              const SizedBox(height: 16),
              AuthSubmitButton(
                label: 'Send reset link',
                busy: _busy,
                onPressed: _submit,
              ),
            ],
          ),
        ),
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
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await ref
        .read(authRepositoryProvider)
        .resetPassword(_token.text, _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = result.isOk;
      _message = result.fold(
        (_) => 'Password updated. Sign in with your new password.',
        humanizeAuthFailure,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      appBarTitle: 'Set new password',
      title: 'Set a new password',
      subtitle: 'Paste the token from your email and choose a new password. '
          'Resetting signs out every other session.',
      children: [
        if (_message != null) ...[
          NoticeBanner(
            message: _message!,
            isError: !_done,
            isSuccess: _done,
          ),
          const SizedBox(height: 14),
        ],
        TextField(
          controller: _token,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Reset token from email',
            prefixIcon: Icon(Icons.key_outlined),
          ),
        ),
        const SizedBox(height: 14),
        PasswordField(
          controller: _password,
          label: 'New password',
          autofillHint: AutofillHints.newPassword,
          showStrength: true,
          onFieldSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 16),
        AuthSubmitButton(
          label: 'Update password',
          busy: _busy,
          onPressed: _submit,
        ),
        if (_done) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.go('/login'),
            child: const Text('Go to sign in'),
          ),
        ],
      ],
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
  bool _isError = false;

  @override
  void dispose() {
    _token.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_token.text.trim().isEmpty) {
      setState(() {
        _message = 'Paste the token from your email.';
        _isError = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final result =
        await ref.read(authRepositoryProvider).verifyEmail(_token.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _isError = !result.isOk;
      _message = result.fold(
        (_) => 'Email verified. You can sign in now.',
        humanizeAuthFailure,
      );
    });
  }

  Future<void> _resend() async {
    if (AuthFormRules.email(_email.text) != null) {
      setState(() {
        _message = 'Enter a valid email to resend.';
        _isError = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    await ref.read(authRepositoryProvider).resendVerification(_email.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _isError = false;
      _message = 'If an unverified account exists for that email, a new '
          'verification link is on its way.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      appBarTitle: 'Verify email',
      title: 'Verify your email',
      subtitle: 'Paste the token from the verification email we sent you.',
      children: [
        if (_message != null) ...[
          NoticeBanner(
            message: _message!,
            isError: _isError,
            isSuccess: !_isError,
          ),
          const SizedBox(height: 14),
        ],
        TextField(
          controller: _token,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _verify(),
          decoration: const InputDecoration(
            labelText: 'Verification token from email',
            prefixIcon: Icon(Icons.mark_email_read_outlined),
          ),
        ),
        const SizedBox(height: 16),
        AuthSubmitButton(
          label: 'Verify email',
          busy: _busy,
          onPressed: _verify,
        ),
        const SizedBox(height: 24),
        const OrDivider(),
        const SizedBox(height: 16),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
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
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.go('/login'),
          child: const Text('Go to sign in'),
        ),
      ],
    );
  }
}
