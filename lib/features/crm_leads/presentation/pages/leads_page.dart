import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_bulk_actions.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_lifecycle.dart';
import 'package:material_ui/material_ui.dart';

class LeadsPage extends ConsumerStatefulWidget {
  const LeadsPage({super.key, this.initialStatus, this.initialSearch = ''});

  /// Drill-down entry (e.g. BI funnel bucket): raw backend values.
  final String? initialStatus;
  final String initialSearch;

  @override
  ConsumerState<LeadsPage> createState() => _LeadsPageState();
}

class _LeadsPageState extends ConsumerState<LeadsPage> {
  late String _search = widget.initialSearch;
  late String? _status = widget.initialStatus;
  Timer? _debounce;

  // Multi-select (wave 45): only reachable with leads.bulk_assign
  // or leads.bulk_tag. Selection is cleared whenever the filter
  // changes so bulk actions never act on leads no longer shown.
  bool _selecting = false;
  final Set<String> _selected = {};
  bool _busy = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        setState(() {
          _search = value.trim();
          _selected.clear();
        });
      }
    });
  }

  void _exitSelection() => setState(() {
    _selecting = false;
    _selected.clear();
  });

  void _toggleSelected(String leadId) => setState(() {
    if (!_selected.remove(leadId)) _selected.add(leadId);
  });

  Future<void> _bulkAssign(Capabilities capabilities) async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await showBulkAssignDialog(
      context,
      selectedCount: _selected.length,
      canViewTeam: capabilities.has(Perm.teamView),
    );
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(leadsRepositoryProvider)
        .bulkAssign(_selected.toList(), picked.$2);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (updated) {
        messenger.showSnackBar(
          SnackBar(content: Text('Assigned $updated leads.')),
        );
        _exitSelection();
        ref.invalidate(leadsProvider((search: _search, status: _status)));
      },
      (failure) =>
          messenger.showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  Future<void> _bulkTag(Capabilities capabilities) async {
    final messenger = ScaffoldMessenger.of(context);
    final tagIds = await showBulkTagDialog(
      context,
      selectedCount: _selected.length,
      canViewTags: capabilities.has(Perm.tagsView),
    );
    if (tagIds == null || tagIds.isEmpty || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(leadsRepositoryProvider)
        .bulkTag(_selected.toList(), tagIds);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (updated) {
        messenger.showSnackBar(
          SnackBar(content: Text('Tagged $updated lead/tag pairs.')),
        );
        _exitSelection();
        ref.invalidate(leadsProvider((search: _search, status: _status)));
      },
      (failure) =>
          messenger.showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  Future<void> _purgeCoordinates() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await showPurgeCoordinatesDialog(context) || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(leadsRepositoryProvider)
        .purgeExpiredCoordinates();
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (purged) => messenger.showSnackBar(
        SnackBar(content: Text('Purged $purged expired coordinates.')),
      ),
      (failure) =>
          messenger.showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = (search: _search, status: _status);
    final leads = ref.watch(leadsProvider(query));
    final capabilities = ref.watch(capabilitiesProvider);
    final canAssign = capabilities.has(Perm.leadsBulkAssign);
    final canTag = capabilities.has(Perm.leadsBulkTag);
    final canBulk = canAssign || canTag;
    final canPurge = capabilities.has(Perm.leadsPurgeCoordinates);
    final canDuplicates = capabilities.has(Perm.leadsDuplicatesView);
    final canImport = capabilities.has(Perm.leadsImport);
    final selecting = _selecting && canBulk;
    return Column(
      children: [
        PageHeader(
          title: 'Leads',
          subtitle: 'Search and work your CRM pipeline',
          actions: [
            if (canBulk)
              IconButton(
                key: const Key('leads-select-toggle'),
                tooltip: selecting ? 'Exit selection' : 'Select leads',
                icon: Icon(selecting ? Icons.close : Icons.checklist_outlined),
                onPressed: _busy
                    ? null
                    : () => selecting
                          ? _exitSelection()
                          : setState(() => _selecting = true),
              ),
            if (canDuplicates)
              IconButton(
                key: const Key('leads-duplicates-button'),
                tooltip: 'Review possible duplicates',
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: _busy
                    ? null
                    : () => showLeadDuplicatesDialog(
                        context,
                        ref.read(leadsRepositoryProvider),
                        canOpenLead: capabilities.has(Perm.leadsView),
                      ),
              ),
            if (canImport)
              IconButton(
                key: const Key('leads-import-button'),
                tooltip: 'Import leads from CSV',
                icon: const Icon(Icons.upload_outlined),
                onPressed: _busy
                    ? null
                    : () => showLeadImportDialog(
                        context,
                        ref.read(leadsRepositoryProvider),
                        onImported: () => ref.invalidate(leadsProvider(query)),
                      ),
              ),
            if (canPurge)
              IconButton(
                key: const Key('leads-purge-button'),
                tooltip: 'Purge expired coordinates',
                icon: const Icon(Icons.location_off_outlined),
                onPressed: _busy ? null : _purgeCoordinates,
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: PageBody(
            child: SearchField(
              hint: 'Search business, city, segment…',
              onChanged: _onSearch,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All statuses'),
                selected: _status == null,
                onSelected: (_) => setState(() {
                  _status = null;
                  _selected.clear();
                }),
              ),
              for (final status in LeadStatuses.all) ...[
                const SizedBox(width: 10),
                ChoiceChip(
                  label: Text(Fmt.humanize(status)),
                  selected: _status == status,
                  onSelected: (_) => setState(() {
                    _status = status;
                    _selected.clear();
                  }),
                ),
              ],
            ],
          ),
        ),
        if (selecting) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: PageBody(
              child: BulkSelectionBar(
                selectedCount: _selected.length,
                canAssign: canAssign,
                canTag: canTag,
                busy: _busy,
                onAssign: () => _bulkAssign(capabilities),
                onTag: () => _bulkTag(capabilities),
                onClear: _exitSelection,
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: leads.when(
            data: (page) {
              if (page.items.isEmpty) {
                return const EmptyState(
                  icon: Icons.people_outline,
                  title: 'No leads found',
                  message: 'Try a different search or status filter.',
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(leadsProvider(query)),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  itemCount: page.items.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: PageBody(
                          child: Text(
                            '${page.total} leads'
                            '${page.hasMore ? ' · showing first ${page.items.length}' : ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      );
                    }
                    final lead = page.items[index - 1];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PageBody(
                        child: LeadCard(
                          lead: lead,
                          selecting: selecting,
                          selected: _selected.contains(lead.id),
                          onToggleSelected: canBulk
                              ? () => _toggleSelected(lead.id)
                              : null,
                          onLongPress: canBulk && !selecting
                              ? () => setState(() {
                                  _selecting = true;
                                  _selected.add(lead.id);
                                })
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
            loading: () => const SkeletonList(),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(leadsProvider(query)),
            ),
          ),
        ),
      ],
    );
  }
}

class LeadCard extends StatelessWidget {
  const LeadCard({
    super.key,
    required this.lead,
    this.selecting = false,
    this.selected = false,
    this.onToggleSelected,
    this.onLongPress,
  });
  final Lead lead;
  final bool selecting;
  final bool selected;
  final VoidCallback? onToggleSelected;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        key: Key('lead-${lead.id}'),
        selected: selecting && selected,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        leading: selecting
            ? Checkbox(
                key: Key('lead-select-${lead.id}'),
                value: selected,
                onChanged: (_) => onToggleSelected?.call(),
              )
            : CircleAvatar(
                backgroundColor: theme.colorScheme.primary.withValues(
                  alpha: 0.15,
                ),
                child: Text(
                  Fmt.initials(lead.businessName),
                  style: TextStyle(color: theme.colorScheme.primary),
                ),
              ),
        title: Text(lead.businessName),
        subtitle: Text(
          [
            if (lead.segment != null) Fmt.humanize(lead.segment),
            if (lead.locationLabel.isNotEmpty) lead.locationLabel,
            if (lead.rating != null)
              '★ ${lead.rating!.toStringAsFixed(1)} (${lead.reviewCount ?? 0})',
            if (lead.doNotContact) 'Do not contact',
          ].join(' · '),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (lead.proposedPriceUsd != null)
              Text(
                Fmt.moneyUsd(lead.proposedPriceUsd),
                style: theme.textTheme.titleSmall,
              ),
            const SizedBox(height: 2),
            StatusChip(status: lead.status),
          ],
        ),
        onTap: selecting
            ? onToggleSelected
            : () => context.push('/crm/leads/${lead.id}'),
        onLongPress: onLongPress,
      ),
    );
  }
}
