import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Safe write actions for lead subresources (issue #10).
///
/// Every action maps to one real backend endpoint and is rendered only
/// with the exact backend permission. Approval is internal only:
/// approving a draft or proposal NEVER sends anything — there is no
/// send action in this app. Mutations show a blocking progress dialog,
/// surface the server error envelope verbatim, and refresh the section
/// only after the server confirms. No optimistic fake success.

const neverSendsCopy =
    'Approving never sends anything. This only records the internal '
    'decision; sending is a separate step outside this app.';

/// Runs [action] behind a blocking progress dialog. On success shows
/// [successMessage] and calls [onSuccess] (section refresh). On failure
/// shows the server error message and refreshes nothing.
Future<void> runLeadMutation(
  BuildContext context, {
  required String progressLabel,
  required Future<Result<Object?>> Function() action,
  required String successMessage,
  required VoidCallback onSuccess,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text(progressLabel)),
          ],
        ),
      ),
    ),
  );
  final result = await action();
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop();
  final failure = result.failureOrNull;
  if (failure != null) {
    messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    return;
  }
  onSuccess();
  messenger.showSnackBar(SnackBar(content: Text(successMessage)));
}

/// Confirm dialog for decision/destructive actions. Returns the
/// optional note text (empty string when no note field), or null when
/// cancelled.
Future<String?> confirmLeadAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool destructive = false,
  String? noteLabel,
}) {
  final noteController = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(body),
            if (noteLabel != null) ...[
              const SizedBox(height: 16),
              TextField(
                controller: noteController,
                decoration: InputDecoration(
                  labelText: noteLabel,
                  border: const OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialogContext).colorScheme.error,
                  foregroundColor: Theme.of(dialogContext).colorScheme.onError,
                )
              : null,
          onPressed: () =>
              Navigator.of(dialogContext).pop(noteController.text.trim()),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

/// Approve / reject / edit buttons for one message draft.
class DraftActions extends ConsumerWidget {
  const DraftActions({
    super.key,
    required this.leadId,
    required this.draft,
    required this.capabilities,
  });

  final String leadId;
  final MessageDraft draft;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canDecide = capabilities.has(Perm.aiDraftsUpdate);
    final canEdit = capabilities.has(Perm.approvalsDecide);
    if (!canDecide && !canEdit) return const SizedBox.shrink();
    void refresh() => ref.invalidate(leadDraftsProvider(leadId));
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        if (canDecide && draft.awaitingApproval) ...[
          FilledButton.icon(
            onPressed: () => _decide(context, ref, 'approved', refresh),
            icon: const Icon(Icons.check),
            label: const Text('Approve draft'),
          ),
          OutlinedButton.icon(
            onPressed: () => _decide(context, ref, 'rejected', refresh),
            icon: const Icon(Icons.close),
            label: const Text('Reject draft'),
          ),
        ],
        if (canEdit)
          OutlinedButton.icon(
            onPressed: () => _edit(context, ref, refresh),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit draft'),
          ),
      ],
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    String status,
    VoidCallback refresh,
  ) async {
    final approve = status == 'approved';
    final note = await confirmLeadAction(
      context,
      title: approve ? 'Approve this draft?' : 'Reject this draft?',
      body: approve
          ? neverSendsCopy
          : 'The draft will be marked rejected. Nothing is sent.',
      confirmLabel: approve ? 'Approve' : 'Reject',
      destructive: !approve,
    );
    if (note == null || !context.mounted) return;
    await runLeadMutation(
      context,
      progressLabel: approve ? 'Approving…' : 'Rejecting…',
      action: () =>
          ref.read(leadsRepositoryProvider).decideDraft(draft.id, status),
      successMessage: approve
          ? 'Draft approved. Nothing was sent.'
          : 'Draft rejected.',
      onSuccess: refresh,
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    VoidCallback refresh,
  ) async {
    final subjectController = TextEditingController(text: draft.subject ?? '');
    final bodyController = TextEditingController(text: draft.body);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit draft'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: subjectController,
                  decoration: const InputDecoration(
                    labelText: 'Subject',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bodyController,
                  decoration: const InputDecoration(
                    labelText: 'Body',
                    border: OutlineInputBorder(),
                  ),
                  minLines: 5,
                  maxLines: 12,
                ),
                const SizedBox(height: 12),
                const NoticeBanner(
                  message:
                      'Edits are guardrail-checked by the server. Saving '
                      'never sends anything.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save draft'),
          ),
        ],
      ),
    );
    if (saved != true || !context.mounted) return;
    final subject = subjectController.text.trim();
    await runLeadMutation(
      context,
      progressLabel: 'Saving draft…',
      action: () => ref
          .read(leadsRepositoryProvider)
          .editDraft(
            draft.id,
            subject: subject.isEmpty ? null : subject,
            body: bodyController.text,
          ),
      successMessage: 'Draft saved. Nothing was sent.',
      onSuccess: refresh,
    );
  }
}

