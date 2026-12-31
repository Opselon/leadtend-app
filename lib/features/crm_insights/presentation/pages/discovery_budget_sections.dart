import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_insights/domain/entities/insights.dart';
import 'package:material_ui/material_ui.dart';

/// Discovery budget + cost ledger (wave 76): `GET
/// /discovery/budget` and `GET /discovery/cost-ledger`
/// (`discovery.view`), full-replacement `PUT
/// /discovery/budget/{provider}` (`discovery.manage` + fresh
/// step-up, prompted and retried once). Without the view key
/// nothing is fetched — a manage-only session sees an honest
/// notice and never edits blind. Null caps are uncapped; null
/// estimated cost is unknown, never $0. Figures are live-only,
/// never cached, and the budget refreshes only after server
/// confirmation. `POST /discovery/ingest` is deliberately not
/// wired: it is the external runner's scoped-token endpoint,
/// not a session route.
class DiscoveryBudgetSection extends ConsumerStatefulWidget {
  const DiscoveryBudgetSection({super.key, required this.epoch});
  final int epoch;

  @override
  ConsumerState<DiscoveryBudgetSection> createState() =>
      _DiscoveryBudgetSectionState();
}

class _DiscoveryBudgetSectionState
    extends ConsumerState<DiscoveryBudgetSection> {
  DiscoveryBudgetOverview? _data;
  Failure? _error;
  bool _loading = true;
  bool _busy = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(DiscoveryBudgetSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch) _fetch();
  }

  Future<void> _fetch() async {
    // Never fetch without the view key, even though the parent
    // renders this section for a manage-only session.
    if (!ref.read(capabilitiesProvider).has(Perm.discoveryView)) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref.read(insightsRepositoryProvider).discoveryBudget();
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      result.fold((data) => _data = data, (failure) => _error = failure);
    });
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.discoveryView)) {
      // Manage-only: render the honest notice, fetch nothing.
      return const SectionCard(
        title: 'Discovery budgets',
        subtitle: 'Per-provider spend caps and kill switch',
        icon: Icons.account_balance_wallet_outlined,
        child: Text(
          'Viewing discovery budgets needs the discovery.view '
          'permission. Nothing was loaded, and a budget is never '
          'edited without seeing its current state.',
        ),
      );
    }
    if (_loading && _data == null) {
      return const SectionCard(
        title: 'Discovery budgets',
        child: LinearProgressIndicator(),
      );
    }
    if (_error != null && _data == null) {
      return SectionCard(
        title: 'Discovery budgets',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NoticeBanner(message: _error!.message, isError: true),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _fetch,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    // Editing is only allowed from fresh data: while a refresh
    // is in flight or after it failed, the caps on screen may
    // be stale and a full-replacement save could overwrite a
    // newer change made elsewhere.
    final fresh = !_loading && _error == null;
    final canManage = caps.has(Perm.discoveryManage);
    return SectionCard(
      title: 'Discovery budgets',
      subtitle: 'Per-provider spend caps, usage and kill switch (UTC)',
      icon: Icons.account_balance_wallet_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            NoticeBanner(
              message:
                  'Refresh failed: ${_error!.message} Showing the '
                  'last loaded budgets; editing is disabled until '
                  'a fresh load succeeds.',
              isError: true,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _fetch,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (data.providers.isEmpty)
            const Text('No governed discovery providers reported.')
          else
            for (final provider in data.providers) ...[
              _providerBody(context, provider, canManage, fresh),
              const SizedBox(height: 16),
            ],
          _basis(context, data.basis),
        ],
      ),
    );
  }

  Widget _providerBody(
    BuildContext context,
    DiscoveryProviderBudget provider,
    bool canManage,
    bool fresh,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _providerLabel(provider.provider),
                style: theme.textTheme.titleSmall,
              ),
            ),
            if (canManage)
              TextButton.icon(
                key: Key('discovery-budget-edit-${provider.provider}'),
                onPressed: _busy || !provider.canEdit || !fresh
                    ? null
                    : () => _edit(provider),
                icon: const Icon(Icons.tune_outlined, size: 18),
                label: const Text('Edit'),
              ),
          ],
        ),
        if (provider.enabled == false)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: NoticeBanner(
              message:
                  'Switched off for this workspace: every provider '
                  'call is refused until the budget is re-enabled.',
            ),
          ),
        if (provider.configured == false)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: NoticeBanner(
              message:
                  'No workspace budget configured yet; the server '
                  'defaults below are what currently apply.',
            ),
          ),
        if (canManage && !provider.canEdit)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: NoticeBanner(
              message:
                  'The server payload is incomplete, so this '
                  'budget cannot be edited from here.',
            ),
          ),
        _row(context, 'Daily unit cap', _cap(provider.dailyUnitCap)),
        _row(context, 'Monthly unit cap', _cap(provider.monthlyUnitCap)),
        _row(
          context,
          'Effective daily cap',
          _cap(provider.effectiveDailyUnitCap),
        ),
        _row(
          context,
          'Effective monthly cap',
          _cap(provider.effectiveMonthlyUnitCap),
        ),
        _row(context, 'Unit price', _unitPrice(provider.unitCostMicros)),
        _row(context, 'Units today', _num(provider.dailyUnitsUsed)),
        _row(
          context,
          'Units remaining today',
          provider.dailyUnitsRemaining == null
              ? 'Uncapped or unknown'
              : _num(provider.dailyUnitsRemaining),
        ),
        _row(context, 'Units this month', _num(provider.monthlyUnitsUsed)),
        _row(
          context,
          'Units remaining this month',
          provider.monthlyUnitsRemaining == null
              ? 'Uncapped or unknown'
              : _num(provider.monthlyUnitsRemaining),
        ),
        _row(
          context,
          'Estimated cost today',
          _cost(provider.dailyEstimatedCostMicros),
        ),
        _row(
          context,
          'Estimated cost this month',
          _cost(provider.monthlyEstimatedCostMicros),
        ),
        _row(
          context,
          'Unpriced entries this month',
          _num(provider.unpricedEntriesThisMonth),
        ),
        _row(
          context,
          'Blocked attempts today',
          _num(provider.blockedAttemptsToday),
        ),
        _row(
          context,
          'Blocked attempts this month',
          _num(provider.blockedAttemptsThisMonth),
        ),
      ],
    );
  }

  Future<void> _edit(DiscoveryProviderBudget current) async {
    final input = await showDialog<DiscoveryBudgetInput>(
      context: context,
      builder: (_) => _EditDiscoveryBudgetDialog(current: current),
    );
    if (input == null || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(insightsRepositoryProvider);
    final result = await _withStepUp(
      () => repo.updateDiscoveryBudget(current.provider!, input),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (overview) {
        // Refresh only from the server-confirmed overview.
        setState(() => _data = overview);
        showSnack(
          context,
          '${_providerLabel(current.provider)} budget updated.',
        );
      },
      (failure) {
        showSnack(context, failure.message);
        // A transport/server failure is ambiguous: the PUT may
        // have been applied before its response was lost. Mark
        // the on-screen caps stale (edit disabled) and reload;
        // a definitive refusal (validation/forbidden/...) leaves
        // the loaded state fresh.
        if (failure is NetworkFailure ||
            failure is ServerFailure ||
            failure is UnknownFailure) {
          setState(() => _error = failure);
          _fetch();
        }
      },
    );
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
        .read(profileRepositoryProvider)
        .stepUp(password: proof.password, code: proof.code);
    if (!mounted) return false;
    return result.fold((_) => true, (failure) {
      showSnack(context, failure.message);
      return false;
    });
  }
}

