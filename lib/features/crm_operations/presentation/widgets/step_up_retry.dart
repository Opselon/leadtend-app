// Step-up prompt with exactly one retry for sensitive
// workspace mutations.
//
// Reason: the backend step-up gate (middleware
// `requires_step_up`) covers every team/role mutation —
// POST /team, POST /team/invitations,
// DELETE /team/invitations/{id}, PATCH/DELETE /team/{user_id}
// and POST/PATCH/DELETE /roles — answering
// `step_up_required` when the session's re-authentication is
// stale. Only direct member add handled that answer; the
// other mutations surfaced it as a dead-end error.
// Dependencies: the operations repository `stepUp` endpoint
// (POST /auth/step-up); the password/TOTP proof is sent once,
// never stored or logged, and the original action retries
// exactly once after a successful proof. A cancelled prompt
// or a refused proof returns the original failure verbatim.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:material_ui/material_ui.dart';

/// Runs [action]; on `step_up_required`, prompts for proof
/// (explaining [reason]) and retries exactly once.
Future<Result<T>> runWithStepUpRetry<T>(
  BuildContext context,
  WidgetRef ref, {
  required String reason,
  required Future<Result<T>> Function() action,
}) async {
  var result = await action();
  if (result.failureOrNull?.code == 'step_up_required' && context.mounted) {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => _StepUpDialog(reason: reason),
    );
    if (proof != null && context.mounted) {
      final stepped = await ref
          .read(operationsRepositoryProvider)
          .stepUp(password: proof.password, code: proof.code);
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
