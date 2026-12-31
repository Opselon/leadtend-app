// Checkout catalog sync + refund execution sections for the
// staff Payments tab.
//
// Reason: platform-admin staff need the provider catalog-sync
// state (and a step-up-gated sync run) plus refund executions
// against paid orders in the same place as the checkout ledger,
// with disabled providers and unreconciled refunds shown
// honestly instead of simulated. Dependencies: backend
// `GET|POST /payments/checkout/catalog-sync` and
// `GET|POST /payments/checkout/refunds` (reads payments.view,
// writes payments.manage, all platform-admin server-side,
// writes fresh step-up), operations repository + profile
// step-up via DI, design-system components. No view key =
// zero fetch (manage-only included); figures are live-only
// and never cached; a failed refresh keeps the loaded rows
// visible but stale and pauses mutations until a retry
// refresh succeeds.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/checkout_catalog_refunds.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Shared load/refresh state for one section: first-load error
/// replaces the body, a failed refresh keeps stale rows and
/// pauses mutations (established stale pattern).
mixin _SectionLoad<T, W extends ConsumerStatefulWidget> on ConsumerState<W> {
  T? data;
  Failure? error;
  bool loading = true;
  bool busy = false;
  int _generation = 0;

  bool get fresh => data != null && !loading && error == null;

  Future<void> load(Future<Result<T>> Function() fetch) async {
    final generation = ++_generation;
    setState(() {
      loading = true;
      error = null;
    });
    final result = await fetch();
    if (!mounted || generation != _generation) return;
    setState(() {
      loading = false;
      result.fold((value) => data = value, (failure) => error = failure);
    });
  }

  Widget staleBanner(VoidCallback retry) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      NoticeBanner(
        message:
            'Refresh failed: ${error!.message} Showing the last '
            'loaded data; changes are paused until a fresh load '
            'succeeds.',
        isError: true,
      ),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Try again'),
        ),
      ),
      const SizedBox(height: 16),
    ],
  );

  Widget firstLoadError(VoidCallback retry) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      NoticeBanner(message: error!.message, isError: true),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Try again'),
        ),
      ),
    ],
  );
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
          .read(profileRepositoryProvider)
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
            'This payments action needs a fresh confirmation. '
            'Enter your password or your authenticator code.',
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

// ---------------------------------------------------------------------
// Catalog sync
// ---------------------------------------------------------------------

class CatalogSyncSection extends ConsumerStatefulWidget {
  const CatalogSyncSection({super.key, required this.epoch});

  /// Bumped by the parent on pull-to-refresh.
  final int epoch;

  @override
  ConsumerState<CatalogSyncSection> createState() => _CatalogSyncSectionState();
}

