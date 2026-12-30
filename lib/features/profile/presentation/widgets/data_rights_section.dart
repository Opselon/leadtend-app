import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Data rights (wave 57): self-service export and erasure, rendered
/// only with `data.export` (the caller gates; nothing is fetched
/// without it). Every state shown is the server's. Export bundles
/// contain personal data: they go straight to the platform share
/// sheet and are never cached or logged. Export and every erasure
/// mutation require a fresh step-up server-side — a
/// `step_up_required` answer prompts for password/TOTP and retries
/// once. Cooling-off and legal hold are enforced by the server;
/// refusals surface verbatim.
class DataRightsSection extends ConsumerStatefulWidget {
  const DataRightsSection({super.key, this.shareOverride});

  /// Test seam over the platform share sheet.
  final Future<ShareResult> Function(ShareParams params)? shareOverride;

  @override
  ConsumerState<DataRightsSection> createState() => _DataRightsSectionState();
}

class _DataRightsSectionState extends ConsumerState<DataRightsSection> {
  bool _busy = false;
  String _scope = 'own';
  String _format = 'json';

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

  Future<void> _export() async {
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final scope = _scope;
    final format = _format;
    final result = await _withStepUp(() => repo.exportData(scope, format));
    if (!mounted) return;
    final bytes = result.valueOrNull;
    if (bytes == null) {
      setState(() => _busy = false);
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    try {
      final share = widget.shareOverride ?? SharePlus.instance.share;
      final outcome = await share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              name: 'leadtend-$scope-export.$format',
              mimeType: format == 'csv' ? 'text/csv' : 'application/json',
            ),
          ],
          subject: 'LeadTend data export',
        ),
      );
      if (!mounted) return;
      if (outcome.status == ShareResultStatus.unavailable) {
        showSnack(
          context,
          'Sharing is not available on this device, so the export '
          'could not be handed over. Nothing was saved.',
        );
      }
    } on Object {
      if (mounted) {
        showSnack(
          context,
          'The export could not be shared on this device. '
          'Nothing was saved.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestErasure(DataRightsStatus status, String kind) async {
    final phrase = kind == 'account'
        ? 'DELETE MY ACCOUNT'
        : 'DELETE WORKSPACE ${status.workspaceSlug ?? ''}';
    final input = await showDialog<({String confirmation, String? reason})>(
      context: context,
      builder: (_) => _ErasureRequestDialog(kind: kind, phrase: phrase),
    );
    if (input == null || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final result = await _withStepUp(
      () => repo.createErasureRequest(kind, input.confirmation, input.reason),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((request) {
      showSnack(
        context,
        'Erasure requested. You can cancel until '
        '${Fmt.dateTime(request.coolingOffUntil)}.',
      );
      ref.invalidate(dataRightsStatusProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _cancel(ErasureRequest request) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Cancel erasure request?',
      message:
          'Your ${request.kind} will not be erased. You can request '
          'erasure again later.',
      confirmLabel: 'Cancel request',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final result = await _withStepUp(
      () => repo.cancelErasureRequest(request.id),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, 'Erasure request cancelled.');
      ref.invalidate(dataRightsStatusProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _execute(ErasureRequest request) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Erase ${request.kind} now?',
      message:
          'The cooling-off period has elapsed. This permanently '
          'erases the ${request.kind} and cannot be undone. Records '
          'the law requires us to keep stay anonymized.',
      confirmLabel: 'Erase permanently',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(profileRepositoryProvider);
    final result = await _withStepUp(
      () => repo.executeErasureRequest(request.id),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      showSnack(context, 'Erasure executed.');
      ref.invalidate(dataRightsStatusProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(dataRightsStatusProvider)
        .when(
          data: (status) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _exportCard(status),
              const SizedBox(height: 16),
              _erasureCard(status),
            ],
          ),
          loading: () => const SectionCard(
            title: 'Your data',
            subtitle: 'Export or erase your data',
            child: LoadingState(label: 'Loading data rights…'),
          ),
          error: (error, _) => SectionCard(
            title: 'Your data',
            subtitle: 'Export or erase your data',
            child: ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(dataRightsStatusProvider),
            ),
          ),
        );
  }

  Widget _exportCard(DataRightsStatus status) {
    return SectionCard(
      title: 'Export your data',
      subtitle: 'Download a copy of your LeadTend data',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NoticeBanner(
            message:
                'The export bundle contains personal data. Handle '
                'it carefully and only share it with people you trust.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                key: const Key('export-scope-own'),
                label: const Text('My data'),
                selected: _scope == 'own',
                onSelected: _busy || !status.canOwn
                    ? null
                    : (_) => setState(() => _scope = 'own'),
              ),
              if (status.canWorkspace)
                ChoiceChip(
                  key: const Key('export-scope-workspace'),
                  label: const Text('Whole workspace'),
                  selected: _scope == 'workspace',
                  onSelected: _busy
                      ? null
                      : (_) => setState(() => _scope = 'workspace'),
                ),
              ChoiceChip(
                key: const Key('export-format-json'),
                label: const Text('JSON'),
                selected: _format == 'json',
                onSelected: _busy
                    ? null
                    : (_) => setState(() => _format = 'json'),
              ),
              ChoiceChip(
                key: const Key('export-format-csv'),
                label: const Text('CSV'),
                selected: _format == 'csv',
                onSelected: _busy
                    ? null
                    : (_) => setState(() => _format = 'csv'),
              ),
            ],
          ),
          if (status.sectionRowCap != null) ...[
            const SizedBox(height: 8),
            Text(
              'Each section includes up to ${status.sectionRowCap} rows.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('data-export-button'),
            onPressed: _busy || !status.canOwn ? null : _export,
            icon: const Icon(Icons.download_outlined),
            label: const Text('Export data'),
          ),
        ],
      ),
    );
  }

  Widget _erasureCard(DataRightsStatus status) {
    final pending = status.pendingRequest;
    return SectionCard(
      title: 'Erase your data',
      subtitle: status.coolingOffDays == null
          ? 'Request account or workspace erasure'
          : 'Requests take effect after a '
                '${status.coolingOffDays}-day cooling-off period',
      child: pending != null
          ? _pendingBody(status, pending)
          : _requestBody(status),
    );
  }

  Widget _legalHoldRows(LegalHoldCounts hold) {
    if (hold.total == 0) {
      return const Text('No records need to be preserved for legal reasons.');
    }
    return DetailRows(
      rows: [
        ('Invoices kept anonymized', '${hold.invoicesPreserved}'),
        ('Orders kept anonymized', '${hold.ordersPreserved}'),
        ('Legal acceptances kept', '${hold.legalAcceptancesPreserved}'),
        ('Payments kept anonymized', '${hold.paymentsPreserved}'),
        ('Audit events kept', '${hold.auditEventsPreserved}'),
      ],
    );
  }

  Widget _pendingBody(DataRightsStatus status, ErasureRequest request) {
    final hold = request.kind == 'workspace'
        ? status.workspaceLegalHold
        : status.accountLegalHold;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NoticeBanner(
          message:
              'A ${request.kind} erasure request is ${request.status}. '
              'It can be executed after '
              '${Fmt.dateTime(request.coolingOffUntil)}; until then '
              'you can cancel it.',
        ),
        const SizedBox(height: 12),
        DetailRows(
          rows: [
            ('Kind', Fmt.humanize(request.kind)),
            ('Status', Fmt.humanize(request.status)),
            ('Cooling-off ends', Fmt.dateTime(request.coolingOffUntil)),
            if (request.reason != null) ('Reason', request.reason),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Preserved for legal reasons',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        _legalHoldRows(hold),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('erasure-cancel'),
              onPressed: _busy ? null : () => _cancel(request),
              icon: const Icon(Icons.undo_outlined),
              label: const Text('Cancel request'),
            ),
            if (request.coolingOffElapsed)
              FilledButton.icon(
                key: const Key('erasure-execute'),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: _busy ? null : () => _execute(request),
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('Erase now'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _requestBody(DataRightsStatus status) {
    if (!status.canRequestAccount && !status.canRequestWorkspace) {
      return const Text(
        'Erasure requests are not available for your role. '
        'Contact support if you need your data erased.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status.accountBlockedOwnsSharedWorkspace) ...[
          const NoticeBanner(
            message:
                'You own a workspace with other members. Transfer '
                'ownership or erase that workspace before deleting '
                'your account.',
            isError: true,
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (status.canRequestAccount)
              OutlinedButton.icon(
                key: const Key('erasure-request-account'),
                onPressed: _busy || status.accountBlockedOwnsSharedWorkspace
                    ? null
                    : () => _requestErasure(status, 'account'),
                icon: const Icon(Icons.person_remove_outlined),
                label: const Text('Delete my account'),
              ),
            if (status.canRequestWorkspace)
              OutlinedButton.icon(
                key: const Key('erasure-request-workspace'),
                onPressed: _busy
                    ? null
                    : () => _requestErasure(status, 'workspace'),
                icon: const Icon(Icons.business_outlined),
                label: const Text('Delete workspace'),
              ),
          ],
        ),
      ],
    );
  }
}

class _ErasureRequestDialog extends StatefulWidget {
  const _ErasureRequestDialog({required this.kind, required this.phrase});
  final String kind;
  final String phrase;

  @override
  State<_ErasureRequestDialog> createState() => _ErasureRequestDialogState();
}

class _ErasureRequestDialogState extends State<_ErasureRequestDialog> {
  final _confirmation = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _confirmation.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exact = _confirmation.text == widget.phrase;
    return AlertDialog(
      title: Text('Delete ${widget.kind}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This starts a cooling-off period; nothing is erased '
              'immediately and you can cancel. To confirm, type '
              'exactly:',
            ),
            const SizedBox(height: 8),
            SelectableText(
              widget.phrase,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('erasure-confirmation-field'),
              controller: _confirmation,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Confirmation phrase',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('erasure-reason-field'),
              controller: _reason,
              decoration: const InputDecoration(labelText: 'Reason (optional)'),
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
          key: const Key('erasure-submit'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: exact
              ? () => Navigator.pop(context, (
                  confirmation: _confirmation.text,
                  reason: _reason.text.trim().isEmpty
                      ? null
                      : _reason.text.trim(),
                ))
              : null,
          child: const Text('Request erasure'),
        ),
      ],
    );
  }
}

/// Password-or-TOTP prompt (same pattern as the mail ledger tab);
/// the proof is sent once and never stored.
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
