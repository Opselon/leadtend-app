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

/// Marketing: the customer's own campaigns with server-computed
/// CPL / conversion / ROI (null renders "—", never a guessed
/// number), summary totals and by-channel breakdown.
class MarketingPage extends ConsumerStatefulWidget {
  const MarketingPage({super.key});

  @override
  ConsumerState<MarketingPage> createState() => _MarketingPageState();
}

class _MarketingPageState extends ConsumerState<MarketingPage> {
  String _query = '';
  String? _status;

  CampaignFilter get _filter => (status: _status, query: _query.trim());

  void _refresh() {
    ref.invalidate(campaignsProvider);
    ref.invalidate(marketingSummaryProvider);
    ref.invalidate(customerKpisProvider);
  }

  @override
  Widget build(BuildContext context) {
    final campaigns = ref.watch(campaignsProvider(_filter));
    final summary = ref.watch(marketingSummaryProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(null),
        icon: const Icon(Icons.add),
        label: const Text('Add campaign'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(
              child: PageHeader(
                title: 'Marketing',
                subtitle: 'Your campaigns and what they return',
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
                          section: 'Marketing',
                          failure: asFailure(
                            error,
                            'Could not load marketing.',
                          ),
                          onRetry: _refresh,
                        ),
                        data: (data) => _SummarySection(summary: data),
                      ),
                      const SizedBox(height: 16),
                      SearchField(
                        hint: 'Search campaigns…',
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          ChoiceChip(
                            label: const Text('All'),
                            selected: _status == null,
                            onSelected: (_) => setState(() => _status = null),
                          ),
                          for (final status in const [
                            'active',
                            'paused',
                            'completed',
                            'draft',
                          ])
                            ChoiceChip(
                              label: Text(Fmt.humanize(status)),
                              selected: _status == status,
                              onSelected: (_) =>
                                  setState(() => _status = status),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
            campaigns.when(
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
                    section: 'Campaigns',
                    failure: asFailure(error, 'Could not load campaigns.'),
                    onRetry: _refresh,
                  ),
                ),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                      child: EmptyState(
                        icon: Icons.campaign_outlined,
                        title: 'No campaigns yet',
                        message:
                            'Add a campaign with its budget and results; '
                            'cost per lead and ROI are computed for you.',
                        action: FilledButton.icon(
                          onPressed: () => _openEditor(null),
                          icon: const Icon(Icons.add),
                          label: const Text('Add campaign'),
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
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) => _CampaignTile(
                      campaign: list[i],
                      onTap: () => _openDetail(list[i]),
                      onEdit: () => _openEditor(list[i]),
                      onDelete: () => _delete(list[i]),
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
  /// `customer.marketing.view` key (no key = zero fetch).
  Future<void> _openDetail(Campaign campaign) async {
    if (!ref.read(capabilitiesProvider).has(Perm.customerMarketingView)) {
      return;
    }
    ref.invalidate(campaignDetailProvider(campaign.id));
    final Campaign fresh;
    try {
      fresh = await ref.read(campaignDetailProvider(campaign.id).future);
    } on Object catch (error) {
      if (!mounted) return;
      await showRecordRefusalDialog(
        context,
        title: 'Campaign details',
        message: asFailure(error, 'Could not load campaign.').message,
      );
      return;
    }
    if (!mounted) return;
    String money(int? minor) => Fmt.moneyMinor(minor, currency: fresh.currency);
    await showRecordDetailDialog(
      context,
      title: 'Campaign details',
      lines: [
        ('Name', fresh.name),
        ('Channel', fresh.channel ?? '—'),
        ('Status', fresh.status ?? '—'),
        ('Budget', money(fresh.budgetMinor)),
        ('Spent', money(fresh.spentMinor)),
        ('Leads', fresh.leadsCount?.toString() ?? '—'),
        ('Conversions', fresh.conversionsCount?.toString() ?? '—'),
        ('Revenue', money(fresh.revenueMinor)),
        ('Cost / lead', money(fresh.cplMinor)),
        (
          'Conversion rate',
          fresh.conversionRate == null
              ? '—'
              : Fmt.percent(
                  fresh.conversionRate! <= 1
                      ? fresh.conversionRate! * 100
                      : fresh.conversionRate,
                ),
        ),
        ('ROI', Fmt.percent(fresh.roiPercent)),
        ('Starts on', fresh.startsOn ?? '—'),
        ('Ends on', fresh.endsOn ?? '—'),
        ('Notes', fresh.notes ?? '—'),
      ],
    );
  }

  Future<void> _openEditor(Campaign? campaign) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CampaignForm(campaign: campaign),
    );
    if (saved == true) _refresh();
  }

  Future<void> _delete(Campaign campaign) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete campaign?',
      message: '"${campaign.name}" will be removed. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final result = await ref
        .read(customerWorkspaceRepositoryProvider)
        .deleteCampaign(campaign.id);
    if (!mounted) return;
    result.fold((_) {
      showSnack(context, 'Campaign deleted');
      _refresh();
    }, (failure) => showSnack(context, failure.message));
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.summary});
  final MarketingSummary summary;

  String _money(int? minor) =>
      Fmt.moneyMinor(minor, currency: summary.currency);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiGrid(
          cards: [
            KpiCard(
              label: 'Campaigns',
              value: summary.campaignCount?.toString() ?? '—',
              hint: '${summary.activeCampaigns ?? 0} active',
              icon: Icons.campaign_outlined,
            ),
            KpiCard(
              label: 'Total spent',
              value: _money(summary.totalSpentMinor),
              hint: 'Budget ${_money(summary.totalBudgetMinor)}',
              icon: Icons.payments_outlined,
            ),
            KpiCard(
              label: 'Leads',
              value: summary.totalLeads?.toString() ?? '—',
              hint: '${summary.totalConversions ?? 0} conversions',
              icon: Icons.people_outline,
            ),
            KpiCard(
              label: 'Revenue',
              value: _money(summary.totalRevenueMinor),
              icon: Icons.trending_up_outlined,
            ),
          ],
        ),
        if (summary.byChannel.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Spend by channel',
            child: RankedBars(
              slices: [
                for (final channel in summary.byChannel)
                  ChartSlice(
                    label: Fmt.humanize(channel.channel),
                    value: (channel.spentMinor ?? 0) / 100,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CampaignTile extends StatelessWidget {
  const _CampaignTile({
    required this.campaign,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });
  final Campaign campaign;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _money(int? minor) =>
      Fmt.moneyMinor(minor, currency: campaign.currency);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(campaign.name, style: theme.textTheme.titleSmall),
                        Text(
                          [
                            if (campaign.channel != null)
                              Fmt.humanize(campaign.channel),
                            if (campaign.startsOn != null)
                              '${campaign.startsOn} → ${campaign.endsOn ?? '…'}',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (campaign.status != null)
                    StatusChip(status: campaign.status),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _Metric(label: 'Budget', value: _money(campaign.budgetMinor)),
                  _Metric(label: 'Spent', value: _money(campaign.spentMinor)),
                  _Metric(
                    label: 'Leads',
                    value: campaign.leadsCount?.toString() ?? '—',
                  ),
                  _Metric(
                    label: 'Conversions',
                    value: campaign.conversionsCount?.toString() ?? '—',
                  ),
                  _Metric(
                    label: 'Revenue',
                    value: _money(campaign.revenueMinor),
                  ),
                  // Server-computed only: null renders "—".
                  _Metric(
                    label: 'Cost / lead',
                    value: _money(campaign.cplMinor),
                  ),
                  _Metric(
                    label: 'Conversion',
                    value: campaign.conversionRate == null
                        ? '—'
                        : Fmt.percent(
                            campaign.conversionRate! <= 1
                                ? campaign.conversionRate! * 100
                                : campaign.conversionRate,
                          ),
                  ),
                  _Metric(
                    label: 'ROI',
                    value: Fmt.percent(campaign.roiPercent),
                  ),
                ],
              ),
              if (campaign.notes != null) ...[
                const SizedBox(height: 10),
                Text(
                  campaign.notes!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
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

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(value, style: theme.textTheme.titleSmall),
      ],
    );
  }
}

/// Add/edit campaign with validation.
class CampaignForm extends ConsumerStatefulWidget {
  const CampaignForm({super.key, this.campaign});
  final Campaign? campaign;

  @override
  ConsumerState<CampaignForm> createState() => _CampaignFormState();
}

class _CampaignFormState extends ConsumerState<CampaignForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _channel;
  late final TextEditingController _budget;
  late final TextEditingController _spent;
  late final TextEditingController _currency;
  late final TextEditingController _leads;
  late final TextEditingController _conversions;
  late final TextEditingController _revenue;
  late final TextEditingController _notes;
  late String _status;
  String? _startsOn;
  String? _endsOn;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.campaign;
    _name = TextEditingController(text: c?.name ?? '');
    _channel = TextEditingController(text: c?.channel ?? '');
    _budget = TextEditingController(text: minorToInput(c?.budgetMinor));
    _spent = TextEditingController(text: minorToInput(c?.spentMinor));
    _currency = TextEditingController(text: c?.currency ?? 'USD');
    _leads = TextEditingController(text: c?.leadsCount?.toString() ?? '');
    _conversions = TextEditingController(
      text: c?.conversionsCount?.toString() ?? '',
    );
    _revenue = TextEditingController(text: minorToInput(c?.revenueMinor));
    _notes = TextEditingController(text: c?.notes ?? '');
    _status = c?.status ?? 'active';
    _startsOn = c?.startsOn;
    _endsOn = c?.endsOn;
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _channel,
      _budget,
      _spent,
      _currency,
      _leads,
      _conversions,
      _revenue,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _moneyOrNull(TextEditingController c) =>
      c.text.trim().isEmpty ? null : parseMoneyToMinor(c.text);
  int? _intOrNull(TextEditingController c) =>
      c.text.trim().isEmpty ? null : int.tryParse(c.text.trim());

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = CampaignDraft(
      name: _name.text.trim(),
      channel: _channel.text.trim().isEmpty ? null : _channel.text.trim(),
      status: _status,
      budgetMinor: _moneyOrNull(_budget),
      spentMinor: _moneyOrNull(_spent),
      currency: _currency.text.trim().toUpperCase(),
      leadsCount: _intOrNull(_leads),
      conversionsCount: _intOrNull(_conversions),
      revenueMinor: _moneyOrNull(_revenue),
      startsOn: _startsOn,
      endsOn: _endsOn,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    final repo = ref.read(customerWorkspaceRepositoryProvider);
    final result = widget.campaign == null
        ? await repo.createCampaign(draft)
        : await repo.updateCampaign(widget.campaign!.id, draft);
    if (!mounted) return;
    result.fold(
      (_) {
        showSnack(
          context,
          widget.campaign == null ? 'Campaign added' : 'Campaign updated',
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
              widget.campaign == null ? 'Add campaign' : 'Edit campaign',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 16),
            ],
            WorkspaceField(
              controller: _name,
              label: 'Name *',
              validator: (v) => requiredField(v, 'Name'),
            ),
            const SizedBox(height: 12),
            WorkspaceField(
              controller: _channel,
              label: 'Channel',
              hint: 'google_ads, instagram, email…',
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: [
                for (final status in const [
                  'draft',
                  'active',
                  'paused',
                  'completed',
                ])
                  DropdownMenuItem(
                    value: status,
                    child: Text(Fmt.humanize(status)),
                  ),
              ],
              onChanged: (value) => setState(() => _status = value ?? _status),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: WorkspaceField(
                    controller: _budget,
                    label: 'Budget',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) => moneyField(v, required: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WorkspaceField(
                    controller: _spent,
                    label: 'Spent',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) => moneyField(v, required: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WorkspaceField(
                    controller: _currency,
                    label: 'Currency *',
                    validator: currencyField,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: WorkspaceField(
                    controller: _leads,
                    label: 'Leads',
                    keyboardType: TextInputType.number,
                    validator: (v) => intField(v, required: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WorkspaceField(
                    controller: _conversions,
                    label: 'Conversions',
                    keyboardType: TextInputType.number,
                    validator: (v) => intField(v, required: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WorkspaceField(
                    controller: _revenue,
                    label: 'Revenue',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) => moneyField(v, required: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DateField(
                    label: 'Starts',
                    value: _startsOn,
                    clearable: true,
                    onChanged: (value) => setState(() => _startsOn = value),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DateField(
                    label: 'Ends',
                    value: _endsOn,
                    clearable: true,
                    onChanged: (value) => setState(() => _endsOn = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            WorkspaceField(controller: _notes, label: 'Notes', maxLines: 2),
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
              label: Text(_saving ? 'Saving…' : 'Save campaign'),
            ),
          ],
        ),
      ),
    );
  }
}