class _CatalogSyncSectionState extends ConsumerState<CatalogSyncSection>
    with _SectionLoad<CatalogSyncStatus, CatalogSyncSection> {
  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(CatalogSyncSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch) _fetch();
  }

  Future<void> _fetch() {
    if (!ref.read(capabilitiesProvider).has(Perm.paymentsView)) {
      return Future.value();
    }
    return load(
      () => ref.read(operationsRepositoryProvider).catalogSyncStatus(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.paymentsView)) {
      return const SectionCard(
        title: 'Catalog sync',
        icon: Icons.sync_outlined,
        child: Text(
          'Viewing catalog sync needs the payments.view '
          'permission. Nothing was loaded, and a sync is never '
          'run without seeing its current state.',
        ),
      );
    }
    final canManage = caps.has(Perm.paymentsManage);
    return SectionCard(
      title: 'Catalog sync',
      subtitle:
          'Provider price catalog for LeadTend products only. '
          'Platform-admin only; a provider without keys stays '
          'disabled and nothing is created for it.',
      icon: Icons.sync_outlined,
      trailing: canManage
          ? FilledButton.tonalIcon(
              onPressed: fresh && !busy ? _runSync : null,
              icon: const Icon(Icons.play_arrow_outlined),
              label: const Text('Run sync'),
            )
          : null,
      child: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (loading && data == null) return const LinearProgressIndicator();
    if (error != null && data == null) return firstLoadError(_fetch);
    final status = data;
    if (status == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) staleBanner(_fetch),
        for (final provider in status.providers) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.storefront_outlined),
            title: Text(Fmt.humanize(provider.name)),
            subtitle: Text(
              [
                provider.syncConfigured
                    ? 'sync configured'
                    : 'sync not configured',
                provider.checkoutEnabled
                    ? 'checkout enabled'
                    : 'checkout disabled',
                if (provider.disabledReason != null) provider.disabledReason!,
              ].join(' · '),
            ),
            trailing: StatusChip(
              status: provider.checkoutEnabled ? 'enabled' : 'disabled',
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text('Catalog links', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        if (status.links.isEmpty)
          const Text('No catalog links recorded yet.')
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final link in status.links)
                Chip(
                  label: Text(
                    '${Fmt.humanize(link.provider)} · '
                    '${Fmt.humanize(link.status)}: ${link.count}',
                  ),
                ),
            ],
          ),
        const SizedBox(height: 14),
        Text('Latest sync runs', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        if (status.runs.isEmpty)
          const EmptyState(
            compact: true,
            icon: Icons.history_outlined,
            title: 'No sync runs yet',
            message: 'Catalog sync runs will appear here.',
          )
        else
          for (final run in status.runs) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history_outlined),
              title: Text(
                '${Fmt.humanize(run.provider)} · '
                '${run.dryRun ? 'dry run' : 'live run'}',
              ),
              subtitle: Text(
                [
                  Fmt.dateTime(run.startedAt),
                  if (run.summary.present) _summaryLine(run.summary),
                ].join('\n'),
              ),
              isThreeLine: run.summary.present,
              trailing: StatusChip(status: run.status),
            ),
          ],
      ],
    );
  }

  Future<void> _runSync() async {
    var provider = 'paddle';
    var dryRun = true;
    final catalogKey = TextEditingController();
    CatalogSyncRunResult? outcome;
    final confirmed = await showAdminFormDialog(
      context,
      title: 'Run catalog sync',
      submitLabel: 'Run sync',
      onDispose: catalogKey.dispose,
      builder: () => StatefulBuilder(
        builder: (context, setLocal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Sync the LeadTend product catalog to the provider. '
              'A dry run validates only and creates nothing; a '
              'live run creates or updates provider prices. A '
              'provider without keys answers disabled.',
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'paddle', label: Text('Paddle')),
                ButtonSegment(value: 'moonpay', label: Text('MoonPay')),
              ],
              selected: {provider},
              onSelectionChanged: (selection) =>
                  setLocal(() => provider = selection.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dry run (validate only)'),
              value: dryRun,
              onChanged: (value) => setLocal(() => dryRun = value),
            ),
            TextField(
              controller: catalogKey,
              decoration: const InputDecoration(
                labelText: 'Catalog key (optional)',
                hintText: 'service:<code> or tier:<code>:<tier>',
              ),
            ),
          ],
        ),
      ),
      onSubmit: () async {
        final result = await _withStepUp(
          context,
          ref,
          () => ref
              .read(operationsRepositoryProvider)
              .syncCatalog(
                CatalogSyncInput(
                  provider: provider,
                  dryRun: dryRun,
                  catalogKey: catalogKey.text.trim().isEmpty
                      ? null
                      : catalogKey.text.trim(),
                ),
              ),
        );
        return result.fold((value) {
          outcome = value;
          return null;
        }, (failure) => failure);
      },
    );
    if (!confirmed || !mounted) return;
    final result = outcome;
    await _fetch();
    if (!mounted) return;
    if (result != null) {
      showSnack(
        context,
        'Catalog sync ${result.status ?? 'finished'} for '
        '${Fmt.humanize(result.provider)}'
        '${result.dryRun ? ' (dry run)' : ''}: '
        '${_summaryLine(result.summary)}',
      );
    }
  }
}

String _summaryLine(CatalogSyncSummary summary) =>
    'total ${summary.total}, created ${summary.created}, '
    'validated ${summary.validated}, would create '
    '${summary.wouldCreate}, mismatch ${summary.mismatch}, '
    'errors ${summary.errors}, disabled ${summary.disabled}';

// ---------------------------------------------------------------------
// Refund executions
// ---------------------------------------------------------------------

class RefundExecutionsSection extends ConsumerStatefulWidget {
  const RefundExecutionsSection({super.key, required this.epoch});

  /// Bumped by the parent on pull-to-refresh.
  final int epoch;

  @override
  ConsumerState<RefundExecutionsSection> createState() =>
      _RefundExecutionsSectionState();
}

