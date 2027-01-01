// Step-up prompt with exactly one retry for sensitive
// mutations, shared by every feature.
//
// Reason: the backend step-up gate (middleware
// `requires_step_up`) covers pricing administration,
// payment/refund actions, invoices, order status/refund/
// invoice/cancel, discovery and AI budgets, duplicate
// merges, team/role changes, credential unlinking, data
// rights, CRM export/custom-field definitions, API keys
// and webhooks — answering `step_up_required` when the
// session's re-authentication is stale. Every caller of
// those mutations must prompt for proof and retry once
// instead of dead-ending on that answer.
// Dependencies: the caller's `stepUp` proof endpoint
// (POST /auth/step-up, reached through the profile or
// operations repository port); the password/TOTP proof is
// sent once, never stored or logged, and the original
// action retries exactly once after a successful proof.
// A cancelled prompt or a refused proof returns the
// original failure verbatim, as does every other refusal.
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:material_ui/material_ui.dart';

/// Sends one password/TOTP proof to POST /auth/step-up.
typedef StepUpProof = Future<Result<void>> Function({
  String? password,
  String? code,
});

/// Runs [action]; on `step_up_required`, prompts for proof
/// (explaining [reason]), sends it via [stepUp] and retries
/// exactly once.
Future<Result<T>> runWithStepUpRetry<T>(
  BuildContext context, {
  required String reason,
  required StepUpProof stepUp,
  required Future<Result<T>> Function() action,
}) async {
  var result = await action();
  if (result.failureOrNull?.code == 'step_up_required' && context.mounted) {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => _StepUpDialog(reason: reason),
    );
    if (proof != null && context.mounted) {
      final stepped = await stepUp(password: proof.password, code: proof.code);
      if (context.mounted && stepped.isOk) result = await action();
    }
  }
  return result;
}

class _StepUpDialog extends StatefulWidget {
  const _StepUpDialog({required this.reason});
  final String reason;

  @override
  State<_StepUpDialog> createState() => _StepUpDialogState();
}

class _StepUpDialogState extends State<_StepUpDialog> {
  final _password = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm it is you'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${widget.reason} needs a fresh confirmation. Enter '
            'your password or your authenticator code.',
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('stepup-password'),
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('stepup-code'),
            controller: _code,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: const InputDecoration(labelText: 'Authenticator code'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('stepup-confirm'),
          onPressed: () => Navigator.pop(context, (
            password: _password.text.isEmpty ? null : _password.text,
            code: _code.text.trim().isEmpty ? null : _code.text.trim(),
          )),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}
