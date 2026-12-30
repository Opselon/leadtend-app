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

/// Staff proposals (wave 43): completes the proposals group
/// 3/3 (list + create + patch).
///
/// The tab renders — and fetches — only with `proposals.view`;
/// creating needs `proposals.create`, editing
/// `proposals.update`. Record-only: creating or editing a
/// proposal sends nothing to anyone; a status such as Issued
/// only records what happened outside the app. Amounts are
/// whole USD and stay unset until agreed. Nothing is cached:
/// mutations refresh after server confirmation. Clearing a
/// field back to null is not offered (patch omits nulls).
class ProposalsAdminTab extends ConsumerStatefulWidget {
  const ProposalsAdminTab({super.key});

  @override
  ConsumerState<ProposalsAdminTab> createState() => _ProposalsAdminTabState();
}

class _ProposalsAdminTabState extends ConsumerState<ProposalsAdminTab> {
  String? _statusFilter;
  List<AdminProposal> _extra = const [];
  int _total = 0;
  bool _loadingMore = false;
  String? _loadMoreError;

  /// Bumped on filter change/refresh so a load-more response for
  /// a stale filter is discarded (wave 41 review pattern).
  int _generation = 0;

  Future<void> _loadMore(int loaded) async {
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    final result = await ref
        .read(operationsRepositoryProvider)
        .proposals(status: _statusFilter, offset: loaded);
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
      _loadingMore = false;
      _loadMoreError = null;
    });
    ref.invalidate(proposalsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canCreate = capabilities.has(Perm.proposalsCreate);
    final canEdit = capabilities.has(Perm.proposalsUpdate);
    final proposals = ref.watch(proposalsProvider(_statusFilter ?? ''));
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
                        'Proposals',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (canCreate)
                      FilledButton.icon(
                        onPressed: () => _openForm(context),
                        icon: const Icon(Icons.add),
                        label: const Text('New proposal'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Recorded only — nothing is sent. Proposals are '
                  'an internal record; a status such as Issued '
                  'only records what happened outside the app.',
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in const [null, ...ProposalStatus.known])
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
                proposals.when(
                  data: (page) {
                    final items = [...page.items, ..._extra];
                    if (items.isEmpty) {
                      return const EmptyState(
                        compact: true,
                        icon: Icons.request_quote_outlined,
                        title: 'No proposals',
                        message:
                            'Proposals matching this filter will '
                            'appear here.',
                      );
                    }
                    final total = _extra.isEmpty ? page.total : _total;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final proposal in items) ...[
                          _ProposalCard(
                            proposal: proposal,
                            canEdit: canEdit,
                            onEdit: () => _openForm(context, proposal),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (items.length < total) ...[
                          Text(
                            'Showing ${items.length} of $total '
                            'proposals.',
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _loadingMore
                                ? null
                                : () => _loadMore(items.length),
                            child: Text(
                              _loadingMore ? 'Loading…' : 'Load more proposals',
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
                    onRetry: () =>
                        ref.invalidate(proposalsProvider(_statusFilter ?? '')),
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
    AdminProposal? existing,
  ]) async {
    final form = _ProposalForm(existing);
    final saved = await showAdminFormDialog(
      context,
      title: existing == null ? 'New proposal' : 'Edit proposal',
      submitLabel: existing == null ? 'Create proposal' : 'Save proposal',
      onDispose: form.dispose,
      builder: form.build,
      onSubmit: () async {
        final input = form.input();
        final problem = input.validate(create: existing == null);
        if (problem != null) return ValidationFailure(problem);
        final repo = ref.read(operationsRepositoryProvider);
        final result = existing == null
            ? await repo.createProposal(input)
            : await repo.patchProposal(existing.id, input);
        return result.fold((_) => null, (failure) => failure);
      },
    );
    if (saved && context.mounted) {
      _refresh();
      showSnack(
        context,
        existing == null ? 'Proposal created.' : 'Proposal saved.',
      );
    }
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.proposal,
    required this.canEdit,
    required this.onEdit,
  });
  final AdminProposal proposal;
  final bool canEdit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (proposal.serviceCode != null) proposal.serviceCode!,
      if (proposal.validUntil != null) 'Valid until ${proposal.validUntil}',
      if (proposal.notes != null) proposal.notes!,
    ].join(' · ');
    return Card(
      child: ListTile(
        leading: const Icon(Icons.request_quote_outlined),
        title: Text(
          proposal.amountUsd == null
              ? (proposal.title ?? 'Untitled proposal')
              : '${proposal.title ?? 'Untitled proposal'} · '
                    '${Fmt.moneyUsd(proposal.amountUsd)}',
        ),
        subtitle: details.isEmpty ? null : Text(details),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusChip(status: proposal.status),
            if (canEdit)
              IconButton(
                tooltip: 'Edit proposal',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
          ],
        ),
      ),
    );
  }
}

/// Create/edit form state. Link IDs (opportunity/lead/account)
/// are create-only, matching CreateProposalRequest.
final class _ProposalForm {
  _ProposalForm(AdminProposal? existing)
    : title = TextEditingController(text: existing?.title ?? ''),
      amount = TextEditingController(
        text: existing?.amountUsd?.toString() ?? '',
      ),
      serviceCode = TextEditingController(text: existing?.serviceCode ?? ''),
      validUntil = TextEditingController(text: existing?.validUntil ?? ''),
      notes = TextEditingController(text: existing?.notes ?? ''),
      opportunityId = TextEditingController(),
      leadId = TextEditingController(),
      accountId = TextEditingController(),
      status = ProposalStatus.known.contains(existing?.status)
          ? existing!.status
          : null,
      isCreate = existing == null;

  final TextEditingController title;
  final TextEditingController amount;
  final TextEditingController serviceCode;
  final TextEditingController validUntil;
  final TextEditingController notes;
  final TextEditingController opportunityId;
  final TextEditingController leadId;
  final TextEditingController accountId;
  String? status;
  final bool isCreate;

  void dispose() {
    for (final c in [
      title,
      amount,
      serviceCode,
      validUntil,
      notes,
      opportunityId,
      leadId,
      accountId,
    ]) {
      c.dispose();
    }
  }

  ProposalInput input() {
    final text = amount.text.trim();
    // Digits-only field: a non-empty unparseable value can only
    // be an overflow; -1 routes it to the whole-USD validation
    // message instead of silently omitting the amount.
    final parsed = text.isEmpty ? null : (int.tryParse(text) ?? -1);
    return ProposalInput(
      title: title.text,
      serviceCode: serviceCode.text,
      amountUsd: parsed,
      status: status,
      validUntil: validUntil.text,
      notes: notes.text,
      opportunityId: opportunityId.text,
      leadId: leadId.text,
      accountId: accountId.text,
    );
  }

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
        AdminIntField(
          controller: amount,
          label: 'Amount (whole USD, optional)',
          helperText: 'Leave empty until the amount is agreed.',
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          isExpanded: true,
          initialValue: status,
          decoration: const InputDecoration(labelText: 'Status'),
          items: [
            const DropdownMenuItem(child: Text('Server default')),
            for (final s in ProposalStatus.known)
              DropdownMenuItem(value: s, child: Text(Fmt.humanize(s))),
          ],
          onChanged: (v) => setState(() => status = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: serviceCode,
          decoration: const InputDecoration(labelText: 'Service code'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: validUntil,
          decoration: const InputDecoration(
            labelText: 'Valid until (YYYY-MM-DD)',
          ),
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