class _RefundExecutionsSectionState
    extends ConsumerState<RefundExecutionsSection>
    with _SectionLoad<List<RefundExecution>, RefundExecutionsSection> {
  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(RefundExecutionsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch) _fetch();
  }

  Future<void> _fetch() {
    if (!ref.read(capabilitiesProvider).has(Perm.paymentsView)) {
      return Future.value();
    }
    return load(
      () => ref.read(operationsRepositoryProvider).refundExecutions(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.paymentsView)) {
      return const SectionCard(
        title: 'Refund executions',
        icon: Icons.assignment_return_outlined,
        child: Text(
          'Viewing refund executions needs the payments.view '
          'permission. Nothing was loaded, and a refund is never '
          'executed without seeing the current executions.',
        ),
      );
    }
    final canManage = caps.has(Perm.paymentsManage);
    return SectionCard(
      title: 'Refund executions',
      subtitle:
          'Refunds against paid LeadTend orders, newest first '
          '(latest 100). A refund counts as reconciled only '
          'when the provider webhook applies it to the order.',
      icon: Icons.assignment_return_outlined,
      trailing: canManage
          ? FilledButton.tonalIcon(
              onPressed: fresh && !busy ? _executeRefund : null,
              icon: const Icon(Icons.assignment_return_outlined),
              label: const Text('Execute refund'),
            )
          : null,
      child: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (loading && data == null) return const LinearProgressIndicator();
    if (error != null && data == null) return firstLoadError(_fetch);
    final refunds = data;
    if (refunds == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) staleBanner(_fetch),
        if (refunds.isEmpty)
          const EmptyState(
            compact: true,
            icon: Icons.assignment_return_outlined,
            title: 'No refund executions',
            message:
                'Refund executions against paid orders will '
                'appear here.',
          )
        else
          for (final refund in refunds) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.assignment_return_outlined),
              title: Text(
                '${Fmt.humanize(refund.provider)} · '
                '${Fmt.moneyMinor(refund.amountMinor, currency: refund.currency)}',
              ),
              subtitle: Text(
                [
                  if (refund.orderId != null) 'order ${refund.orderId}',
                  if (refund.reason != null) refund.reason!,
                  Fmt.dateTime(refund.createdAt),
                  if (refund.lastError != null) refund.lastError!,
                ].join('\n'),
              ),
              isThreeLine: true,
              trailing: StatusChip(status: refund.status),
            ),
          ],
      ],
    );
  }

  Future<void> _executeRefund() async {
    final orderId = TextEditingController();
    final amount = TextEditingController();
    final reason = TextEditingController();
    // One idempotency key for this dialog: a retry after a
    // refusal or step-up replays the same execution instead of
    // refunding twice.
    final idempotencyKey =
        'app-refund-${DateTime.now().microsecondsSinceEpoch}';
    RefundExecutionResult? outcome;
    final confirmed = await showAdminFormDialog(
      context,
      title: 'Execute refund',
      submitLabel: 'Execute refund',
      destructive: true,
      onDispose: () {
        orderId.dispose();
        amount.dispose();
        reason.dispose();
      },
      builder: () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Refund a paid LeadTend order through its provider. '
            'Crypto refunds are recorded as manual_required and '
            'sent from the payout wallet by the operator — they '
            'are never faked as executed.',
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('refund-order-id'),
            controller: orderId,
            decoration: const InputDecoration(labelText: 'Order ID'),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('refund-amount-minor'),
            controller: amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Amount in minor units (optional)',
              hintText: 'Blank refunds the full remaining amount',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('refund-reason'),
            controller: reason,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'Reason'),
          ),
        ],
      ),
      onSubmit: () async {
        final order = orderId.text.trim();
        final reasonText = reason.text.trim();
        final amountText = amount.text.trim();
        final amountMinor = amountText.isEmpty
            ? null
            : int.tryParse(amountText);
        if (order.isEmpty) {
          return const ValidationFailure('Order ID is required.');
        }
        if (reasonText.isEmpty) {
          return const ValidationFailure('Reason is required.');
        }
        if (amountText.isNotEmpty &&
            (amountMinor == null || amountMinor <= 0)) {
          return const ValidationFailure(
            'Amount must be a positive whole number of minor units.',
          );
        }
        final result = await _withStepUp(
          context,
          ref,
          () => ref
              .read(operationsRepositoryProvider)
              .executeRefund(
                RefundExecutionInput(
                  orderId: order,
                  amountMinor: amountMinor,
                  reason: reasonText,
                  idempotencyKey: idempotencyKey,
                ),
              ),
        );
        return result.fold((value) {
          outcome = value;
          return null;
        }, (failure) => failure);
      },
    );
    if (!confirmed || !mounted) return;
    final result = outcome;
    await _fetch();
    if (!mounted) return;
    if (result != null) {
      final refund = result.refund;
      showSnack(
        context,
        'Refund for order ${refund.orderId ?? ''} '
        '${result.replayed ? 'already existed' : 'recorded'}: '
        '${refund.status ?? 'unknown status'}'
        '${result.confirmation == null ? '' : '. ${result.confirmation}'}',
      );
    }
  }
}

