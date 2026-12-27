import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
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

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _search = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = (search: _search, status: _status);
    final leads = ref.watch(leadsProvider(query));
    return Column(
      children: [
        const PageHeader(
          title: 'Leads',
          subtitle: 'Search and work your CRM pipeline',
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
                onSelected: (_) => setState(() => _status = null),
              ),
              for (final status in LeadStatuses.all) ...[
                const SizedBox(width: 10),
                ChoiceChip(
                  label: Text(Fmt.humanize(status)),
                  selected: _status == status,
                  onSelected: (_) => setState(() => _status = status),
                ),
              ],
            ],
          ),
        ),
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
                      child: PageBody(child: LeadCard(lead: lead)),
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
  const LeadCard({super.key, required this.lead});
  final Lead lead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        key: Key('lead-${lead.id}'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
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
        onTap: () => context.push('/crm/leads/${lead.id}'),
      ),
    );
  }
}