/// Approve / reject / edit buttons for one proposal draft.
class ProposalActions extends ConsumerWidget {
  const ProposalActions({
    super.key,
    required this.leadId,
    required this.proposal,
    required this.capabilities,
  });

  final String leadId;
  final ProposalDraft proposal;
  final Capabilities capabilities;

  bool get _awaiting =>
      proposal.status == 'pending_approval' ||
      proposal.status == 'awaiting_approval' ||
      proposal.status == 'draft';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canDecide = capabilities.has(Perm.proposalsApprove);
    final canEdit = capabilities.has(Perm.approvalsDecide);
    if (!canDecide && !canEdit) return const SizedBox.shrink();
    void refresh() => ref.invalidate(leadProposalsProvider(leadId));
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        if (canDecide && _awaiting) ...[
          FilledButton.icon(
            onPressed: () => _decide(context, ref, true, refresh),
            icon: const Icon(Icons.check),
            label: const Text('Approve proposal'),
          ),
          OutlinedButton.icon(
            onPressed: () => _decide(context, ref, false, refresh),
            icon: const Icon(Icons.close),
            label: const Text('Reject proposal'),
          ),
        ],
        if (canEdit)
          OutlinedButton.icon(
            onPressed: () => _edit(context, ref, refresh),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit proposal'),
          ),
      ],
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    bool approve,
    VoidCallback refresh,
  ) async {
    final note = await confirmLeadAction(
      context,
      title: approve ? 'Approve this proposal?' : 'Reject this proposal?',
      body: approve
          ? neverSendsCopy
          : 'The proposal will be marked rejected. Nothing is sent.',
      confirmLabel: approve ? 'Approve' : 'Reject',
      destructive: !approve,
      noteLabel: 'Review note (optional)',
    );
    if (note == null || !context.mounted) return;
    await runLeadMutation(
      context,
      progressLabel: approve ? 'Approving…' : 'Rejecting…',
      action: () => ref
          .read(leadsRepositoryProvider)
          .decideProposal(
            proposal.id,
            approve: approve,
            reviewNote: note.isEmpty ? null : note,
          ),
      successMessage: approve
          ? 'Proposal approved. Nothing was sent.'
          : 'Proposal rejected.',
      onSuccess: refresh,
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    VoidCallback refresh,
  ) async {
    final titleController = TextEditingController(text: proposal.title ?? '');
    final pricingController = TextEditingController(
      text: proposal.pricingNote ?? '',
    );
    final summaryController = TextEditingController(
      text: proposal.executiveSummary ?? '',
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit proposal'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: summaryController,
                  decoration: const InputDecoration(
                    labelText: 'Executive summary',
                    border: OutlineInputBorder(),
                  ),
                  minLines: 3,
                  maxLines: 8,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pricingController,
                  decoration: const InputDecoration(
                    labelText: 'Pricing note',
                    border: OutlineInputBorder(),
                  ),
                  minLines: 2,
                  maxLines: 5,
                ),
                const SizedBox(height: 12),
                const NoticeBanner(
                  message:
                      'Saving creates a new proposal version on the '
                      'server. It never sends anything.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save proposal'),
          ),
        ],
      ),
    );
    if (saved != true || !context.mounted) return;
    // Round-trip the full content object; only the summary is edited
    // here, everything else is preserved verbatim.
    final content = Map<String, Object?>.from(proposal.contentFields)
      ..['executive_summary'] = summaryController.text;
    await runLeadMutation(
      context,
      progressLabel: 'Saving proposal…',
      action: () => ref
          .read(leadsRepositoryProvider)
          .editProposal(
            proposal.id,
            title: titleController.text.trim(),
            pricingNote: pricingController.text,
            content: content,
          ),
      successMessage: 'Proposal saved as a new version. Nothing was sent.',
      onSuccess: refresh,
    );
  }
}

