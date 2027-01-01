// Direct team-member provisioning dialog.
//
// Reason: `POST /api/v1/team` was the last unwired team
// operation — invitations existed, but an owner/admin could not
// directly add a member (creating the account for a brand-new
// email, or attaching an existing account) from the app.
// Dependencies: backend `POST /api/v1/team` (`team.manage` +
// fresh step-up; delegation and owner-role boundaries enforced
// server-side, refusals shown verbatim), `GET /api/v1/roles`
// for the optional role picker (only fetched with
// `roles.view`), and the operations repository step-up endpoint.
// The temporary password is sent once for a new account, never
// stored or logged by the client, and ignored by the server
// when the email already has an account.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the add-member dialog; returns true only after the
/// server confirmed the membership (201).
Future<bool> showTeamMemberAddDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final canPickRole = ref.read(capabilitiesProvider).has(Perm.rolesView);
  List<WorkspaceRole> roles = const [];
  if (canPickRole) {
    final result = await ref.read(operationsRepositoryProvider).roles();
    if (!context.mounted) return false;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return false;
    }
    roles = result.valueOrNull ?? const [];
  }
  if (!context.mounted) return false;
  final email = TextEditingController();
  final displayName = TextEditingController();
  final temporaryPassword = TextEditingController();
  String? roleId;
  final saved = await showAdminFormDialog(
    context,
    title: 'Add team member',
    submitLabel: 'Add member',
    onDispose: () {
      email.dispose();
      displayName.dispose();
      temporaryPassword.dispose();
    },
    builder: () => StatefulBuilder(
      builder: (context, setDialogState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Adds the person to this workspace immediately, without '
            'an invitation. Adding an existing account directly is '
            'owner/admin only on the server; other team managers '
            'should send an invitation instead.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('team-add-email'),
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('team-add-name'),
            controller: displayName,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(labelText: 'Display name'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('team-add-password'),
            controller: temporaryPassword,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(
              labelText: 'Temporary password (new accounts only)',
              helperText:
                  'Required when the email has no account yet; '
                  'ignored for existing accounts. Share it with the '
                  'member through a safe channel.',
            ),
          ),
          const SizedBox(height: 12),
          if (canPickRole)
            DropdownButtonFormField<String>(
              key: const Key('team-add-role'),
              isExpanded: true,
              initialValue: roleId,
              decoration: const InputDecoration(labelText: 'Role'),
              items: [
                for (final role in roles)
                  DropdownMenuItem(
                    value: role.id,
                    child: Text(role.displayName),
                  ),
              ],
              onChanged: (value) => setDialogState(() => roleId = value),
            )
          else
            const Text('The server assigns its default role for this member.'),
        ],
      ),
    ),
    onSubmit: () async {
      if (!email.text.contains('@')) {
        return const ValidationFailure('Enter a valid email address.');
      }
      if (displayName.text.trim().isEmpty) {
        return const ValidationFailure('Enter a display name.');
      }
      final result = await _withStepUp(
        context,
        ref,
        () => ref
            .read(operationsRepositoryProvider)
            .addTeamMember(
              email: email.text,
              displayName: displayName.text,
              temporaryPassword: temporaryPassword.text,
              roleId: roleId,
            ),
      );
      return result.failureOrNull;
    },
  );
  return saved;
}

/// Runs [action]; on `step_up_required`, prompts for proof and
/// retries exactly once. The proof is sent once, never stored.
Future<Result<T>> _withStepUp<T>(
  BuildContext context,
  WidgetRef ref,
  Future<Result<T>> Function() action,
) async {
  var result = await action();
  if (result.failureOrNull?.code == 'step_up_required' && context.mounted) {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => const _StepUpDialog(),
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
            'Adding a team member needs a fresh confirmation. Enter '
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
