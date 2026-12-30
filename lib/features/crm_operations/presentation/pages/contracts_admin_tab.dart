import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Staff contracts (wave 41): completes the contracts group
/// (list 1/3 from wave 40 + create + patch = 3/3).
///
/// The tab renders — and fetches — only with `contracts.view`;
/// create/edit need `contracts.manage`. Values are whole USD.
/// Nothing is cached: mutations refresh after server confirmation.
/// Clearing a field back to null is not offered (patch omits nulls).
class ContractsAdminTab extends ConsumerStatefulWidget {
  const ContractsAdminTab({super.key});

  @override
  ConsumerState<ContractsAdminTab> createState() => _ContractsAdminTabState();
}

class _ContractsAdminTabState extends ConsumerState<ContractsAdminTab> {
  String? _statusFilter;
  List<AdminContract> _extra = const [];
  int _total = 0;
  bool _loadingMore = false;
  String? _loadMoreError;

  /// Bumped on filter change/refresh so a load-more response for
  /// a stale filter is discarded (Codex review, PR #80).
  int _generation = 0;

  Future<void> _loadMore(int loaded) async {
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    final result = await ref
        .read(operationsRepositoryProvider)
        .adminContracts(status: _statusFilter, offset: loaded);
    if (!mounted || generation != _generation) return;
    result.fold(
      (page) => setState(() {
        _extra = [..._extra, ...page.items];
        _total = page.total;
        _loadingMore = false;
      }),
      (failure) => setState(() {
        _loadingMore = false;
        _loadMoreError = failure.message;
      }),
    );
  }

