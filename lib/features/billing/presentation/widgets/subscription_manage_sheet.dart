import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';
import 'package:leadtend_app/features/billing/presentation/controllers/billing_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Manage one of the caller's own subscriptions (wave 72):
/// upgrade options, upgrade, plan change (incl. downgrade) and
/// cancel. Permission-gated by the caller: without
/// `customer.billing.view` nothing is fetched; without
/// `customer.billing.manage` options are read-only. Card billing
/// that is not activated yet is shown honestly (server note
/// verbatim, disabled action) — never a fake success; the provider
/// webhook is the confirming record.
class SubscriptionManageSheet extends ConsumerStatefulWidget {
  const SubscriptionManageSheet({
    super.key,
    required this.subscription,
    required this.canView,
    required this.canManage,
  });

  /// Own subscription record from `GET /customer/billing`
  /// (provider, provider_subscription_id, plan_key, status, ...).
  final JsonRecord subscription;
  final bool canView;
  final bool canManage;

  @override
  ConsumerState<SubscriptionManageSheet> createState() =>
      _SubscriptionManageSheetState();
}

class _SubscriptionManageSheetState
    extends ConsumerState<SubscriptionManageSheet> {
  UpgradeOptions? _options;
  Failure? _loadFailure;
  bool _loading = false;
  bool _busy = false;
  String? _actionError;
  SubscriptionActionResult? _result;
  List<PlanTierOption>? _tiers;
  bool _tiersLoading = false;
  String? _tiersError;

  String get _providerId =>
      widget.subscription.fields.str('provider_subscription_id') ?? '';
  String? get _provider => widget.subscription.fields.str('provider');
  String get _status =>
      (widget.subscription.fields.str('status') ?? '').toLowerCase();
  bool get _isPaddle => _provider == 'paddle';
  bool get _ended => _status == 'canceled' || _status == 'cancelled';
  bool get _canAct =>
      widget.canManage && _isPaddle && !_ended && _result == null;

  @override
  void initState() {
    super.initState();
    if (widget.canView && _providerId.isNotEmpty) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailure = null;
    });
    final result = await ref
        .read(billingRepositoryProvider)
        .upgradeOptions(_providerId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _options = result.valueOrNull;
      _loadFailure = result.failureOrNull;
    });
  }

  Future<void> _loadTiers() async {
    final serviceCode = _options?.serviceCode;
    if (serviceCode == null) return;
    setState(() {
      _tiersLoading = true;
      _tiersError = null;
    });
    final result = await ref
        .read(billingRepositoryProvider)
        .servicePlanTiers(serviceCode);
    if (!mounted) return;
    setState(() {
      _tiersLoading = false;
      _tiers = result.valueOrNull;
      _tiersError = result.failureOrNull?.message;
    });
  }

  Future<void> _run(
    Future<Result<SubscriptionActionResult>> Function() action,
  ) async {
    setState(() {
      _busy = true;
      _actionError = null;
    });
    final result = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result.valueOrNull;
      _actionError = result.failureOrNull?.message;
    });
    if (result.isOk) {
      // Refresh only after server confirmation.
      ref.invalidate(billingProvider);
    }
  }

  Future<ProrationMode?> _pickProration({
    required String title,
    required String body,
    required String confirmLabel,
  }) {
    var mode = ProrationMode.nextPeriod;
    return showDialog<ProrationMode>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(body),
              const SizedBox(height: 12),
              RadioGroup<ProrationMode>(
                groupValue: mode,
                onChanged: (value) =>
                    setDialogState(() => mode = value ?? mode),
                child: const Column(
                  children: [
                    RadioListTile<ProrationMode>(
                      value: ProrationMode.nextPeriod,
                      title: Text('From the next billing period'),
                      subtitle: Text('Prorated on the next invoice'),
                    ),
                    RadioListTile<ProrationMode>(
                      value: ProrationMode.immediate,
                      title: Text('Immediately'),
                      subtitle: Text('Prorated and billed now'),
                    ),
                  ],
                ),
              ),
              const Text(
                'The payment provider computes the final amount and '
                'confirms the change by webhook.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(mode),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmUpgrade(UpgradeOption option) async {
    final mode = await _pickProration(
      title: 'Upgrade to ${option.tierName}?',
      body:
          '${Fmt.moneyMinor(option.priceUsd * 100, currency: option.currency)}'
          ' / ${Fmt.humanize(option.billingPeriod).toLowerCase()}'
          '${option.estimatedProratedDueMinor == null ? '' : '\nEstimated prorated amount: '
                    '${Fmt.moneyMinor(option.estimatedProratedDueMinor, currency: option.currency)} '
                    '(estimate only; timing follows your choice below)'}',
      confirmLabel: 'Upgrade',
    );
    if (mode == null || !mounted) return;
    await _run(
      () => ref
          .read(billingRepositoryProvider)
          .upgradeSubscription(
            providerSubscriptionId: _providerId,
            tierKey: option.tierKey,
            proration: mode,
          ),
    );
  }

  Future<void> _confirmPlanChange(PlanTierOption tier) async {
    final serviceCode = _options?.serviceCode;
    if (serviceCode == null) return;
    final mode = await _pickProration(
      title: 'Change to ${tier.name}?',
      body: tier.priceUsd == null
          ? 'The server prices this plan from the catalog.'
          : '${Fmt.moneyMinor(tier.priceUsd! * 100)}'
                ' / ${Fmt.humanize(tier.billingPeriod).toLowerCase()}',
      confirmLabel: 'Change plan',
    );
    if (mode == null || !mounted) return;
    await _run(
      () => ref
          .read(billingRepositoryProvider)
          .changePlan(
            providerSubscriptionId: _providerId,
            serviceCode: serviceCode,
            tierKey: tier.tierKey,
            proration: mode,
          ),
    );
  }

  Future<void> _confirmCancel() async {
    var effective = CancelEffectiveFrom.nextBillingPeriod;
    final periodEnd = widget.subscription.fields.date('current_period_end');
    final picked = await showDialog<CancelEffectiveFrom>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Cancel this subscription?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your LeadTend plan will stop renewing. This cannot '
                'be undone from the app.',
              ),
              const SizedBox(height: 12),
              RadioGroup<CancelEffectiveFrom>(
                groupValue: effective,
                onChanged: (value) =>
                    setDialogState(() => effective = value ?? effective),
                child: Column(
                  children: [
                    RadioListTile<CancelEffectiveFrom>(
                      value: CancelEffectiveFrom.nextBillingPeriod,
                      title: const Text('At the end of the billing period'),
                      subtitle: Text(
                        periodEnd == null
                            ? 'Access continues until the period ends'
                            : 'Access continues until ${Fmt.date(periodEnd)}',
                      ),
                    ),
                    const RadioListTile<CancelEffectiveFrom>(
                      value: CancelEffectiveFrom.immediately,
                      title: Text('Immediately'),
                      subtitle: Text('Access ends now'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Keep subscription'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(effective),
              child: const Text('Cancel subscription'),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await _run(
      () => ref
          .read(billingRepositoryProvider)
          .cancelSubscription(
            providerSubscriptionId: _providerId,
            effectiveFrom: picked,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final options = _options;
    final planKey = widget.subscription.fields.str('plan_key');
    final cancelAt = widget.subscription.fields.date('cancel_at');
    return PopScope(
      canPop: !_busy,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Manage subscription', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                [
                  if (planKey != null) Fmt.humanize(planKey),
                  if (_provider != null) Fmt.humanize(_provider),
                  Fmt.humanize(_status),
                  if (cancelAt != null)
                    'Cancellation scheduled ${Fmt.date(cancelAt)}',
                ].join(' · '),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              if (!widget.canView)
                const Text(
                  'You do not have permission to view billing details.',
                )
              else if (_result != null) ...[
                const Icon(Icons.check_circle_outline, size: 40),
                const SizedBox(height: 8),
                Text(
                  _result!.alreadyCanceled
                      ? 'This subscription was already canceled.'
                      : (_result!.confirmation ??
                            'The server accepted the change; the payment '
                                'provider confirms it by webhook.'),
                ),
                if (_result!.status != null)
                  Text('Status: ${Fmt.humanize(_result!.status)}'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ] else ...[
                if (_actionError != null) ...[
                  Text(
                    _actionError!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_loadFailure != null) ...[
                  Text(
                    _loadFailure!.message,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy ? null : _load,
                    child: const Text('Retry'),
                  ),
                ] else if (options != null) ...[
                  if (options.currentTierKey != null)
                    Text(
                      'Current plan: ${Fmt.humanize(options.currentTierKey)}'
                      '${options.currentPriceUsd == null ? '' : ' · ${Fmt.moneyMinor(options.currentPriceUsd! * 100)}'
                                ' / ${Fmt.humanize(options.billingPeriod).toLowerCase()}'}'
                      '${options.currentPeriodEnd == null ? '' : ' · period ends ${Fmt.date(options.currentPeriodEnd)}'}',
                    ),
                  if (options.note.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(options.note),
                  ],
                  const SizedBox(height: 16),
                  Text('Upgrade', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (options.options.isEmpty)
                    const Text('No higher plan is available for this service.')
                  else
                    for (final option in options.options) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(option.tierName),
                        subtitle: Text(
                          '${Fmt.moneyMinor(option.priceUsd * 100, currency: option.currency)}'
                          ' / ${Fmt.humanize(option.billingPeriod).toLowerCase()}'
                          '${option.estimatedProratedDueMinor == null ? '' : '\nEstimated prorated amount: ${Fmt.moneyMinor(option.estimatedProratedDueMinor, currency: option.currency)} (estimate)'}'
                          '${option.providerReady ? '' : '\nCard billing for this plan is not activated yet.'}',
                        ),
                        trailing: _canAct
                            ? FilledButton(
                                onPressed: _busy || !option.providerReady
                                    ? null
                                    : () => _confirmUpgrade(option),
                                child: const Text('Upgrade'),
                              )
                            : null,
                      ),
                    ],
                  if (widget.canView && !widget.canManage) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'You can view billing, but changing subscriptions '
                      'needs the billing-manage permission.',
                    ),
                  ],
                  if (_canAct && options.serviceCode != null) ...[
                    const SizedBox(height: 16),
                    Text('Change plan', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (_tiers == null)
                      OutlinedButton(
                        onPressed: _busy || _tiersLoading ? null : _loadTiers,
                        child: Text(
                          _tiersLoading
                              ? 'Loading plans…'
                              : 'Show other plans (including downgrades)',
                        ),
                      )
                    else ...[
                      for (final tier in _otherTiers(options))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(tier.name),
                          subtitle: Text(
                            tier.priceUsd == null
                                ? Fmt.humanize(tier.billingPeriod)
                                : '${Fmt.moneyMinor(tier.priceUsd! * 100)}'
                                      ' / ${Fmt.humanize(tier.billingPeriod).toLowerCase()}',
                          ),
                          trailing: OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _confirmPlanChange(tier),
                            child: const Text('Change'),
                          ),
                        ),
                      if (_otherTiers(options).isEmpty)
                        const Text('No other plan in this billing period.'),
                    ],
                    if (_tiersError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _tiersError!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                  ],
                  if (_canAct) ...[
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _confirmCancel,
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Cancel subscription'),
                    ),
                  ],
                  if (!_isPaddle && !_ended) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'This subscription is not a card subscription, so '
                      'it cannot be changed or canceled self-serve; '
                      'contact support if you need help.',
                    ),
                  ],
                ],
                if (_busy) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<PlanTierOption> _otherTiers(UpgradeOptions options) {
    final upgradeKeys = options.options.map((o) => o.tierKey).toSet();
    return (_tiers ?? const <PlanTierOption>[])
        .where(
          (t) =>
              t.tierKey != options.currentTierKey &&
              !upgradeKeys.contains(t.tierKey) &&
              (options.billingPeriod == null ||
                  t.billingPeriod == options.billingPeriod),
        )
        .toList();
  }
}
