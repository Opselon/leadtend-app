import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// API keys: workspace keys for the public API, rendered
/// only with `developer.view` or `developer.manage` (the caller
/// gates; the list is fetched only with `developer.view`, a
/// manage-only session sees an honest notice and can still create
/// a key). Create/rotate/revoke/delete need `developer.manage`
/// and a fresh step-up server-side — a `step_up_required` answer
/// prompts for password/TOTP and retries once. A created or
/// rotated secret is shown exactly once (copy/share), then
/// dropped: never cached, logged or stored. Every state shown is
/// the server's, refreshed only after confirmation.
class ApiKeysSection extends ConsumerStatefulWidget {
  const ApiKeysSection({super.key, this.shareOverride});

  /// Test seam over the platform share sheet.
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  ConsumerState<ApiKeysSection> createState() => _ApiKeysSectionState();
}

class _ApiKeysSectionState extends ConsumerState<ApiKeysSection> {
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
      builder: (_) => const _StepUpDialog(),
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

  Future<void> _showSecret(ApiKeySecret created, {required bool rotated}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SecretDialog(
        created: created,
        rotated: rotated,
        shareOverride: widget.shareOverride,
      ),
    );
  }

  Future<void> _create() async {
    final input = await showDialog<CreateApiKeyInput>(
      context: context,
      builder: (_) => const _CreateApiKeyDialog(),
    );
    if (input == null || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final result = await _withStepUp(() => repo.createApiKey(input));
    if (!mounted) return;
    setState(() => _busy = false);
    final created = result.valueOrNull;
    if (created == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    ref.invalidate(apiKeysProvider);
    await _showSecret(created, rotated: false);
  }

  Future<void> _rotate(ApiKeyInfo key) async {
    final graceHours = await showDialog<int>(
      context: context,
      builder: (_) => _RotateApiKeyDialog(keyName: key.name),
    );
    if (graceHours == null || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final result = await _withStepUp(
      () => repo.rotateApiKey(key.id, graceHours),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    final rotated = result.valueOrNull;
    if (rotated == null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    ref.invalidate(apiKeysProvider);
    await _showSecret(rotated, rotated: true);
  }

  Future<void> _revoke(ApiKeyInfo key) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Revoke “${key.name}”?',
      message:
          'The key stops working immediately and cannot be '
          'un-revoked. Anything using it will start failing.',
      confirmLabel: 'Revoke key',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final result = await _withStepUp(() => repo.revokeApiKey(key.id));
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, 'API key revoked.');
      ref.invalidate(apiKeysProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _delete(ApiKeyInfo key) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete “${key.name}”?',
      message:
          'The key and its usage history are permanently deleted. '
          'This cannot be undone.',
      confirmLabel: 'Delete key',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final result = await _withStepUp(() => repo.deleteApiKey(key.id));
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, 'API key deleted.');
      ref.invalidate(apiKeysProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canView = capabilities.has(Perm.developerView);
    final canManage = capabilities.has(Perm.developerManage);
    return SectionCard(
      title: 'API keys',
      icon: Icons.key_outlined,
      subtitle: 'Keys for the LeadTend public API in this workspace',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canManage) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const Key('api-key-create-button'),
                onPressed: _busy ? null : _create,
                icon: const Icon(Icons.add),
                label: const Text('Create API key'),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (!canView)
            const Text(
              'You can create API keys, but viewing existing keys '
              'needs the developer view permission.',
            )
          else
            _ApiKeyList(
              canManage: canManage,
              busy: _busy,
              onCreate: _create,
              onRotate: _rotate,
              onRevoke: _revoke,
              onDelete: _delete,
            ),
        ],
      ),
    );
  }
}

class _ApiKeyList extends ConsumerWidget {
  const _ApiKeyList({
    required this.canManage,
    required this.busy,
    required this.onCreate,
    required this.onRotate,
    required this.onRevoke,
    required this.onDelete,
  });