/// Assign-tag button + dialog. The tag catalog is fetched only when
/// the dialog opens; creating a tag needs `tags.manage`.
class AssignTagButton extends ConsumerWidget {
  const AssignTagButton({
    super.key,
    required this.leadId,
    required this.assigned,
    required this.capabilities,
  });

  final String leadId;
  final List<LeadTag> assigned;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!capabilities.has(Perm.tagsAssign)) return const SizedBox.shrink();
    return OutlinedButton.icon(
      onPressed: () => _open(context, ref),
      icon: const Icon(Icons.label_outline),
      label: const Text('Assign tag'),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final assignedIds = assigned.map((t) => t.id).toSet();
    final canCreate = capabilities.has(Perm.tagsManage);
    final newTagController = TextEditingController();
    final picked = await showDialog<LeadTag>(
      context: context,
      builder: (dialogContext) => Consumer(
        builder: (context, dialogRef, _) {
          final catalog = dialogRef.watch(allTagsProvider);
          return AlertDialog(
            title: const Text('Assign tag'),
            content: SizedBox(
              width: 440,
              child: catalog.when(
                data: (tags) {
                  final available = tags
                      .where((t) => !assignedIds.contains(t.id))
                      .toList();
                  return SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (available.isEmpty)
                          const Text(
                            'No unassigned tags in the workspace catalog.',
                          ),
                        for (final tag in available)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.label_outline),
                            title: Text(tag.name),
                            subtitle: tag.leadCount == null
                                ? null
                                : Text('${tag.leadCount} lead(s)'),
                            onTap: () => Navigator.of(dialogContext).pop(tag),
                          ),
                        if (canCreate) ...[
                          const Divider(),
                          TextField(
                            controller: newTagController,
                            decoration: const InputDecoration(
                              labelText: 'New tag name',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final name = newTagController.text.trim();
                              if (name.isEmpty) return;
                              final result = await dialogRef
                                  .read(leadsRepositoryProvider)
                                  .createTag(name);
                              final created = result.valueOrNull;
                              if (!dialogContext.mounted) return;
                              if (created == null) {
                                ScaffoldMessenger.of(dialogContext)
                                    .showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          result.failureOrNull!.message,
                                        ),
                                      ),
                                    );
                                return;
                              }
                              Navigator.of(dialogContext).pop(created);
                            },
                            icon: const Icon(Icons.add),
                            label: const Text('Create and assign'),
                          ),
                        ],
                      ],
                    ),
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => NoticeBanner(
                  message: error is Failure
                      ? error.message
                      : 'Could not load the tag catalog.',
                  isError: true,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
    if (picked == null || !context.mounted) return;
    await runLeadMutation(
      context,
      progressLabel: 'Assigning tag…',
      action: () =>
          ref.read(leadsRepositoryProvider).assignTag(leadId, picked.id),
      successMessage: 'Tag "${picked.name}" assigned.',
      onSuccess: () => ref.invalidate(leadTagsProvider(leadId)),
    );
  }
}

