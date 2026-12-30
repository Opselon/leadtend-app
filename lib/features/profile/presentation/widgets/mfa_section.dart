import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Two-factor authentication (wave 59): TOTP enrollment and
/// management for the caller's own account. The backend gates
/// every operation on authentication only (no workspace
/// permission), so this section renders for every signed-in
/// session and fetches the caller's own state. Enrollment needs
/// a fresh step-up server-side — a `step_up_required` answer
/// prompts for password/TOTP and retries once. The TOTP secret,
/// setup link and recovery codes are shown exactly once
/// (copy/share), then dropped: never cached, logged or stored.
/// Every state shown is the server's, refreshed only after
/// confirmation.
class MfaSection extends ConsumerStatefulWidget {
  const MfaSection({super.key, this.shareOverride});

  /// Test seam over the platform share sheet.
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  ConsumerState<MfaSection> createState() => _MfaSectionState();
}

class _MfaSectionState extends ConsumerState<MfaSection> {
  bool _busy = false;

  bool _needsStepUp(Result<Object?> result) =>
      result.failureOrNull?.code == 'step_up_required';

  /// Runs [action]; on `step_up_required`, prompts for proof and
  /// retries exactly once.
  Future<Result<T>> _withStepUp<T>(Future<Result<T>> Function() action) async {
    var result = await action();
    if (_needsStepUp(result) && mounted) {
      if (await _promptStepUp()) result = await action();
    }
    return result;
  }