  final bool canManage;
  final bool busy;
  final Future<void> Function() onCreate;
  final Future<void> Function(ApiKeyInfo key) onRotate;
  final Future<void> Function(ApiKeyInfo key) onRevoke;
  final Future<void> Function(ApiKeyInfo key) onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(apiKeysProvider)
        .when(
          data: (list) => _body(context, list),
          loading: () => const LoadingState(label: 'Loading API keys…'),
          error: (error, _) => ErrorState(
            failure: error is Failure
                ? error
                : UnknownFailure(error.toString()),
            onRetry: () => ref.invalidate(apiKeysProvider),
          ),
        );
  }

  Widget _body(BuildContext context, ApiKeyList list) {
    if (list.items.isEmpty) {
      return EmptyState(
        icon: Icons.key_off_outlined,
        title: 'No API keys yet',
        message: canManage
            ? 'Create a key to call the LeadTend public API from '
                  'your own systems.'
            : 'No keys exist in this workspace. Creating one needs '
                  'the developer manage permission.',
        action: canManage
            ? FilledButton.icon(
                onPressed: busy ? null : onCreate,
                icon: const Icon(Icons.add),
                label: const Text('Create API key'),
              )
            : null,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canManage) ...[
          const NoticeBanner(
            message:
                'You can view keys but not change them. Creating, '
                'rotating, revoking or deleting needs the developer '
                'manage permission.',
          ),
          const SizedBox(height: 12),
        ],
        if (list.total > list.items.length) ...[
          Text(
            'Showing ${list.items.length} of ${list.total} keys.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
        ],
        for (final (index, key) in list.items.indexed) ...[
          if (index > 0) const Divider(height: 24),
          _row(context, key),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, ApiKeyInfo key) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(key.name, style: theme.textTheme.titleSmall)),
            StatusChip(status: Fmt.humanize(key.status)),
          ],
        ),
        const SizedBox(height: 4),
        Text('${key.keyPrefix}...', style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final scope in key.scopes) LtTag(label: scope)],
        ),
        const SizedBox(height: 6),
        Text(
          [
            '${key.rateLimitPerMinute}/min',
            'Expires ${Fmt.date(key.expiresAt)}',
            key.lastUsedAt == null
                ? 'Never used'
                : 'Last used ${Fmt.dateTime(key.lastUsedAt)}',
            'Created ${Fmt.date(key.createdAt)}',
            if (key.revokedAt != null) 'Revoked ${Fmt.dateTime(key.revokedAt)}',
          ].join(' · '),
          style: theme.textTheme.bodySmall,
        ),
        if (canManage) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!key.isRevoked)
                OutlinedButton.icon(
                  key: Key('api-key-rotate-${key.id}'),
                  onPressed: busy ? null : () => onRotate(key),
                  icon: const Icon(Icons.autorenew_outlined),
                  label: const Text('Rotate'),
                ),
              if (!key.isRevoked)
                OutlinedButton.icon(
                  key: Key('api-key-revoke-${key.id}'),
                  onPressed: busy ? null : () => onRevoke(key),
                  icon: const Icon(Icons.block_outlined),
                  label: const Text('Revoke'),
                ),
              TextButton.icon(
                key: Key('api-key-delete-${key.id}'),
                onPressed: busy ? null : () => onDelete(key),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CreateApiKeyDialog extends StatefulWidget {
  const _CreateApiKeyDialog();

  @override
  State<_CreateApiKeyDialog> createState() => _CreateApiKeyDialogState();
}

class _CreateApiKeyDialogState extends State<_CreateApiKeyDialog> {
  final _name = TextEditingController();
  final _expiry = TextEditingController(
    text: '${ApiKeyRules.defaultExpiryDays}',
  );
  final _rate = TextEditingController(text: '${ApiKeyRules.defaultRateLimit}');
  final _scopes = <String>{};

  @override
  void dispose() {
    _name.dispose();
    _expiry.dispose();
    _rate.dispose();
    super.dispose();
  }

  String? get _error {
    final name = _name.text.trim();
    if (name.isEmpty) return 'Give the key a name.';
    if (name.length > ApiKeyRules.maxNameLength) {
      return 'Name must be at most ${ApiKeyRules.maxNameLength} characters.';
    }
    if (_scopes.isEmpty) return 'Select at least one scope.';
    final expiry = int.tryParse(_expiry.text.trim());
    if (expiry == null ||
        expiry < ApiKeyRules.minExpiryDays ||
        expiry > ApiKeyRules.maxExpiryDays) {
      return 'Expiry must be ${ApiKeyRules.minExpiryDays}–'
          '${ApiKeyRules.maxExpiryDays} days. Keys must expire.';
    }
    final rate = int.tryParse(_rate.text.trim());
    if (rate == null ||
        rate < ApiKeyRules.minRateLimit ||
        rate > ApiKeyRules.maxRateLimit) {
      return 'Rate limit must be ${ApiKeyRules.minRateLimit}–'
          '${ApiKeyRules.maxRateLimit} requests per minute.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return AlertDialog(
      title: const Text('Create API key'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('api-key-name'),
              controller: _name,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Website lead form',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            Text('Scopes', style: Theme.of(context).textTheme.titleSmall),
            const Text('The key can only do what its scopes allow.'),
            for (final scope in apiKeyScopeCatalog)
              CheckboxListTile(
                key: Key('api-key-scope-${scope.key}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(scope.key),
                subtitle: Text(scope.description),
                value: _scopes.contains(scope.key),
                onChanged: (checked) => setState(() {
                  if (checked ?? false) {
                    _scopes.add(scope.key);
                  } else {
                    _scopes.remove(scope.key);
                  }
                }),
              ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('api-key-expiry'),
              controller: _expiry,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Expires in (days)'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('api-key-rate'),
              controller: _rate,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Rate limit (requests per minute)',
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Text(
                error,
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
          key: const Key('api-key-create-submit'),
          onPressed: error == null
              ? () => Navigator.pop(
                  context,
                  CreateApiKeyInput(
                    name: _name.text.trim(),
                    // Catalog order, matching the server's canonical
                    // stored form.
                    scopes: [
                      for (final scope in apiKeyScopeCatalog)
                        if (_scopes.contains(scope.key)) scope.key,
                    ],
                    expiresInDays: int.parse(_expiry.text.trim()),
                    rateLimitPerMinute: int.parse(_rate.text.trim()),
                  ),
                )
              : null,
          child: const Text('Create key'),
        ),
      ],
    );
  }
}

class _RotateApiKeyDialog extends StatefulWidget {
  const _RotateApiKeyDialog({required this.keyName});
  final String keyName;

  @override
  State<_RotateApiKeyDialog> createState() => _RotateApiKeyDialogState();
}

class _RotateApiKeyDialogState extends State<_RotateApiKeyDialog> {
  int _graceHours = ApiKeyRules.defaultGraceHours;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Phone height at large text: title + content
      // scroll instead of overflowing the dialog.
      scrollable: true,
      title: Text('Rotate “${widget.keyName}”?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'A new secret is issued and shown once. How long should '
            'the previous secret keep working?',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final hours in const [0, 24, 72])
                ChoiceChip(
                  key: Key('api-key-grace-$hours'),
                  label: Text(hours == 0 ? 'Stops now' : '$hours hours'),
                  selected: _graceHours == hours,
                  onSelected: (_) => setState(() => _graceHours = hours),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('api-key-rotate-submit'),
          onPressed: () => Navigator.pop(context, _graceHours),
          child: const Text('Rotate key'),
        ),
      ],
    );
  }
}

