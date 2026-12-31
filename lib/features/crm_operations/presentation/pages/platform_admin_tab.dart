import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Platform-admin erasure + dead-letter surface (wave 74).
///
/// Each section renders and fetches only with its exact backend
/// key: erasure needs `data.erasure.admin`, dead-letter needs
/// `usage.view`; the server additionally requires platform
/// admin for both and a fresh step-up for every erasure
/// mutation — a `step_up_required` answer prompts for
/// password/TOTP and retries exactly once. Subject ids and
/// reasons are staff PII: live-only, never cached. Execute is
/// destructive and irreversible: it always needs a typed
/// confirmation, and forcing it before cooling-off elapses
/// additionally needs a reason (server-enforced too).
class PlatformAdminTab extends ConsumerStatefulWidget {
  const PlatformAdminTab({super.key});

  @override
  ConsumerState<PlatformAdminTab> createState() => _PlatformAdminTabState();
}

class _PlatformAdminTabState extends ConsumerState<PlatformAdminTab> {
  bool _busy = false;
  int _usageDays = 30;

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canErasure = capabilities.has(Perm.dataErasureAdmin);
    final canDeadLetter = capabilities.has(Perm.usageView);
    if (!canErasure && !canDeadLetter) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No platform-admin access',
        message:
            'Erasure administration and dead-letter counts need '
            'their platform permissions. Nothing was loaded.',
      );
    }
    return RefreshIndicator(
      onRefresh: () async {
        if (canErasure) ref.invalidate(adminErasureRequestsProvider);
        if (canDeadLetter) {
          ref.invalidate(deadLetterProvider);
          ref.invalidate(platformUsageProvider(_usageDays));
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (canDeadLetter) ...[
                  _PlatformUsageSection(
                    days: _usageDays,
                    onDays: (days) => setState(() => _usageDays = days),
                    onRetry: () =>
                        ref.invalidate(platformUsageProvider(_usageDays)),
                  ),
                  const SizedBox(height: 18),
                  _DeadLetterSection(
                    onRetry: () => ref.invalidate(deadLetterProvider),
                  ),
                  const SizedBox(height: 18),
                ],
                if (canErasure) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Erasure requests',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      FilledButton.icon(
                        key: const Key('erasure-admin-new'),
                        onPressed: _busy ? null : _create,
                        icon: const Icon(Icons.person_remove_outlined),
                        label: const Text('New request'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Latest 100 requests, newest first. Creating a '
                    'request starts the cooling-off period; nothing '
                    'is erased until a pending request is executed.',
                  ),
                  const SizedBox(height: 12),
                  _ErasureList(
                    busy: _busy,
                    onExecute: _execute,
                    onReject: _reject,
                    onRetry: () => ref.invalidate(adminErasureRequestsProvider),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _create() async {
    final input = await showDialog<_CreateInput>(
      context: context,
      builder: (_) => const _CreateErasureDialog(),
    );
    if (input == null || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(operationsRepositoryProvider);
    final result = await _withStepUp(
      () => repo.createAdminErasureRequest(
        kind: input.kind,
        subjectUserId: input.subjectUserId,
        workspaceId: input.workspaceId,
        confirmation: input.confirmation,
        reason: input.reason,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((request) {
      ref.invalidate(adminErasureRequestsProvider);
      _snack(
        'Erasure request created (${request.status}). '
        'Cooling-off until ${Fmt.dateTime(request.coolingOffUntil)}.',
      );
    }, (failure) => _snack(failure.message));
  }

  Future<void> _execute(AdminErasureRequest request) async {
    final input = await showDialog<_ExecuteInput>(
      context: context,
      builder: (_) => _ExecuteErasureDialog(request: request),
    );
    if (input == null || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(operationsRepositoryProvider);
    final result = await _withStepUp(
      () => repo.executeAdminErasureRequest(
        request.id,
        force: input.force,
        reason: input.reason,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((updated) {
      ref.invalidate(adminErasureRequestsProvider);
      _snack('Erasure ${updated.status} for ${updated.kind} request.');
    }, (failure) => _snack(failure.message));
  }

  Future<void> _reject(AdminErasureRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject erasure request?'),
        content: Text(
          'The pending ${request.kind} erasure request will be '
          'rejected and nothing will be erased. This cannot be '
          'undone; a new request would have to be created.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('erasure-admin-reject-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reject request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(operationsRepositoryProvider);
    final result = await _withStepUp(
      () => repo.rejectAdminErasureRequest(request.id),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((updated) {
      ref.invalidate(adminErasureRequestsProvider);
      _snack('Erasure request ${updated.status}.');
    }, (failure) => _snack(failure.message));
  }

  /// Runs [action]; on `step_up_required`, prompts for proof and
  /// retries exactly once. The proof is never stored.
  Future<Result<T>> _withStepUp<T>(Future<Result<T>> Function() action) async {
    var result = await action();
    if (result.failureOrNull?.code == 'step_up_required' && mounted) {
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
        .read(operationsRepositoryProvider)
        .stepUp(password: proof.password, code: proof.code);
    if (!mounted) return false;
    return result.fold((_) => true, (failure) {
      _snack(failure.message);
      return false;
    });
  }

  void _snack(String message) => showSnack(context, message);
}

/// Platform usage totals (wave 75): aggregates only. Storage
/// bytes and any dimension the server names as missing render
/// as unknown, never zero.
class _PlatformUsageSection extends ConsumerWidget {
  const _PlatformUsageSection({
    required this.days,
    required this.onDays,
    required this.onRetry,
  });
  final int days;
  final ValueChanged<int> onDays;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usage = ref.watch(platformUsageProvider(days));
    return SectionCard(
      title: 'Platform usage',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final option in const [7, 30, 90])
                ChoiceChip(
                  key: Key('platform-usage-days-$option'),
                  label: Text('$option days'),
                  selected: days == option,
                  onSelected: (_) => onDays(option),
                ),
            ],
          ),
          const SizedBox(height: 12),
          usage.when(
            loading: () => const LoadingState(label: 'Loading usage…'),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : const UnknownFailure('Could not load platform usage.'),
              onRetry: onRetry,
            ),
            data: (data) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  children: [
                    _Count(label: 'Workspaces', value: _v(data.workspaces)),
                    _Count(label: 'Users', value: _v(data.users)),
                    _Count(label: 'Active users', value: _v(data.activeUsers)),
                    _Count(label: 'Usage events', value: _v(data.usageEvents)),
                    _Count(label: 'AI events', value: _v(data.aiEvents)),
                    _Count(label: 'AI tokens', value: _v(data.aiTokens)),
                    _Count(
                      label: 'Provider units',
                      value: _v(data.providerUnits),
                    ),
                    _Count(label: 'Orders', value: _v(data.orders)),
                    _Count(label: 'Orders paid', value: _v(data.ordersPaid)),
                    _Count(
                      label: 'Leads created',
                      value: _v(data.leadsCreated),
                    ),
                    _Count(label: 'Media assets', value: _v(data.mediaAssets)),
                    _Count(
                      label: 'Storage bytes',
                      value: data.storageBytes == null
                          ? 'Not measured'
                          : _v(data.storageBytes),
                    ),
                  ],
                ),
                if (data.since != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Window: last ${data.windowDays ?? days} days '
                    'since ${Fmt.dateTime(data.since)}.',
                  ),
                ],
                if (data.missingDimensions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  NoticeBanner(
                    message:
                        'Not measured by the server: '
                        '${data.missingDimensions.join('; ')}',
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _v(int? value) =>
      value == null ? 'Unknown' : Fmt.compact(value);
}

class _DeadLetterSection extends ConsumerWidget {
  const _DeadLetterSection({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(deadLetterProvider);
    return SectionCard(
      title: 'Dead-letter (failed work)',
      child: summary.when(
        loading: () => const LoadingState(label: 'Loading counts…'),
        error: (error, _) => ErrorState(
          failure: error is Failure
              ? error
              : const UnknownFailure('Could not load dead-letter counts.'),
          onRetry: onRetry,
        ),
        data: (data) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                _Count(
                  label: 'Outbox dead',
                  value: data.outboxUnavailable
                      ? 'Unavailable'
                      : '${data.outboxDead}',
                ),
                _Count(
                  label: 'BI runs failed (7d)',
                  value: data.biUnavailable
                      ? 'Unavailable'
                      : '${data.biReportRunsFailed7d}',
                ),
                _Count(
                  label: 'Analysis jobs failed',
                  value: data.analysisUnavailable
                      ? 'Unavailable'
                      : '${data.analysisJobsFailed}',
                ),
              ],
            ),
            if (data.outboxOldestDeadAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'Oldest dead outbox event: '
                '${Fmt.dateTime(data.outboxOldestDeadAt)}',
              ),
            ],
            if (data.unavailableSources.isNotEmpty) ...[
              const SizedBox(height: 10),
              NoticeBanner(
                message:
                    'Some sources could not be read '
                    '(${data.unavailableSources.join(', ')}); their '
                    'counts are unknown, not zero.',
                isError: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: theme.textTheme.headlineSmall),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _ErasureList extends ConsumerWidget {
  const _ErasureList({
    required this.busy,
    required this.onExecute,
    required this.onReject,
    required this.onRetry,
  });
  final bool busy;
  final Future<void> Function(AdminErasureRequest) onExecute;
  final Future<void> Function(AdminErasureRequest) onReject;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(adminErasureRequestsProvider);
    return requests.when(
      loading: () => const LoadingState(label: 'Loading requests…'),
      error: (error, _) => ErrorState(
        failure: error is Failure
            ? error
            : const UnknownFailure('Could not load erasure requests.'),
        onRetry: onRetry,
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyState(
            icon: Icons.person_remove_outlined,
            title: 'No erasure requests',
            message:
                'Account and workspace erasure requests will '
                'appear here.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final request in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ErasureTile(
                  request: request,
                  busy: busy,
                  onExecute: () => onExecute(request),
                  onReject: () => onReject(request),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ErasureTile extends StatelessWidget {
  const _ErasureTile({
    required this.request,
    required this.busy,
    required this.onExecute,
    required this.onReject,
  });
  final AdminErasureRequest request;
  final bool busy;
  final VoidCallback onExecute;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subject = request.kind == 'account'
        ? request.subjectUserId
        : request.workspaceId;
    final lines = <String>[
      if (subject != null) '${Fmt.humanize(request.kind)} $subject',
      'Source ${Fmt.humanize(request.requestSource)}',
      if (request.createdAt != null)
        'Requested ${Fmt.dateTime(request.createdAt)}',
      if (request.isPending && request.coolingOffUntil != null)
        request.coolingElapsed
            ? 'Cooling-off elapsed '
                  '${Fmt.dateTime(request.coolingOffUntil)}'
            : 'Cooling-off until '
                  '${Fmt.dateTime(request.coolingOffUntil)}',
      if (request.executedAt != null)
        'Executed ${Fmt.dateTime(request.executedAt)}',
      if (request.cancelledAt != null)
        'Cancelled ${Fmt.dateTime(request.cancelledAt)}',
      if (request.reason != null) 'Reason: ${request.reason}',
      if (request.legalHoldCounts.isNotEmpty)
        'Legal hold (preserved anonymized): '
            '${request.legalHoldCounts.map((c) => '${Fmt.humanize(c.$1)} ${c.$2}').join(', ')}',
      if (request.lastError != null) 'Last error: ${request.lastError}',
    ];
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${Fmt.humanize(request.kind)} erasure',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              StatusChip(status: request.status),
            ],
          ),
          const SizedBox(height: 6),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: SelectableText(line, style: theme.textTheme.bodySmall),
            ),
          if (request.isPending) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  key: Key('erasure-admin-execute-${request.id}'),
                  onPressed: busy ? null : onExecute,
                  icon: const Icon(Icons.delete_forever_outlined, size: 18),
                  label: const Text('Execute erasure'),
                ),
                OutlinedButton.icon(
                  key: Key('erasure-admin-reject-${request.id}'),
                  onPressed: busy ? null : onReject,
                  icon: const Icon(Icons.block_outlined, size: 18),
                  label: const Text('Reject'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

typedef _CreateInput = ({
  String kind,
  String? subjectUserId,
  String? workspaceId,
  String confirmation,
  String reason,
});

class _CreateErasureDialog extends StatefulWidget {
  const _CreateErasureDialog();

  @override
  State<_CreateErasureDialog> createState() => _CreateErasureDialogState();
}

class _CreateErasureDialogState extends State<_CreateErasureDialog> {
  String _kind = 'account';
  final _subject = TextEditingController();
  final _workspace = TextEditingController();
  final _reason = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _workspace.dispose();
    _reason.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  bool get _valid =>
      _confirmation.text == 'ERASE SUBJECT DATA' &&
      _reason.text.trim().isNotEmpty &&
      (_kind == 'account'
          ? _subject.text.trim().isNotEmpty
          : _workspace.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New erasure request'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Creates a pending request and starts cooling-off. '
              'Nothing is erased until the request is executed.',
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'account', label: Text('Account')),
                ButtonSegment(value: 'workspace', label: Text('Workspace')),
              ],
              selected: {_kind},
              onSelectionChanged: (selection) =>
                  setState(() => _kind = selection.first),
            ),
            const SizedBox(height: 12),
            if (_kind == 'account')
              TextField(
                key: const Key('erasure-admin-subject-field'),
                controller: _subject,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Subject user ID (UUID)',
                ),
              )
            else
              TextField(
                key: const Key('erasure-admin-workspace-field'),
                controller: _workspace,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Workspace ID (UUID)',
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('erasure-admin-reason-field'),
              controller: _reason,
              onChanged: (_) => setState(() {}),
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Reason (verified request reference)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('erasure-admin-confirmation-field'),
              controller: _confirmation,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Type ERASE SUBJECT DATA to confirm',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('erasure-admin-create-submit'),
          onPressed: _valid
              ? () => Navigator.pop(context, (
                  kind: _kind,
                  subjectUserId: _kind == 'account'
                      ? _subject.text.trim()
                      : null,
                  workspaceId: _kind == 'workspace'
                      ? _workspace.text.trim()
                      : null,
                  confirmation: _confirmation.text,
                  reason: _reason.text.trim(),
                ))
              : null,
          child: const Text('Create request'),
        ),
      ],
    );
  }
}

typedef _ExecuteInput = ({bool force, String? reason});

class _ExecuteErasureDialog extends StatefulWidget {
  const _ExecuteErasureDialog({required this.request});
  final AdminErasureRequest request;

  @override
  State<_ExecuteErasureDialog> createState() => _ExecuteErasureDialogState();
}

class _ExecuteErasureDialogState extends State<_ExecuteErasureDialog> {
  bool _force = false;
  final _reason = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  bool get _valid =>
      _confirmation.text == 'ERASE' &&
      (!_force || _reason.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final subject = request.kind == 'account'
        ? request.subjectUserId
        : request.workspaceId;
    return AlertDialog(
      title: const Text('Execute erasure?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This permanently erases the ${request.kind} data'
              '${subject == null ? '' : ' for $subject'}. '
              'It cannot be undone. Records under legal hold are '
              'preserved anonymized.',
            ),
            const SizedBox(height: 10),
            if (request.coolingOffUntil != null)
              Text(
                request.coolingElapsed
                    ? 'Cooling-off elapsed '
                          '${Fmt.dateTime(request.coolingOffUntil)}.'
                    : 'Cooling-off runs until '
                          '${Fmt.dateTime(request.coolingOffUntil)}.',
              ),
            if (!request.coolingElapsed) ...[
              CheckboxListTile(
                key: const Key('erasure-admin-force'),
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Force before cooling-off (verified urgent request)',
                ),
                value: _force,
                onChanged: (value) => setState(() => _force = value ?? false),
              ),
              if (_force)
                TextField(
                  key: const Key('erasure-admin-force-reason-field'),
                  controller: _reason,
                  onChanged: (_) => setState(() {}),
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Force reason (required)',
                  ),
                ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('erasure-admin-execute-confirmation-field'),
              controller: _confirmation,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Type ERASE to confirm',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('erasure-admin-execute-submit'),
          onPressed: _valid
              ? () => Navigator.pop(context, (
                  force: _force,
                  reason: _force ? _reason.text.trim() : null,
                ))
              : null,
          child: const Text('Erase permanently'),
        ),
      ],
    );
  }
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
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 10),
          TextField(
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