  Future<bool> _promptStepUp() async {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => const _ProofDialog(
        title: 'Confirm it is you',
        message:
            'Setting up two-factor authentication needs a fresh '
            'confirmation. Enter your password or your '
            'authenticator code.',
        confirmLabel: 'Confirm',
      ),
    );
    if (proof == null || !mounted) return false;
    final result = await ref
        .read(profileRepositoryProvider)
        .stepUp(password: proof.password, code: proof.code);
    if (!mounted) return false;
    return result.fold((_) => true, (failure) {
      showSnack(context, failure.message);
      return false;
    });
  }

  Future<void> _showRecoveryCodes(
    List<String> codes, {
    required bool regenerated,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RecoveryCodesDialog(
        codes: codes,
        regenerated: regenerated,
        shareOverride: widget.shareOverride,
      ),
    );
  }

  Future<void> _setup() async {
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final result = await _withStepUp(repo.mfaEnroll);
    if (!mounted) return;
    setState(() => _busy = false);
    final enrollment = result.valueOrNull;
    if (enrollment == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    ref.invalidate(mfaStatusProvider);
    final codes = await showDialog<List<String>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EnrollDialog(
        enrollment: enrollment,
        shareOverride: widget.shareOverride,
        onVerify: repo.mfaEnrollVerify,
      ),
    );
    if (!mounted) return;
    ref.invalidate(mfaStatusProvider);
    if (codes == null) return;
    await _showRecoveryCodes(codes, regenerated: false);
    if (!mounted) return;
    showSnack(context, 'Two-factor authentication is on.');
  }

  Future<void> _regenerate() async {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => const _ProofDialog(
        title: 'New recovery codes?',
        message:
            'Your current recovery codes stop working as soon as '
            'the new set is issued. Confirm with your password or '
            'an authenticator code.',
        confirmLabel: 'Issue new codes',
      ),
    );
    if (proof == null || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(profileRepositoryProvider)
        .mfaRegenerateRecoveryCodes(password: proof.password, code: proof.code);
    if (!mounted) return;
    setState(() => _busy = false);
    final codes = result.valueOrNull;
    if (codes == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    ref.invalidate(mfaStatusProvider);
    await _showRecoveryCodes(codes, regenerated: true);
  }

  Future<void> _disable() async {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => const _ProofDialog(
        title: 'Turn off two-factor authentication?',
        message:
            'Signing in will need only your password again, and '
            'your other sessions will be signed out. Confirm with '
            'your password or an authenticator code.',
        confirmLabel: 'Turn off',
        destructive: true,
      ),
    );
    if (proof == null || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(profileRepositoryProvider)
        .mfaDisable(password: proof.password, code: proof.code);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, 'Two-factor authentication turned off.');
      ref.invalidate(mfaStatusProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Two-factor authentication',
      icon: Icons.security_outlined,
      subtitle: 'An authenticator code on top of your password',
      child: ref
          .watch(mfaStatusProvider)
          .when(
            data: (status) => _body(context, status),
            loading: () =>
                const LoadingState(label: 'Loading two-factor state…'),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(mfaStatusProvider),
            ),
          ),
    );
  }

  Widget _body(BuildContext context, MfaStatus status) {
    final theme = Theme.of(context);
    if (status.enabled) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Two-factor authentication is on for your account.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const StatusChip(status: 'On'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (status.enabledAt != null)
                'Turned on ${Fmt.date(status.enabledAt)}',
              '${status.recoveryCodesRemaining} recovery '
                  '${status.recoveryCodesRemaining == 1 ? 'code' : 'codes'} left',
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          if (status.recoveryCodesRemaining == 0) ...[
            const SizedBox(height: 10),
            const NoticeBanner(
              message:
                  'No recovery codes are left. Issue a new set so '
                  'you can still sign in if you lose your '
                  'authenticator.',
              isError: true,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('mfa-recovery-button'),
                onPressed: _busy ? null : _regenerate,
                icon: const Icon(Icons.key_outlined),
                label: const Text('New recovery codes'),
              ),
              TextButton.icon(
                key: const Key('mfa-disable-button'),
                onPressed: _busy ? null : _disable,
                icon: const Icon(Icons.lock_open_outlined),
                label: const Text('Turn off'),
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Protect your account with a code from an '
                'authenticator app, asked for after your password '
                'when you sign in.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: 8),
            const StatusChip(status: 'Off'),
          ],
        ),
        if (!status.configured) ...[
          const SizedBox(height: 10),
          const NoticeBanner(
            message:
                'Two-factor authentication is not available on '
                'this server yet, so setup cannot start. Your '
                'password sign-in is unchanged.',
          ),
        ] else ...[
          if (status.pending) ...[
            const SizedBox(height: 10),
            const NoticeBanner(
              message:
                  'A setup was started but not finished. Starting '
                  'again issues a fresh secret; the unfinished one '
                  'expires on its own.',
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('mfa-setup-button'),
              onPressed: _busy ? null : _setup,
              icon: const Icon(Icons.phonelink_lock_outlined),
              label: Text(
                status.pending
                    ? 'Restart two-factor setup'
                    : 'Set up two-factor authentication',
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Enrollment step: the one and only place the TOTP secret and
/// setup link appear. Verifying activates two-factor and returns
/// the recovery codes; cancelling leaves the pending secret to
/// expire server-side. Closing drops the secret.
class _EnrollDialog extends StatefulWidget {
  const _EnrollDialog({
    required this.enrollment,
    required this.onVerify,
    this.shareOverride,
  });

  final MfaEnrollment enrollment;
  final Future<Result<List<String>>> Function(String code) onVerify;
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  State<_EnrollDialog> createState() => _EnrollDialogState();
}

class _EnrollDialogState extends State<_EnrollDialog> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final error = MfaRules.totpError(_code.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.onVerify(_code.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    final codes = result.valueOrNull;
    if (codes == null) {
      setState(() => _error = result.failureOrNull!.message);
      return;
    }
    Navigator.pop(context, codes);
  }

  Future<void> _share(String text, String subject) async {
    final share = widget.shareOverride ?? SharePlus.instance.share;
    try {
      await share(ShareParams(text: text, subject: subject));
    } on Object {
      if (mounted) {
        showSnack(
          context,
          'Sharing is not available on this device. Copy it instead.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final enrollment = widget.enrollment;
    // Non-poppable: system Back must not silently discard the
    // one-time secret mid-setup; Cancel is explicit.
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Set up your authenticator'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add this account to your authenticator app with '
                'the setup key below (or share the setup link to '
                'the app), then enter the 6-digit code it shows. '
                'The key is shown only here — nothing is active '
                'until the code verifies.',
              ),
              const SizedBox(height: 12),
              Text('Setup key', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              SelectableText(
                enrollment.secret,
                key: const Key('mfa-enroll-secret'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('mfa-enroll-copy-secret'),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: enrollment.secret),
                      );
                      if (context.mounted) {
                        showSnack(context, 'Setup key copied.');
                      }
                    },
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Copy key'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('mfa-enroll-share-uri'),
                    onPressed: () => _share(
                      enrollment.otpauthUri,
                      'LeadTend two-factor setup',
                    ),
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Share setup link'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('mfa-enroll-code'),
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                decoration: const InputDecoration(
                  labelText: 'Authenticator code',
                  hintText: '6 digits',
                ),
                onSubmitted: (_) => _busy ? null : _verify(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('mfa-enroll-cancel'),
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel setup'),
          ),
          FilledButton(
            key: const Key('mfa-enroll-verify'),
            onPressed: _busy ? null : _verify,
            child: Text(_busy ? 'Verifying…' : 'Verify and turn on'),
          ),
        ],
      ),
    );
  }
}

/// The one and only place a recovery-code set appears. Closing
/// the dialog drops it; nothing persists it.
class _RecoveryCodesDialog extends StatelessWidget {
  const _RecoveryCodesDialog({
    required this.codes,
    required this.regenerated,
    this.shareOverride,
  });

  final List<String> codes;
  final bool regenerated;
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  String get _joined => codes.join('\n');

  @override
  Widget build(BuildContext context) {
    // Non-poppable: system Back must not discard the only copy
    // of the codes before explicit dismissal.
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Save your recovery codes'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NoticeBanner(
                message: regenerated
                    ? 'These codes replace your previous set, which '
                          'no longer works. They are shown only '
                          'once — store them somewhere safe.'
                    : 'Each code signs you in once if you lose your '
                          'authenticator. They are shown only '
                          'once — store them somewhere safe.',
                isError: true,
              ),
              const SizedBox(height: 12),
              SelectableText(_joined, key: const Key('mfa-recovery-codes')),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            key: const Key('mfa-recovery-copy'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _joined));
              if (context.mounted) {
                showSnack(context, 'Recovery codes copied.');
              }
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copy'),
          ),
          TextButton.icon(
            key: const Key('mfa-recovery-share'),
            onPressed: () async {
              final share = shareOverride ?? SharePlus.instance.share;
              try {
                await share(
                  ShareParams(
                    text: _joined,
                    subject: 'LeadTend recovery codes',
                  ),
                );
              } on Object {
                if (context.mounted) {
                  showSnack(
                    context,
                    'Sharing is not available on this device. '
                    'Copy the codes instead.',
                  );
                }
              }
            },
            icon: const Icon(Icons.share_outlined),
            label: const Text('Share'),
          ),
          FilledButton(
            key: const Key('mfa-recovery-done'),
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

/// Password-or-code proof prompt. The proof is sent once and
/// never stored; at least one field is required, mirroring the
/// server's own validation.
class _ProofDialog extends StatefulWidget {
  const _ProofDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.destructive = false,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final bool destructive;

  @override
  State<_ProofDialog> createState() => _ProofDialogState();
}

class _ProofDialogState extends State<_ProofDialog> {
  final _password = TextEditingController();
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _confirm() {
    final password = _password.text;
    final code = _code.text.trim();
    if (password.isEmpty && code.isEmpty) {
      setState(
        () => _error =
            'Enter your password or an authenticator code to continue.',
      );
      return;
    }
    Navigator.pop(context, (
      password: password.isEmpty ? null : password,
      code: code.isEmpty ? null : code,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.message),
            const SizedBox(height: 14),
            TextField(
              key: const Key('mfa-proof-password'),
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(labelText: 'Password'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('mfa-proof-code'),
              controller: _code,
              autocorrect: false,
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: const InputDecoration(
                labelText: 'Authenticator or recovery code',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('mfa-proof-confirm'),
          style: widget.destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                )
              : null,
          onPressed: _confirm,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
