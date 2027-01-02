import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_ai/domain/entities/ai.dart';
import 'package:leadtend_app/features/crm_ai/presentation/controllers/ai_controller.dart';
import 'package:material_ui/material_ui.dart';

/// AI token budget tab: `GET /ai/budget`
/// (`ai.usage.view`) and full-replacement `PUT /ai/budget`
/// (`ai.budgets.manage` + fresh step-up, prompted and retried
/// once). Without the view key nothing is fetched — a
/// manage-only session sees an honest notice and never edits
/// blind. Null caps are uncapped; null reported cost is
/// unknown, never $0. Figures are live-only, never cached, and
/// the tab refreshes only after server confirmation.
class AiBudgetTab extends ConsumerStatefulWidget {
  const AiBudgetTab({super.key});

  @override
  ConsumerState<AiBudgetTab> createState() => _AiBudgetTabState();
}

class _AiBudgetTabState extends ConsumerState<AiBudgetTab> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.aiUsageView)) {
      // Tabs sit in a SliverPadding in AiPage, so every branch of
      // this tab must return a sliver, never a box.
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: EmptyState(
            icon: Icons.lock_outline,
            title: 'Budget not visible',
            message:
                'Viewing the AI budget needs the ai.usage.view '
                'permission. Nothing was loaded, and the budget is '
                'never edited without seeing its current state.',
          ),
        ),
      );
    }
    final budget = ref.watch(aiBudgetProvider);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: budget.when(
          loading: () => const LoadingState(label: 'Loading AI budget…'),
          error: (error, _) => ErrorState(
            failure: aiFailure(error),
            onRetry: () => ref.invalidate(aiBudgetProvider),
          ),
          data: (data) =>
              _content(context, data, caps.has(Perm.aiBudgetsManage)),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, AiBudget data, bool canManage) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (canManage)
              FilledButton.icon(
                key: const Key('ai-budget-edit'),
                onPressed: _busy ? null : () => _edit(data),
                icon: const Icon(Icons.tune_outlined),
                label: const Text('Edit budget'),
              ),
            OutlinedButton.icon(
              onPressed: () => ref.invalidate(aiBudgetProvider),
              icon: const Icon(Icons.refresh_outlined),
              label: const Text('Refresh'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (!data.enabled)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: NoticeBanner(
              message:
                  'AI is switched off for this workspace: every AI '
                  'call is refused until the budget is re-enabled.',
            ),
          ),
        if (!data.configured)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: NoticeBanner(
              message:
                  'No workspace budget is configured yet; the '
                  'server defaults below are what currently apply.',
            ),
          ),
        SectionCard(
          title: 'Caps (UTC day / month)',
          child: Column(
            children: [
              _row(context, 'Daily token cap', _cap(data.dailyTokenCap)),
              _row(context, 'Monthly token cap', _cap(data.monthlyTokenCap)),
              _row(
                context,
                'Effective daily cap',
                _cap(data.effectiveDailyTokenCap),
              ),
              _row(
                context,
                'Effective monthly cap',
                _cap(data.effectiveMonthlyTokenCap),
              ),
              _row(
                context,
                'Daily cost cap',
                _costCap(data.dailyCostCapMicros),
              ),
              _row(
                context,
                'Monthly cost cap',
                _costCap(data.monthlyCostCapMicros),
              ),
              _row(
                context,
                'Fallback models',
                data.fallbackModels.isEmpty
                    ? 'None'
                    : data.fallbackModels.join(', '),
              ),
              _row(
                context,
                'Max fallback attempts',
                data.maxFallbackAttempts?.toString() ?? 'Unknown',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Recorded usage',
          child: Column(
            children: [
              _row(context, 'Tokens today', _num(data.dailyTokensUsed)),
              _row(
                context,
                'Tokens remaining today',
                data.dailyTokensRemaining == null
                    ? 'Uncapped or unknown'
                    : _num(data.dailyTokensRemaining),
              ),
              _row(context, 'Tokens this month', _num(data.monthlyTokensUsed)),
              _row(
                context,
                'Tokens remaining this month',
                data.monthlyTokensRemaining == null
                    ? 'Uncapped or unknown'
                    : _num(data.monthlyTokensRemaining),
              ),
              _row(context, 'Reported cost today', _cost(data.dailyCostMicros)),
              _row(
                context,
                'Reported cost this month',
                _cost(data.monthlyCostMicros),
              ),
              _row(
                context,
                'Blocked attempts today',
                _num(data.blockedAttemptsToday),
              ),
              _row(
                context,
                'Blocked attempts this month',
                _num(data.blockedAttemptsThisMonth),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Guardrails today',
          child: Column(
            children: [
              _row(
                context,
                'Injection flagged',
                _num(data.injectionFlaggedToday),
              ),
              _row(context, 'PII redactions', _num(data.piiRedactionsToday)),
              _row(context, 'Output rejected', _num(data.outputRejectedToday)),
              _row(context, 'Fallback used', _num(data.fallbackUsedToday)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Usage by operation (this month)',
          child: data.byOperationThisMonth.isEmpty
              ? const Text('No AI usage recorded this month.')
              : Column(
                  children: [
                    for (final op in data.byOperationThisMonth)
                      _row(
                        context,
                        op.operation ?? 'Unknown operation',
                        '${_num(op.calls)} calls · ${_num(op.tokens)} '
                        'tokens · ${_num(op.blocked)} blocked',
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Recent guardrail decisions',
          child: data.recentDecisions.isEmpty
              ? const Text('No guardrail decisions recorded.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final decision in data.recentDecisions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${decision.decision ?? 'Unknown decision'}'
                              '${decision.operation == null ? '' : ' · ${decision.operation}'}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            if (decision.detail != null) Text(decision.detail!),
                            Text(
                              [
                                if (decision.model != null) decision.model!,
                                if (decision.signals.isNotEmpty)
                                  decision.signals.join(', '),
                                if (decision.createdAt != null)
                                  Fmt.dateTime(decision.createdAt),
                              ].join(' · '),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _edit(AiBudget current) async {
    final input = await showDialog<AiBudgetInput>(
      context: context,
      builder: (_) => _EditBudgetDialog(current: current),
    );
    if (input == null || !mounted) return;
    setState(() => _busy = true);
    final repo = ref.read(aiRepositoryProvider);
    final result = await _withStepUp(() => repo.updateBudget(input));
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((_) {
      ref.invalidate(aiBudgetProvider);
      showSnack(context, 'AI budget updated.');
    }, (failure) => showSnack(context, failure.message));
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

Widget _row(BuildContext context, String label, String value) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(value, style: theme.textTheme.titleSmall),
        ),
      ],
    ),
  );
}

String _num(int? value) => value == null ? 'Unknown' : Fmt.compact(value);
String _cap(int? value) => value == null ? 'Uncapped' : Fmt.compact(value);
String _costCap(int? micros) => micros == null ? 'Uncapped' : _cost(micros);

/// Provider-reported cost: null is "not reported", never $0.
String _cost(int? micros) {
  if (micros == null) return 'Not reported';
  final dollars = micros / 1000000;
  return '\$${dollars.toStringAsFixed(dollars < 1 ? 4 : 2)}';
}

class _EditBudgetDialog extends StatefulWidget {
  const _EditBudgetDialog({required this.current});
  final AiBudget current;

  @override
  State<_EditBudgetDialog> createState() => _EditBudgetDialogState();
}

class _EditBudgetDialogState extends State<_EditBudgetDialog> {
  late bool _enabled = widget.current.enabled;
  late final _dailyTokens = TextEditingController(
    text: widget.current.dailyTokenCap?.toString() ?? '',
  );
  late final _monthlyTokens = TextEditingController(
    text: widget.current.monthlyTokenCap?.toString() ?? '',
  );
  late final _dailyCost = TextEditingController(
    text: widget.current.dailyCostCapMicros?.toString() ?? '',
  );
  late final _monthlyCost = TextEditingController(
    text: widget.current.monthlyCostCapMicros?.toString() ?? '',
  );
  late final _fallbacks = TextEditingController(
    text: widget.current.fallbackModels.join(', '),
  );
  // Null when the server omitted the value: saving then needs
  // an explicit choice, never a silent default of 0.
  late int? _attempts = widget.current.maxFallbackAttempts;
  String? _error;

  @override
  void dispose() {
    _dailyTokens.dispose();
    _monthlyTokens.dispose();
    _dailyCost.dispose();
    _monthlyCost.dispose();
    _fallbacks.dispose();
    super.dispose();
  }

  int? _parseCap(TextEditingController controller, String label, int max) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    final value = int.tryParse(text);
    if (value == null || value < 1 || value > max) {
      throw FormatException('$label must be empty (uncapped) or 1–$max.');
    }
    return value;
  }

  void _save() {
    try {
      final models = _fallbacks.text
          .split(',')
          .map((m) => m.trim())
          .where((m) => m.isNotEmpty)
          .toList();
      if (models.length > 4) {
        throw const FormatException('At most 4 fallback models.');
      }
      if (models.toSet().length != models.length) {
        throw const FormatException('Fallback models must not repeat.');
      }
      final attempts = _attempts;
      if (attempts == null) {
        throw const FormatException(
          'Max fallback attempts is unknown from the server; '
          'choose a value explicitly before saving.',
        );
      }
      if (attempts > 0 && models.isEmpty) {
        throw const FormatException(
          'Fallback attempts need at least one fallback model.',
        );
      }
      Navigator.pop(
        context,
        AiBudgetInput(
          enabled: _enabled,
          dailyTokenCap: _parseCap(_dailyTokens, 'Daily token cap', 1000000000),
          monthlyTokenCap: _parseCap(
            _monthlyTokens,
            'Monthly token cap',
            1000000000,
          ),
          dailyCostCapMicros: _parseCap(
            _dailyCost,
            'Daily cost cap',
            1000000000000,
          ),
          monthlyCostCapMicros: _parseCap(
            _monthlyCost,
            'Monthly cost cap',
            1000000000000,
          ),
          fallbackModels: models,
          maxFallbackAttempts: attempts,
        ),
      );
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    Key? key,
    TextInputType keyboard = TextInputType.number,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: key,
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        helperText: 'Empty = uncapped',
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit AI budget'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              key: const Key('ai-budget-enabled'),
              contentPadding: EdgeInsets.zero,
              title: const Text('AI enabled for this workspace'),
              subtitle: const Text('Off refuses every AI call (kill switch).'),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
            const SizedBox(height: 8),
            _field(
              _dailyTokens,
              'Daily token cap',
              key: const Key('ai-budget-daily-tokens'),
            ),
            _field(_monthlyTokens, 'Monthly token cap'),
            _field(_dailyCost, 'Daily cost cap (micro-USD)'),
            _field(_monthlyCost, 'Monthly cost cap (micro-USD)'),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                key: const Key('ai-budget-fallbacks'),
                controller: _fallbacks,
                decoration: const InputDecoration(
                  labelText: 'Fallback models (comma-separated, max 4)',
                ),
              ),
            ),
            DropdownButtonFormField<int>(
              key: const Key('ai-budget-attempts'),
              // The unknown-value hint is long; without expansion
              // its row overflows the dialog at large text sizes.
              isExpanded: true,
              initialValue: _attempts,
              hint: const Text('Unknown — choose explicitly'),
              decoration: const InputDecoration(
                labelText: 'Max fallback attempts',
              ),
              items: [
                for (var i = 0; i <= 3; i++)
                  DropdownMenuItem(value: i, child: Text('$i')),
              ],
              onChanged: (v) => setState(() => _attempts = v),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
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
          key: const Key('ai-budget-save'),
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
            'Changing the AI budget needs a fresh confirmation. '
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