/// Remove one assigned tag (confirm first).
Future<void> removeLeadTag(
  BuildContext context,
  WidgetRef ref, {
  required String leadId,
  required LeadTag tag,
}) async {
  final note = await confirmLeadAction(
    context,
    title: 'Remove tag "${tag.name}"?',
    body:
        'The tag stays in the workspace catalog; it is only '
        'detached from this lead.',
    confirmLabel: 'Remove tag',
    destructive: true,
  );
  if (note == null || !context.mounted) return;
  await runLeadMutation(
    context,
    progressLabel: 'Removing tag…',
    action: () => ref.read(leadsRepositoryProvider).unassignTag(leadId, tag.id),
    successMessage: 'Tag "${tag.name}" removed.',
    onSuccess: () => ref.invalidate(leadTagsProvider(leadId)),
  );
}

/// Link-competitor button + suggestions dialog. Suggestions are real
/// same-city/same-industry leads; linking requires evidence.
class LinkCompetitorButton extends ConsumerWidget {
  const LinkCompetitorButton({
    super.key,
    required this.leadId,
    required this.capabilities,
  });

  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!capabilities.has(Perm.competitorsManage)) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      onPressed: () => _open(context, ref),
      icon: const Icon(Icons.add_link_outlined),
      label: const Text('Link competitor'),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final picked = await showDialog<CompetitorSuggestion>(
      context: context,
      builder: (dialogContext) => Consumer(
        builder: (context, dialogRef, _) {
          final suggestions = dialogRef.watch(
            competitorSuggestionsProvider(leadId),
          );
          return AlertDialog(
            title: const Text('Link a competitor'),
            content: SizedBox(
              width: 480,
              child: suggestions.when(
                data: (items) => items.isEmpty
                    ? const Text(
                        'No same-city / same-industry candidates found '
                        'for this lead.',
                      )
                    : SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final item in items)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.storefront_outlined),
                                title: Text(item.businessName),
                                subtitle: Text(
                                  [
                                    if (item.category != null) item.category!,
                                    if (item.city != null) item.city!,
                                    item.matchBasis
                                        .map(Fmt.humanize)
                                        .join(' · '),
                                  ].join(' · '),
                                ),
                                onTap: () =>
                                    Navigator.of(dialogContext).pop(item),
                              ),
                          ],
                        ),
                      ),
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => NoticeBanner(
                  message: error is Failure
                      ? error.message
                      : 'Could not load suggestions.',
                  isError: true,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
    if (picked == null || !context.mounted) return;
    var relation = 'competitor';
    final evidenceController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('Link ${picked.businessName}'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: relation,
                    decoration: const InputDecoration(
                      labelText: 'Relation',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'competitor',
                        child: Text('Competitor'),
                      ),
                      DropdownMenuItem(
                        value: 'similar',
                        child: Text('Similar business'),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => relation = value ?? 'competitor'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: evidenceController,
                    decoration: const InputDecoration(
                      labelText: 'Evidence note (required)',
                      hintText: 'Why is this a real competitor?',
                      border: OutlineInputBorder(),
                    ),
                    minLines: 2,
                    maxLines: 5,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: () {
                if (evidenceController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Evidence is required — a link is evidence, '
                        'not a guess.',
                      ),
                    ),
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Link'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await runLeadMutation(
      context,
      progressLabel: 'Linking competitor…',
      action: () => ref
          .read(leadsRepositoryProvider)
          .linkCompetitor(
            leadId,
            competitorLeadId: picked.leadId,
            relation: relation,
            evidenceNote: evidenceController.text.trim(),
          ),
      successMessage: '${picked.businessName} linked.',
      onSuccess: () => ref.invalidate(leadCompetitorsProvider(leadId)),
    );
  }
}

/// Unlink one competitor link (confirm first).
Future<void> unlinkCompetitor(
  BuildContext context,
  WidgetRef ref, {
  required String leadId,
  required CompetitorLink link,
}) async {
  final note = await confirmLeadAction(
    context,
    title: 'Unlink ${link.otherBusinessName}?',
    body: 'Only the link is removed; both leads stay unchanged.',
    confirmLabel: 'Unlink',
    destructive: true,
  );
  if (note == null || !context.mounted) return;
  await runLeadMutation(
    context,
    progressLabel: 'Unlinking…',
    action: () =>
        ref.read(leadsRepositoryProvider).unlinkCompetitor(leadId, link.id),
    successMessage: '${link.otherBusinessName} unlinked.',
    onSuccess: () => ref.invalidate(leadCompetitorsProvider(leadId)),
  );
}