  void _refresh() {
    _generation++;
    setState(() {
      _extra = const [];
      _loadMoreError = null;
    });
    ref.invalidate(adminContractsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final canManage = ref.watch(capabilitiesProvider).has(Perm.contractsManage);
    final contracts = ref.watch(adminContractsProvider(_statusFilter ?? ''));
    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Contracts',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (canManage)
                      FilledButton.icon(
                        onPressed: () => _openForm(context),
                        icon: const Icon(Icons.add),
                        label: const Text('New contract'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Signed and draft contracts in whole USD. '
                  'Payments are recorded against these contracts '
                  'in the Payments tab.',
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in const [null, ...ContractStatus.known])
                      ChoiceChip(
                        label: Text(
                          status == null ? 'All' : Fmt.humanize(status),
                        ),
                        selected: _statusFilter == status,
                        onSelected: (_) => setState(() {
                          _generation++;
                          _loadingMore = false;
                          _statusFilter = status;
                          _extra = const [];
                          _loadMoreError = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                contracts.when(
                  data: (page) {
                    if (page.items.isEmpty) {
                      return const EmptyState(
                        compact: true,
                        icon: Icons.description_outlined,
                        title: 'No contracts',
                        message:
                            'Contracts matching this filter will '
                            'appear here.',
                      );
                    }
                    final items = [...page.items, ..._extra];
                    final total = _extra.isEmpty ? page.total : _total;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final contract in items) ...[
                          _ContractCard(
                            contract: contract,
                            canManage: canManage,
                            onEdit: () => _openForm(context, contract),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (items.length < total) ...[
                          Text(
                            'Showing ${items.length} of $total '
                            'contracts.',
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _loadingMore
                                ? null
                                : () => _loadMore(items.length),
                            child: Text(
                              _loadingMore ? 'Loading…' : 'Load more contracts',
                            ),
                          ),
                        ],
                        if (_loadMoreError != null) ...[
                          const SizedBox(height: 8),
                          NoticeBanner(message: _loadMoreError!, isError: true),
                        ],
                      ],
                    );
                  },
                  loading: () => const SkeletonList(shrinkWrap: true),
                  error: (error, _) => ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(
                      adminContractsProvider(_statusFilter ?? ''),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openForm(
    BuildContext context, [
    AdminContract? existing,
  ]) async {
    final form = _ContractForm(existing);
    final saved = await showAdminFormDialog(
      context,
      title: existing == null ? 'New contract' : 'Edit contract',
      submitLabel: existing == null ? 'Create contract' : 'Save contract',
      onDispose: form.dispose,
      builder: form.build,
      onSubmit: () async {
        final input = form.input();
        final problem = input.validate(create: existing == null);
        if (problem != null) return ValidationFailure(problem);
        final repo = ref.read(operationsRepositoryProvider);
        final result = existing == null
            ? await repo.createAdminContract(input)
            : await repo.patchAdminContract(existing.id, input);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (saved && context.mounted) {
      _refresh();
      showSnack(
        context,
        existing == null ? 'Contract created.' : 'Contract saved.',
      );
    }
  }
}

class _ContractCard extends StatelessWidget {
  const _ContractCard({
    required this.contract,
    required this.canManage,
    required this.onEdit,
  });
  final AdminContract contract;
  final bool canManage;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (contract.serviceCode != null) contract.serviceCode!,
      if (contract.pricingModel != null) Fmt.humanize(contract.pricingModel),
      if (contract.startsOn != null || contract.endsOn != null)
        '${contract.startsOn ?? '…'} → ${contract.endsOn ?? '…'}',
      if (contract.notes != null) contract.notes!,
    ].join(' · ');
    return Card(
      child: ListTile(
        leading: const Icon(Icons.description_outlined),
        title: Text(
          '${contract.title ?? 'Untitled contract'} · '
          '${Fmt.moneyUsd(contract.contractValueUsd)}',
        ),
        subtitle: details.isEmpty ? null : Text(details),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusChip(status: contract.status),
            if (canManage)
              IconButton(
                tooltip: 'Edit contract',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
          ],
        ),
      ),
    );
  }
}

/// Create/edit form state. Link IDs (opportunity/lead/account/
/// proposal) are create-only, matching CreateContractRequest.
final class _ContractForm {
  _ContractForm(AdminContract? existing)
    : title = TextEditingController(text: existing?.title ?? ''),
      value = TextEditingController(
        text: existing?.contractValueUsd?.toString() ?? '',
      ),
      serviceCode = TextEditingController(text: existing?.serviceCode ?? ''),
      startsOn = TextEditingController(text: existing?.startsOn ?? ''),
      endsOn = TextEditingController(text: existing?.endsOn ?? ''),
      notes = TextEditingController(text: existing?.notes ?? ''),
      opportunityId = TextEditingController(),
      leadId = TextEditingController(),
      accountId = TextEditingController(),
      status = existing?.status,
      pricingModel = existing?.pricingModel,
      isCreate = existing == null;

  final TextEditingController title;
  final TextEditingController value;
  final TextEditingController serviceCode;
  final TextEditingController startsOn;
  final TextEditingController endsOn;
  final TextEditingController notes;
  final TextEditingController opportunityId;
  final TextEditingController leadId;
  final TextEditingController accountId;
  String? status;
  String? pricingModel;
  final bool isCreate;

  void dispose() {
    for (final c in [
      title,
      value,
      serviceCode,
      startsOn,
      endsOn,
      notes,
      opportunityId,
      leadId,
      accountId,
    ]) {
      c.dispose();
    }
  }

  ContractInput input() => ContractInput(
    title: title.text,
    contractValueUsd: int.tryParse(value.text.trim()),
    status: status,
    pricingModel: pricingModel,
    serviceCode: serviceCode.text,
    startsOn: startsOn.text,
    endsOn: endsOn.text,
    notes: notes.text,
    opportunityId: opportunityId.text,
    leadId: leadId.text,
    accountId: accountId.text,
  );

  Widget build() => StatefulBuilder(
    builder: (context, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: title,
          decoration: const InputDecoration(labelText: 'Title *'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: value,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Contract value (whole USD) *',
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          isExpanded: true,
          initialValue: status,
          decoration: const InputDecoration(labelText: 'Status'),
          items: [
            const DropdownMenuItem(child: Text('Server default')),
            for (final s in ContractStatus.known)
              DropdownMenuItem(value: s, child: Text(Fmt.humanize(s))),
          ],
          onChanged: (v) => setState(() => status = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          isExpanded: true,
          initialValue: pricingModel,
          decoration: const InputDecoration(labelText: 'Pricing model'),
          items: [
            const DropdownMenuItem(child: Text('Not set')),
            for (final m in ContractPricingModel.known)
              DropdownMenuItem(value: m, child: Text(Fmt.humanize(m))),
          ],
          onChanged: (v) => setState(() => pricingModel = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: serviceCode,
          decoration: const InputDecoration(labelText: 'Service code'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: startsOn,
                decoration: const InputDecoration(
                  labelText: 'Starts (YYYY-MM-DD)',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: endsOn,
                decoration: const InputDecoration(
                  labelText: 'Ends (YYYY-MM-DD)',
                ),
              ),
            ),
          ],
        ),
        if (isCreate) ...[
          const SizedBox(height: 16),
          const Text('Link to at least one record (paste its ID):'),
          const SizedBox(height: 8),
          TextField(
            controller: opportunityId,
            decoration: const InputDecoration(labelText: 'Opportunity ID'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: leadId,
            decoration: const InputDecoration(labelText: 'Lead ID'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: accountId,
            decoration: const InputDecoration(labelText: 'Account ID'),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: notes,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Notes'),
        ),
      ],
    ),
  );
}
