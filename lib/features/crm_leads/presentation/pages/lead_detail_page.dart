import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_completeness/crm_completeness.dart';
import 'package:leadtend_app/features/crm_leads/domain/usecases/leads_usecases.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_detail_depth.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_intelligence_sections.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_lifecycle.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_subresource_sections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class LeadDetailPage extends ConsumerWidget {
  const LeadDetailPage({super.key, required this.leadId});
  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leadAsync = ref.watch(leadDetailProvider(leadId));
    final activities = ref.watch(leadActivitiesProvider(leadId));
    final capabilities = ref.watch(capabilitiesProvider);
    final canUpdate = capabilities.hasAny(const [
      Perm.leadsUpdate,
      Perm.leadsStatus,
    ]);
    final canDelete = capabilities.has(Perm.leadsDelete);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lead details'),
        actions: [
          if (canDelete)
            IconButton(
              key: const Key('lead-delete-button'),
              tooltip: 'Delete lead',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deleteLead(context, ref),
            ),
        ],
      ),
      body: leadAsync.when(
        data: (lead) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(leadDetailProvider(leadId));
            ref.invalidate(leadActivitiesProvider(leadId));
            invalidateLeadSubresources(ref, leadId);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionCard(
                      title: lead.businessName,
                      subtitle: [
                        if (lead.segment != null) Fmt.humanize(lead.segment),
                        if (lead.locationLabel.isNotEmpty) lead.locationLabel,
                      ].join(' · '),
                      trailing: StatusChip(status: lead.status),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DetailRows(
                            rows: [
                              ('Category', lead.category),
                              ('Address', lead.address),
                              ('Phone', lead.phone),
                              ('Email', lead.email),
                              ('Website', lead.websiteUrl),
                              (
                                'Website status',
                                Fmt.humanize(lead.websiteStatus),
                              ),
                              (
                                'Rating',
                                lead.rating == null
                                    ? null
                                    : '${lead.rating!.toStringAsFixed(1)} '
                                          '(${lead.reviewCount ?? 0} reviews)',
                              ),
                              (
                                'Proposed price',
                                Fmt.moneyUsd(lead.proposedPriceUsd),
                              ),
                              ('Proposed package', lead.proposedPackage),
                              (
                                'Success probability',
                                lead.successProbability == null
                                    ? null
                                    : '${lead.successProbability}%',
                              ),
                              (
                                'Do not contact',
                                lead.doNotContact ? 'Yes' : 'No',
                              ),
                              ('Created', Fmt.dateTime(lead.createdAt)),
                              ('Updated', Fmt.dateTime(lead.updatedAt)),
                              ('Notes', lead.notes),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              if (lead.phone != null && !lead.doNotContact)
                                OutlinedButton.icon(
                                  onPressed: () => launchUrl(
                                    Uri.parse(
                                      'tel:${lead.phone!.replaceAll(' ', '')}',
                                    ),
                                  ),
                                  icon: const Icon(Icons.call_outlined),
                                  label: const Text('Call'),
                                ),
                              if (lead.email != null && !lead.doNotContact)
                                OutlinedButton.icon(
                                  onPressed: () => launchUrl(
                                    Uri.parse('mailto:${lead.email}'),
                                  ),
                                  icon: const Icon(Icons.mail_outline),
                                  label: const Text('Email'),
                                ),
                              if (lead.websiteUrl != null)
                                OutlinedButton.icon(
                                  onPressed: () => launchUrl(
                                    Uri.parse(
                                      lead.websiteUrl!.startsWith('http')
                                          ? lead.websiteUrl!
                                          : 'https://${lead.websiteUrl}',
                                    ),
                                    mode: LaunchMode.externalApplication,
                                  ),
                                  icon: const Icon(Icons.language_outlined),
                                  label: const Text('Website'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (canUpdate) ...[
                      const SizedBox(height: 16),
                      SectionCard(
                        title: 'Move in pipeline',
                        subtitle: 'Transitions are validated by the server',
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (final status in nextLeadStatuses(lead.status))
                              OutlinedButton(
                                onPressed: () =>
                                    _updateStatus(context, ref, status),
                                child: Text(Fmt.humanize(status)),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (lead.contactPoints.isNotEmpty &&
                        !capabilities.has(Perm.leadContactView)) ...[
                      const SizedBox(height: 16),
                      SectionCard(
                        title: 'Contact points',
                        child: Column(
                          children: [
                            for (final point in lead.contactPoints)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.contact_phone_outlined,
                                ),
                                title: Text(
                                  point.str('value') ??
                                      point.str('email') ??
                                      point.str('phone') ??
                                      'Contact',
                                ),
                                subtitle: Text(
                                  Fmt.humanize(
                                    point.str('kind') ?? point.str('type'),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    LeadSubresourceSections(
                      leadId: leadId,
                      capabilities: capabilities,
                    ),
                    LeadIntelligenceSections(
                      leadId: leadId,
                      capabilities: capabilities,
                    ),
                    LeadDetailDepthSections(
                      leadId: leadId,
                      capabilities: capabilities,
                    ),
                    LeadLifecycleSections(
                      leadId: leadId,
                      capabilities: capabilities,
                      businessName: lead.businessName,
                      proposedPriceUsd: lead.proposedPriceUsd,
                    ),
                    CustomFieldValuesSection(
                      entityType: 'lead',
                      entityId: leadId,
                    ),
                    CrmTimelineSection(entityType: 'lead', entityId: leadId),
                    const SizedBox(height: 16),
                    SectionCard(
                      title: 'Activity timeline',
                      trailing: canUpdate
                          ? TextButton.icon(
                              onPressed: () => _addNote(context, ref),
                              icon: const Icon(Icons.add),
                              label: const Text('Add note'),
                            )
                          : null,
                      child: activities.when(
                        data: (items) => items.isEmpty
                            ? const Text('No activity yet.')
                            : Column(
                                children: [
                                  for (final item in items)
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        Icons.history_outlined,
                                      ),
                                      title: Text(
                                        item.fields.str('body') ?? '',
                                      ),
                                      subtitle: Text(
                                        '${Fmt.humanize(item.fields.str('kind'))} · '
                                        '${Fmt.dateTime(item.createdAt)}',
                                      ),
                                    ),
                                ],
                              ),
                        loading: () => const LoadingState(),
                        error: (error, _) => ErrorState(
                          failure: error is Failure
                              ? error
                              : UnknownFailure(error.toString()),
                          onRetry: () =>
                              ref.invalidate(leadActivitiesProvider(leadId)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        loading: () => const LoadingState(),
        error: (error, _) => ErrorState(
          failure: error is Failure ? error : UnknownFailure(error.toString()),
          onRetry: () => ref.invalidate(leadDetailProvider(leadId)),
        ),
      ),
    );
  }

  /// Soft delete (wave 67, `leads.delete`): the lead moves to
  /// trash and stays restorable until the server deadline,
  /// which is shown verbatim after deletion.
  Future<void> _deleteLead(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDialog(
      context,
      title: 'Delete this lead?',
      message:
          'The lead moves to trash and can be restored from there '
          'until the server deadline. Nothing is sent to the lead.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref.read(leadsRepositoryProvider).deleteLead(leadId);
    if (!context.mounted) return;
    result.fold((receipt) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            receipt.restoreUntil == null
                ? 'Lead moved to trash.'
                : 'Lead moved to trash. Restorable until '
                      '${Fmt.dateTime(receipt.restoreUntil)}.',
          ),
        ),
      );
      ref.invalidate(leadsProvider);
      // Deep-linked detail has nothing to pop to (wave 66 lesson).
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/crm/leads');
      }
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _updateStatus(
    BuildContext context,
    WidgetRef ref,
    String status,
  ) async {
    final result = await ref
        .read(leadsRepositoryProvider)
        .updateStatus(leadId, status);
    if (!context.mounted) return;
    result.fold((_) {
      showSnack(context, 'Lead moved to ${Fmt.humanize(status)}.');
      ref.invalidate(leadDetailProvider(leadId));
      ref.invalidate(leadActivitiesProvider(leadId));
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _addNote(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final body = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add activity note'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'What happened?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (body == null || body.isEmpty || !context.mounted) return;
    final result = await ref
        .read(leadsRepositoryProvider)
        .addActivity(leadId, 'note', body);
    if (!context.mounted) return;
    result.fold((_) {
      showSnack(context, 'Note added.');
      ref.invalidate(leadActivitiesProvider(leadId));
    }, (failure) => showSnack(context, failure.message));
  }
}
