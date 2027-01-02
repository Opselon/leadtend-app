import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/workspace_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/record_detail_dialog.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Accounting: the customer's own income/expense entries with
/// server summaries (per currency), by-category and by-month charts.
/// Add/edit/delete with validated forms. No on-device cache.
class AccountingPage extends ConsumerStatefulWidget {
  const AccountingPage({super.key});

  @override
  ConsumerState<AccountingPage> createState() => _AccountingPageState();
}

class _AccountingPageState extends ConsumerState<AccountingPage> {
  EntryKind? _kind;
  String _query = '';

  AccountingFilter get _filter => (kind: _kind, query: _query.trim());

  void _refresh() {
    ref.invalidate(accountingEntriesProvider);
    ref.invalidate(accountingSummaryProvider);
    ref.invalidate(customerKpisProvider);
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(accountingEntriesProvider(_filter));
    final summary = ref.watch(accountingSummaryProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(null),
        icon: const Icon(Icons.add),
        label: const Text('Add entry'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(
              child: PageHeader(
                title: 'Accounting',
                subtitle: 'Your income and expenses, in your own books',
              ),
            ),
            SliverToBoxAdapter(
              child: PageBody(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      summary.when(
                        loading: () =>
                            const SkeletonList(rows: 2, shrinkWrap: true),
                        error: (error, _) => WorkspaceUnavailable(
                          section: 'Accounting',
                          failure: asFailure(
                            error,
                            'Could not load accounting.',
                          ),
                          onRetry: _refresh,
                        ),
                        data: (summaries) =>
                            _SummarySection(summaries: summaries),
                      ),
                      const SizedBox(height: 16),
                      SearchField(
                        hint: 'Search entries…',
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          ChoiceChip(
                            label: const Text('All'),
                            selected: _kind == null,
                            onSelected: (_) => setState(() => _kind = null),
                          ),
                          ChoiceChip(
                            label: const Text('Income'),
                            selected: _kind == EntryKind.income,
                            onSelected: (_) =>
                                setState(() => _kind = EntryKind.income),
                          ),
                          ChoiceChip(
                            label: const Text('Expenses'),
                            selected: _kind == EntryKind.expense,
                            onSelected: (_) =>
                                setState(() => _kind = EntryKind.expense),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
            entries.when(
              loading: () => const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: SkeletonList(rows: 4, shrinkWrap: true),
                ),
              ),
              error: (error, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: WorkspaceUnavailable(
                    section: 'Accounting entries',
                    failure: asFailure(error, 'Could not load entries.'),
                    onRetry: _refresh,
                  ),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                      child: EmptyState(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'No entries yet',
                        message:
                            'Add your first income or expense and your '
                            'summaries and KPIs will build from it.',
                        action: FilledButton.icon(
                          onPressed: () => _openEditor(null),
                          icon: const Icon(Icons.add),
                          label: const Text('Add entry'),
                        ),
                      ),
                    ),
                  );
                }
                final width = MediaQuery.sizeOf(context).width;
                final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, 96),
                  sliver: SliverList.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) => _EntryTile(
                      entry: items[i],
                      onTap: () => _openDetail(items[i]),
                      onEdit: () => _openEditor(items[i]),
                      onDelete: () => _delete(items[i]),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Tap a row: fresh single-record detail, gated on the exact
  /// `customer.accounting.view` key (no key = zero fetch).
  Future<void> _openDetail(AccountingEntry entry) async {
    if (!ref.read(capabilitiesProvider).has(Perm.customerAccountingView)) {
      return;
    }
    ref.invalidate(accountingEntryDetailProvider(entry.id));
    final AccountingEntry fresh;
    try {
      fresh = await ref.read(accountingEntryDetailProvider(entry.id).future);
    } on Object catch (error) {
      if (!mounted) return;
      await showRecordRefusalDialog(
        context,
        title: 'Entry details',
        message: asFailure(error, 'Could not load entry.').message,
      );
      return;
    }
    if (!mounted) return;
    await showRecordDetailDialog(
      context,
      title: 'Entry details',
      lines: [
        ('Kind', Fmt.humanize(fresh.kind.wire)),
        ('Category', fresh.category ?? '—'),
        ('Amount', Fmt.moneyMinor(fresh.amountMinor, currency: fresh.currency)),
        ('Description', fresh.description ?? '—'),
        ('Occurred on', fresh.occurredOn ?? '—'),
        ('Created', fresh.createdAt?.toIso8601String() ?? '—'),
        ('Updated', fresh.updatedAt?.toIso8601String() ?? '—'),
      ],
    );
  }

  Future<void> _openEditor(AccountingEntry? entry) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AccountingEntryForm(entry: entry),
    );
    if (saved == true) _refresh();
  }

  Future<void> _delete(AccountingEntry entry) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete entry?',
      message:
          'This ${entry.kind.wire} entry will be removed from your '
          'books. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final result = await ref
        .read(customerWorkspaceRepositoryProvider)
        .deleteAccountingEntry(entry.id);
    if (!mounted) return;
    result.fold((_) {
      showSnack(context, 'Entry deleted');
      _refresh();
    }, (failure) => showSnack(context, failure.message));
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.summaries});
  final List<AccountingSummary> summaries;

  @override
  Widget build(BuildContext context) {
    if (summaries.isEmpty) {
      return const SectionCard(
        title: 'Summary',
        child: Text(
          'Totals appear here once you add entries. '
          'Each currency is summarized separately.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < summaries.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          _SummaryCard(summary: summaries[i]),
        ],
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});
  final AccountingSummary summary;

  String _money(int? minor) =>
      Fmt.moneyMinor(minor, currency: summary.currency);

  @override
  Widget build(BuildContext context) {
    final income = [
      for (final row in summary.byCategory)
        if (row.kind == EntryKind.income && (row.totalMinor ?? 0) > 0) row,
    ];
    final expense = [
      for (final row in summary.byCategory)
        if (row.kind == EntryKind.expense && (row.totalMinor ?? 0) > 0) row,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiGrid(
          cards: [
            KpiCard(
              label: 'Income (${summary.currency})',
              value: _money(summary.totalIncomeMinor),
              icon: Icons.trending_up_outlined,
            ),
            KpiCard(
              label: 'Expenses (${summary.currency})',
              value: _money(summary.totalExpenseMinor),
              icon: Icons.trending_down_outlined,
            ),
            KpiCard(
              label: 'Net (${summary.currency})',
              value: _money(summary.netMinor),
              icon: Icons.savings_outlined,
            ),
          ],
        ),
        if (summary.byMonth.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Net by month (${summary.currency})',
            child: BarChart(
              points: [
                for (final month in summary.byMonth)
                  BarPoint(
                    label: month.month,
                    value: (month.netMinor ?? 0) / 100,
                  ),
              ],
              valueFormatter: (v) => Fmt.moneyUsd(v.round()),
            ),
          ),
        ],
        if (income.isNotEmpty || expense.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'By category (${summary.currency})',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (income.isNotEmpty) ...[
                  Text('Income', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  RankedBars(
                    slices: [
                      for (final row in income)
                        ChartSlice(
                          label: row.category,
                          value: (row.totalMinor ?? 0) / 100,
                        ),
                    ],
                  ),
                ],
                if (expense.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Expenses',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  RankedBars(
                    slices: [
                      for (final row in expense)
                        ChartSlice(
                          label: row.category,
                          value: (row.totalMinor ?? 0) / 100,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.entry,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });
  final AccountingEntry entry;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final income = entry.kind == EntryKind.income;
    // Column layout like the inventory tile: a ListTile trailing
    // row (amount + edit + delete) squeezes the title to a few
    // dp on a 360dp phone, wrapping it one character per line.
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(LtRadius.control),
                    ),
                    child: Icon(
                      income ? Icons.arrow_downward : Icons.arrow_upward,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.category ?? Fmt.humanize(entry.kind.wire),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          [
                            if (entry.description != null) entry.description!,
                            Fmt.date(entry.occurredDate),
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${income ? '+' : '−'}'
                    '${Fmt.moneyMinor(entry.amountMinor, currency: entry.currency)}',
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Add/edit accounting entry (kind, category, amount, currency,
/// date, description) with validation.
class AccountingEntryForm extends ConsumerStatefulWidget {
  const AccountingEntryForm({super.key, this.entry});
  final AccountingEntry? entry;

  @override
  ConsumerState<AccountingEntryForm> createState() =>
      _AccountingEntryFormState();
}

class _AccountingEntryFormState extends ConsumerState<AccountingEntryForm> {
  final _formKey = GlobalKey<FormState>();
  late EntryKind _kind;
  late final TextEditingController _category;
  late final TextEditingController _amount;
  late final TextEditingController _currency;
  late final TextEditingController _description;
  late String _occurredOn;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _kind = e?.kind ?? EntryKind.income;
    _category = TextEditingController(text: e?.category ?? '');
    _amount = TextEditingController(text: minorToInput(e?.amountMinor));
    _currency = TextEditingController(text: e?.currency ?? 'USD');
    _description = TextEditingController(text: e?.description ?? '');
    _occurredOn = e?.occurredOn ?? wireDate(DateTime.now());
  }

  @override
  void dispose() {
    _category.dispose();
    _amount.dispose();
    _currency.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = AccountingEntryDraft(
      kind: _kind,
      category: _category.text.trim(),
      amountMinor: parseMoneyToMinor(_amount.text)!,
      currency: _currency.text.trim().toUpperCase(),
      occurredOn: _occurredOn,
      description: _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
    );
    final repo = ref.read(customerWorkspaceRepositoryProvider);
    final result = widget.entry == null
        ? await repo.createAccountingEntry(draft)
        : await repo.updateAccountingEntry(widget.entry!.id, draft);
    if (!mounted) return;
    result.fold(
      (_) {
        showSnack(
          context,
          widget.entry == null ? 'Entry added' : 'Entry updated',
        );
        Navigator.of(context).pop(true);
      },
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(
              widget.entry == null ? 'Add entry' : 'Edit entry',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 16),
            ],
            SegmentedButton<EntryKind>(
              segments: const [
                ButtonSegment(
                  value: EntryKind.income,
                  label: Text('Income'),
                  icon: Icon(Icons.arrow_downward),
                ),
                ButtonSegment(
                  value: EntryKind.expense,
                  label: Text('Expense'),
                  icon: Icon(Icons.arrow_upward),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (selection) =>
                  setState(() => _kind = selection.first),
            ),
            const SizedBox(height: 16),
            WorkspaceField(
              controller: _category,
              label: 'Category *',
              hint: 'e.g. Sales, Rent, Ads',
              validator: (v) => requiredField(v, 'Category'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: WorkspaceField(
                    controller: _amount,
                    label: 'Amount *',
                    hint: '1250.75',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) => moneyField(v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WorkspaceField(
                    controller: _currency,
                    label: 'Currency *',
                    hint: 'USD',
                    validator: currencyField,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DateField(
              label: 'Date',
              value: _occurredOn,
              onChanged: (value) =>
                  setState(() => _occurredOn = value ?? _occurredOn),
            ),
            const SizedBox(height: 12),
            WorkspaceField(
              controller: _description,
              label: 'Description',
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving…' : 'Save entry'),
            ),
          ],
        ),
      ),
    );
  }
}