// ---------------------------------------------------------------------
// Billing-notice dispatch
// ---------------------------------------------------------------------

/// Dispatches due billing notices from the durable outbox
/// (`POST /payments/checkout/notices/dispatch`,
/// payments.manage + platform admin + fresh step-up, no
/// request body). Rendered by the parent only once the
/// platform-admin checkout ledger has loaded, like the
/// catalog/refund sections, so a refused role sees one honest
/// error. There is no read endpoint: nothing is fetched on
/// render, the outcome counts are live-only and never cached,
/// and view-only staff cannot dispatch.
class BillingNoticeDispatchSection extends ConsumerStatefulWidget {
  const BillingNoticeDispatchSection({super.key, required this.epoch});

  /// Bumped by the parent on pull-to-refresh. Dispatch has no
  /// read to reload; the last outcome stays as reported.
  final int epoch;

  @override
  ConsumerState<BillingNoticeDispatchSection> createState() =>
      _BillingNoticeDispatchSectionState();
}

class _BillingNoticeDispatchSectionState
    extends ConsumerState<BillingNoticeDispatchSection> {
  BillingNoticeDispatchOutcome? _outcome;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.paymentsView)) {
      return const SectionCard(
        title: 'Billing notices',
        icon: Icons.mark_email_read_outlined,
        child: Text(
          'Dispatching billing notices needs the payments.view '
          'permission to see this section. Nothing was loaded '
          'and nothing was dispatched.',
        ),
      );
    }
    final canManage = caps.has(Perm.paymentsManage);
    final outcome = _outcome;
    return SectionCard(
      title: 'Billing notices',
      subtitle:
          'Due billing notices waiting in the durable outbox. '
          'Platform-admin only; dispatch claims at most 50 due '
          'notices server-side.',
      icon: Icons.mark_email_read_outlined,
      trailing: canManage
          ? FilledButton.tonalIcon(
              onPressed: _busy ? null : _dispatch,
              icon: const Icon(Icons.send_outlined),
              label: const Text('Dispatch notices'),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canManage)
            const Text(
              'You can view payments, but dispatching billing '
              'notices needs the payments.manage permission.',
            )
          else if (outcome == null)
            const Text(
              'No dispatch run yet in this session. Dispatch '
              'sends due notices through the durable outbox; '
              'claim leases stop duplicates.',
            )
          else ...[
            Text(_dispatchOutcomeLine(outcome)),
            if (outcome.notConfigured > 0) ...[
              const SizedBox(height: 8),
              const Text(
                'SMTP is not configured for those notices: they '
                'stay queued in the outbox and were not sent.',
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _dispatch() async {
    setState(() => _busy = true);
    BillingNoticeDispatchOutcome? outcome;
    final confirmed = await showAdminFormDialog(
      context,
      title: 'Dispatch billing notices',
      submitLabel: 'Dispatch notices',
      builder: () => const Text(
        'Dispatch due billing notices now through the durable '
        'outbox (at most 50, claimed with leases so nothing is '
        'sent twice). If SMTP is not configured, those notices '
        'stay queued and are reported as not_configured — '
        'never as sent.',
      ),
      onSubmit: () async {
        final result = await _withStepUp(
          context,
          ref,
          () => ref.read(operationsRepositoryProvider).dispatchBillingNotices(),
        );
        return result.fold((value) {
          outcome = value;
          return null;
        }, (failure) => failure);
      },
    );
    if (!mounted) return;
    if (!confirmed) {
      setState(() => _busy = false);
      return;
    }
    final result = outcome;
    if (result == null) {
      setState(() => _busy = false);
      return;
    }
    setState(() {
      _busy = false;
      _outcome = result;
    });
    showSnack(context, 'Billing notices: ${_dispatchOutcomeLine(result)}');
  }
}

String _dispatchOutcomeLine(BillingNoticeDispatchOutcome outcome) =>
    'claimed ${outcome.claimed}, sent ${outcome.sent}, '
    'failed ${outcome.failed}, '
    'not_configured ${outcome.notConfigured}, dead ${outcome.dead}';
