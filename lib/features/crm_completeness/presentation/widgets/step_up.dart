import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:material_ui/material_ui.dart';

/// Step-up retry shared by this feature's sensitive mutations
/// (definition schema writes and list export are step-up gated
/// server-side): a `step_up_required` answer prompts for
/// password/TOTP proof via the profile step-up endpoint and
/// retries the action exactly once. The proof is sent once and
/// never stored.
Future<Result<T>> withStepUp<T>(
  BuildContext context,
  WidgetRef ref,
  Future<Result<T>> Function() action,
) async {
  var result = await action();
  if (result.failureOrNull?.code == 'step_up_required' && context.mounted) {
    if (await _promptStepUp(context, ref)) result = await action();
  }
  return result;
}

Future<bool> _promptStepUp(BuildContext context, WidgetRef ref) async {
  final proof = await showDialog<({String? password, String? code})>(
    context: context,
    builder: (_) => const _StepUpDialog(),
  );
  if (proof == null || !context.mounted) return false;
  final result = await ref
      .read(profileRepositoryProvider)
      .stepUp(password: proof.password, code: proof.code);
  if (!context.mounted) return false;
  return result.fold((_) => true, (failure) {
    showSnack(context, failure.message);
    return false;
  });
}

class _StepUpDialog extends StatefulWidget {
  const _StepUpDialog();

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
          const Text(
            'This action needs a fresh confirmation. Enter your '
            'password or your authenticator code.',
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