/// The one and only place the raw secret appears. Closing the
/// dialog drops it; nothing persists it.
class _SecretDialog extends StatelessWidget {
  const _SecretDialog({
    required this.created,
    required this.rotated,
    this.shareOverride,
  });

  final ApiKeySecret created;
  final bool rotated;
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  Widget build(BuildContext context) {
    // Non-poppable: system Back must not discard the only copy
    // of the secret before explicit dismissal (Codex P2, PR #97).
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(rotated ? 'New API key secret' : 'Copy your API key now'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NoticeBanner(
                message:
                    'This secret for “${created.key.name}” is shown '
                    'only once. Store it somewhere safe — it cannot '
                    'be shown again.',
                isError: true,
              ),
              const SizedBox(height: 12),
              SelectableText(created.secret, key: const Key('api-key-secret')),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            key: const Key('api-key-secret-copy'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: created.secret));
              if (context.mounted) showSnack(context, 'API key copied.');
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copy'),
          ),
          TextButton.icon(
            key: const Key('api-key-secret-share'),
            onPressed: () async {
              final share = shareOverride ?? SharePlus.instance.share;
              try {
                await share(
                  ShareParams(
                    text: created.secret,
                    subject: 'LeadTend API key: ${created.key.name}',
                  ),
                );
              } on Object {
                if (context.mounted) {
                  showSnack(
                    context,
                    'Sharing is not available on this device. '
                    'Copy the key instead.',
                  );
                }
              }
            },
            icon: const Icon(Icons.share_outlined),
            label: const Text('Share'),
          ),
          FilledButton(
            key: const Key('api-key-secret-done'),
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

/// Password-or-TOTP prompt (same pattern as data rights); the
/// proof is sent once and never stored.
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
      // Phone height at large text: title + content
      // scroll instead of overflowing the dialog.
      scrollable: true,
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