/// Append-only discovery cost ledger. Rendered (and fetched)
/// only with `discovery.view` by the parent page.
class DiscoveryCostLedgerSection extends ConsumerStatefulWidget {
  const DiscoveryCostLedgerSection({super.key, required this.epoch});
  final int epoch;

  @override
  ConsumerState<DiscoveryCostLedgerSection> createState() =>
      _DiscoveryCostLedgerSectionState();
}

class _DiscoveryCostLedgerSectionState
    extends ConsumerState<DiscoveryCostLedgerSection> {
  static const _maxLimit = 200;
  DiscoveryCostLedger? _data;
  Failure? _error;
  bool _loading = true;
  int _limit = 50;
  int _shown = 10;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(DiscoveryCostLedgerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch) _fetch();
  }

  Future<void> _fetch({int? limit}) async {
    if (!ref.read(capabilitiesProvider).has(Perm.discoveryView)) return;
    // The limit advances only after a successful fetch, so a
    // failed load-more keeps its retry affordance.
    final target = limit ?? _limit;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref
        .read(insightsRepositoryProvider)
        .discoveryCostLedger(limit: target);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      result.fold((data) {
        _data = data;
        _limit = target;
      }, (failure) => _error = failure);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) {
      return const SectionCard(
        title: 'Discovery cost ledger',
        child: LinearProgressIndicator(),
      );
    }
    if (_error != null && _data == null) {
      return SectionCard(
        title: 'Discovery cost ledger',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NoticeBanner(message: _error!.message, isError: true),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _fetch,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    final shown = _shown.clamp(0, data.entries.length);
    return SectionCard(
      title: 'Discovery cost ledger',
      subtitle: 'Reserved, settled and blocked provider calls',
      icon: Icons.receipt_long_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            NoticeBanner(
              message:
                  'Could not load more entries: ${_error!.message} '
                  'Showing the entries already loaded.',
              isError: true,
            ),
            const SizedBox(height: 12),
          ],
          if (data.perRun.isNotEmpty) ...[
            Text('Cost by discovery run', style: _titleStyle(context)),
            for (final run in data.perRun)
              _row(
                context,
                run.sliceLabel ?? 'Discovery run',
                '${_providerLabel(run.provider)} · ${_num(run.units)} '
                'units · ${_cost(run.estimatedCostMicros)} · '
                '${_num(run.blockedAttempts)} blocked',
              ),
            const SizedBox(height: 12),
          ],
          Text('Recent entries', style: _titleStyle(context)),
          if (data.entries.isEmpty)
            const Text('No cost-ledger entries recorded yet.')
          else ...[
            for (var i = 0; i < shown; i++)
              _entryTile(context, data.entries[i]),
            if (shown < data.entries.length)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _shown += 10),
                  icon: const Icon(Icons.expand_more),
                  label: Text('Show more ($shown of ${data.entries.length})'),
                ),
              )
            else if (data.entries.length >= _limit && _limit < _maxLimit)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('discovery-ledger-load-more'),
                  onPressed: _loading
                      ? null
                      : () {
                          final next = (_limit * 2).clamp(0, _maxLimit);
                          setState(() => _shown = next);
                          _fetch(limit: next);
                        },
                  icon: const Icon(Icons.expand_more),
                  label: const Text('Load more from server'),
                ),
              ),
          ],
          _basis(context, data.basis),
        ],
      ),
    );
  }

  Widget _entryTile(BuildContext context, DiscoveryCostLedgerEntry entry) {
    final blocked = entry.status == 'blocked_budget';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(blocked ? Icons.block_outlined : Icons.payments_outlined),
      title: Text(
        '${_providerLabel(entry.provider)} · '
        '${Fmt.humanize(entry.operation)}',
      ),
      subtitle: Text(
        [
          Fmt.humanize(entry.status),
          if (entry.blockReason != null) Fmt.humanize(entry.blockReason),
          '${_num(entry.units)} units',
          _cost(entry.estimatedCostMicros),
          if (entry.sliceLabel != null) entry.sliceLabel!,
          if (entry.createdAt != null) Fmt.dateTime(entry.createdAt),
        ].join(' · '),
      ),
    );
  }
}