/// Edit negotiation stage / next action / notes.
class EditNegotiationButton extends ConsumerWidget {
  const EditNegotiationButton({
    super.key,
    required this.leadId,
    required this.current,
    required this.capabilities,
  });

  final String leadId;
  final NegotiationState? current;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!capabilities.has(Perm.negotiationUpdate)) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      onPressed: () => _open(context, ref),
      icon: const Icon(Icons.handshake_outlined),
      label: Text(current == null ? 'Start negotiation' : 'Update negotiation'),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    var stage = current?.stage ?? 'not_started';
    if (!NegotiationStages.all.contains(stage)) stage = 'not_started';
    final nextActionController = TextEditingController(
      text: current?.nextAction ?? '',
    );
    final notesController = TextEditingController(text: current?.notes ?? '');
    final reasonController = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Update negotiation'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: stage,
                    decoration: const InputDecoration(
                      labelText: 'Stage',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final value in NegotiationStages.all)
                        DropdownMenuItem(
                          value: value,
                          child: Text(Fmt.humanize(value)),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => stage = value ?? stage),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nextActionController,
                    decoration: const InputDecoration(
                      labelText: 'Next action',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesController,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      border: OutlineInputBorder(),
                    ),
                    minLines: 2,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(
                      labelText: 'Reason for stage change (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const NoticeBanner(
                    message:
                        'The server validates stage transitions and '
                        'records the change in history.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save negotiation'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !context.mounted) return;
    await runLeadMutation(
      context,
      progressLabel: 'Saving negotiation…',
      action: () => ref
          .read(leadsRepositoryProvider)
          .updateNegotiation(
            leadId,
            stage: stage == current?.stage ? null : stage,
            nextAction: nextActionController.text.trim(),
            notes: notesController.text.trim(),
            reason: reasonController.text.trim(),
          ),
      successMessage: 'Negotiation updated.',
      onSuccess: () {
        ref.invalidate(leadNegotiationProvider(leadId));
        ref.invalidate(leadNegotiationHistoryProvider(leadId));
        ref.invalidate(leadNegotiationEventsProvider(leadId));
      },
    );
  }
}

/// Run / rerun analysis. Queues a server job; no fake progress.
class RunAnalysisButton extends ConsumerWidget {
  const RunAnalysisButton({
    super.key,
    required this.leadId,
    required this.hasJobs,
    required this.hasRunningJob,
    required this.capabilities,
  });

  final String leadId;
  final bool hasJobs;
  final bool hasRunningJob;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!capabilities.has(Perm.aiAnalysisRun)) {
      return const SizedBox.shrink();
    }
    final rerun = hasJobs;
    return OutlinedButton.icon(
      onPressed: hasRunningJob ? null : () => _run(context, ref, rerun),
      icon: const Icon(Icons.psychology_outlined),
      label: Text(
        hasRunningJob
            ? 'Analysis already queued/running'
            : rerun
            ? 'Rerun analysis'
            : 'Run analysis',
      ),
    );
  }

  Future<void> _run(BuildContext context, WidgetRef ref, bool rerun) async {
    final note = await confirmLeadAction(
      context,
      title: rerun ? 'Rerun analysis?' : 'Run analysis?',
      body: rerun
          ? 'A new analysis job will be queued on the server. On '
                'success it replaces the current analysis points.'
          : 'An analysis job will be queued on the server for this lead.',
      confirmLabel: rerun ? 'Rerun' : 'Run',
    );
    if (note == null || !context.mounted) return;
    await runLeadMutation(
      context,
      progressLabel: 'Queueing analysis…',
      action: () =>
          ref.read(leadsRepositoryProvider).runAnalysis(leadId, rerun: rerun),
      successMessage: 'Analysis queued on the server.',
      onSuccess: () {
        ref.invalidate(leadAnalysisJobsProvider(leadId));
        ref.invalidate(leadAnalysisPointsProvider(leadId));
      },
    );
  }
}