TextStyle? _titleStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleSmall;

Widget _row(BuildContext context, String label, String value) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _basis(BuildContext context, String? basis) {
  if (basis == null) return const SizedBox.shrink();
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      basis,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

String _providerLabel(String? provider) => switch (provider) {
  'google_places' => 'Google Places',
  'geoapify' => 'Geoapify',
  _ => Fmt.humanize(provider),
};

String _num(int? value) => value == null ? 'Unknown' : Fmt.compact(value);
String _cap(int? value) => value == null ? 'Uncapped' : Fmt.compact(value);

/// Estimated cost: null is "not priced", never $0. Sub-dollar
/// amounts keep up to 6 decimals (trimmed to at least 4) so a
/// positive micro-USD price never rounds to a free-looking
/// $0.0000; only an actual zero renders as zero.
String _cost(int? micros) {
  if (micros == null) return 'Not priced';
  final dollars = micros / 1000000;
  if (dollars >= 1) return '\$${dollars.toStringAsFixed(2)}';
  var text = dollars.toStringAsFixed(6);
  while (text.endsWith('0') && text.split('.')[1].length > 4) {
    text = text.substring(0, text.length - 1);
  }
  return '\$$text';
}

String _unitPrice(int? micros) =>
    micros == null ? 'Not priced' : '${_cost(micros)} / unit';

class _EditDiscoveryBudgetDialog extends StatefulWidget {
  const _EditDiscoveryBudgetDialog({required this.current});
  final DiscoveryProviderBudget current;

  @override
  State<_EditDiscoveryBudgetDialog> createState() =>
      _EditDiscoveryBudgetDialogState();
}

class _EditDiscoveryBudgetDialogState
    extends State<_EditDiscoveryBudgetDialog> {
  late bool _enabled = widget.current.enabled ?? true;
  late final _dailyCap = TextEditingController(
    text: widget.current.dailyUnitCap?.toString() ?? '',
  );
  late final _monthlyCap = TextEditingController(
    text: widget.current.monthlyUnitCap?.toString() ?? '',
  );
  late final _unitCost = TextEditingController(
    text: widget.current.unitCostMicros?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _dailyCap.dispose();
    _monthlyCap.dispose();
    _unitCost.dispose();
    super.dispose();
  }

  int? _parseCap(TextEditingController controller, String label) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    final value = int.tryParse(text);
    if (value == null || value < 1 || value > 10000000) {
      throw FormatException(
        '$label must be empty (uncapped) or 1–10000000. '
        'Use the kill switch to stop all spend.',
      );
    }
    return value;
  }

  int? _parseUnitCost() {
    final text = _unitCost.text.trim();
    if (text.isEmpty) return null;
    final value = int.tryParse(text);
    if (value == null || value < 0 || value > 1000000000) {
      throw const FormatException(
        'Unit price must be empty (not priced) or 0–1000000000 '
        'micro-USD.',
      );
    }
    return value;
  }

  void _save() {
    try {
      Navigator.pop(
        context,
        DiscoveryBudgetInput(
          enabled: _enabled,
          dailyUnitCap: _parseCap(_dailyCap, 'Daily unit cap'),
          monthlyUnitCap: _parseCap(_monthlyCap, 'Monthly unit cap'),
          unitCostMicros: _parseUnitCost(),
        ),
      );
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String helper, {
    Key? key,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: key,
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, helperText: helper),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Edit ${_providerLabel(widget.current.provider)} budget'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              key: const Key('discovery-budget-enabled'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Provider enabled for this workspace'),
              subtitle: const Text(
                'Off refuses every provider call (kill switch).',
              ),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
            const SizedBox(height: 8),
            _field(
              _dailyCap,
              'Daily unit cap',
              'Empty = uncapped',
              key: const Key('discovery-budget-daily-cap'),
            ),
            _field(_monthlyCap, 'Monthly unit cap', 'Empty = uncapped'),
            _field(
              _unitCost,
              'Unit price (micro-USD)',
              'Empty = not priced; cost stays unknown',
              key: const Key('discovery-budget-unit-cost'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 4),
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
          key: const Key('discovery-budget-save'),
          onPressed: _save,
          child: const Text('Save budget'),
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
            'Changing a discovery budget needs a fresh '
            'confirmation. Enter your password or your '
            'authenticator code.',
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
